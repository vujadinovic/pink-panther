extends Node
## Headless test of the first-level prototypes. Owned by area D.
##   godot --headless --fixed-fps 60 res://tests/level_prototypes_test.tscn
## Only some levels:  ... res://tests/level_prototypes_test.tscn -- level_3_flip
## Exit code 0 = all checks passed.
##
## Every level is played twice from its "bot_route" (written by
## tools/build_level_prototypes.gd), with the normal input actions:
##  - a PATIENT bot that predicts cameras, lasers and pulses, waits for the right
##    moment and rolls through light. It must finish: proof the level is beatable.
##    Its time is a lower bound; a person needs longer.
##  - a CARELESS bot that just walks. It must lose: proof the level is not a stroll.

const DIR := "res://scenes/levels/"
const LEVEL_SELECT := "res://scenes/ui/level_select.tscn"
const TIMEOUT_FRAMES := 60 * 2400
const LEVELS: Array[String] = ["level_1_clock", "level_2_shadows", "level_3_flip",
	"level_4_two_routes", "level_5_caught"]

## The patient bot must need at least this long (s) from theft to exit.
const MIN_SECONDS := 55.0
## ...and may take at most this many hits (3 would restart the level).
const MAX_HITS := 2

## Planner: simulation step (= one physics frame), longest wait it considers, and
## wait resolution (s).
const STEP := 1.0 / 60.0
const MAX_WAIT := 12.0
const WAIT_STEP := 0.15
## Seconds of path after the longest wait that predictions must cover.
const HORIZON := 24.0

## Distances in px (1 tile = 64 px; x4 of the 16 px values the bots were tuned with).
## A waypoint closer than this is reached.
const ARRIVED := 16.0
## A beam closer than this to the player's body hits (hitbox radius + half the beam).
const LASER_REACH := 26.0
## A pulse closer than sqrt(this) to the player's body hits (radii 16 + 12, a bit less).
const PULSE_REACH_SQ := 1120.0
## How far a roll needs free floor.
const ROLL_REACH := 220.0

var _failures: int = 0
var _won: bool = false
var _lost: StringName = &""
var _hits: int = 0
var _hit_log: PackedStringArray = []
var _level: LevelBase = null
var _min_chaser: float = INF
var _planned_hits: int = 0
## A scripted dodge press is "just pressed" only on the NEXT physics frame, so the
## bot presses once and waits for it.
var _dodge_pending: bool = false


func _ready() -> void:
	Events.game_won.connect(func() -> void: _won = true)
	Events.game_lost.connect(func(reason: StringName) -> void: _lost = reason)
	Events.player_hit.connect(_on_hit)
	_watchdog()
	await _run()
	print("LEVEL TEST: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _run() -> void:
	var only: PackedStringArray = OS.get_cmdline_user_args()
	for file: String in LEVELS:
		if not only.is_empty() and not only.has(file):
			continue
		print("== ", file)
		await _common_checks(file)
		await _play_patient(file)
		await _play_careless(file)
	if only.is_empty():
		await _camera_rules()
		await _menu_flow()


# --- Checks every level must pass ------------------------------------------

func _common_checks(file: String) -> void:
	await _load(file)
	var player: Player = _player()
	var camera: SecurityCamera = _camera()
	var diamond := _level.get_node("World/Diamond") as DiamondPickup
	var exit := _level.get_node("World/Exit") as LevelExit

	# The short wall protects the start position at EVERY camera angle.
	var start: Vector2 = player.global_position
	var center: Vector2 = start + SecurityCamera.PLAYER_CENTER
	var original: float = camera.get_view_angle()
	var seen_angles: int = 0
	for degrees in range(0, 360, 1):
		camera.set_view_angle(float(degrees))
		if camera.can_see(center):
			seen_angles += 1
	camera.set_view_angle(original)
	_check(seen_angles == 0, "start position is hidden from the camera at every angle (seen at %d)" % seen_angles)
	_check(camera.get_eye_position().distance_to(center) < camera.cone_range + camera.pillar_radius,
		"start is within camera range, so it is the WALL that protects it")
	_check(diamond.is_prompt_visible(), "E prompt shows at the start")

	_check_route()

	player.global_position = exit.global_position + Vector2(0.0, exit.size.y * 0.5)
	await _frames(5)
	_check(exit.is_hint_visible() and not _won, "exit without diamond shows the hint")
	player.global_position = start
	await _frames(5)

	await _tap("interact")
	_check(diamond.is_taken and GameState.has_diamond, "E steals the diamond")

	# Standing still is no longer an option (level 5 only hunts after a sighting).
	if file != "level_5_caught":
		await _until(func() -> bool: return _lost != &"", 60 * 30)
		_check(_lost == &"caught", "hiding at the start gets you caught by the inspector")
	await _unload()


## The route must not run into walls or props (doors may be in the way: keys).
func _check_route() -> void:
	var shape := CircleShape2D.new()
	shape.radius = 14.0
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.collision_mask = 1
	var excluded: Array[RID] = []
	for door: Door in _level.get_doors():
		excluded.append(door.get_rid())
	query.exclude = excluded
	var space: PhysicsDirectSpaceState2D = _player().get_world_2d().direct_space_state
	var from: Vector2 = _player().global_position
	var blocked: PackedStringArray = []
	for leg: Dictionary in _level.get_meta("bot_route"):
		for point: Vector2 in leg["points"]:
			query.transform = Transform2D(0.0, from + SecurityCamera.PLAYER_CENTER)
			query.motion = point - from
			if space.cast_motion(query)[0] < 1.0:
				blocked.append("%s -> %s" % [Vector2i(from), Vector2i(point)])
			from = point
	_check(blocked.is_empty(), "the route is clear of walls (%s)" % ", ".join(blocked))


# --- Playthroughs -----------------------------------------------------------

func _play_patient(file: String) -> void:
	await _load(file)
	await _tap("interact")
	_hits = 0
	_hit_log.clear()
	_min_chaser = INF
	var start_frame: int = Engine.get_physics_frames()
	var waited: float = 0.0
	var legs: Array = _level.get_meta("bot_route")
	for number in legs.size():
		var leg: Dictionary = legs[number]
		if _won or _lost != &"":
			break
		var points: PackedVector2Array = leg["points"]
		var delay: float = _plan(points)
		waited += delay
		var before: int = _hits
		await _seconds(delay)
		await _walk(points, true)
		if OS.get_environment("LEVEL_TEST_VERBOSE") != "":
			var gap: float = -1.0 if _level.chaser == null else _level.chaser.global_position.distance_to(_player().global_position)
			print("        leg %2d room %s: waited %4.1f, predicted %d, took %d, chaser %3.0f, t %.0f" %
				[number, leg["room"], delay, _planned_hits, _hits - before, gap, (Engine.get_physics_frames() - start_frame) / 60.0])
		if leg["action"] == "door":
			await _tap("interact")
			_check(_nearest_door().is_open, "key opens the door in room %s" % [leg["room"]])
		if _lost != &"":
			print("        caught on leg %d, room %s, at %s" % [number, leg["room"], _player().global_position])
	await _frames(10)
	var seconds: float = (Engine.get_physics_frames() - start_frame) / 60.0
	print("        patient bot: %.0f s (%.0f s of it waiting), %d hit(s), inspector closest %.0f px" %
		[seconds, waited, _hits, _min_chaser])
	if not _hit_log.is_empty():
		print("        hits: ", ", ".join(_hit_log))
	_check(_won, "patient bot escapes (lost '%s')" % _lost)
	_check(_hits <= MAX_HITS, "with at most %d hits (%d)" % [MAX_HITS, _hits])
	_check(seconds >= MIN_SECONDS, "and the level takes at least %.0f s (%.0f s)" % [MIN_SECONDS, seconds])
	await _unload()


func _play_careless(file: String) -> void:
	await _load(file)
	await _tap("interact")
	_hits = 0
	_hit_log.clear()
	var start_frame: int = Engine.get_physics_frames()
	for leg: Dictionary in _level.get_meta("bot_route"):
		if _won or _lost != &"" or _hits >= GameState.MAX_ALARM:
			break
		await _walk(leg["points"], false)
		if leg["action"] == "door":
			await _tap("interact")
	var seconds: float = (Engine.get_physics_frames() - start_frame) / 60.0
	_check(_hits >= GameState.MAX_ALARM or _lost != &"",
		"careless bot loses (after %.0f s: %d hits, lost '%s')" % [seconds, _hits, _lost])
	await _unload()


func _on_hit(at: Vector2, source: Node) -> void:
	_hits += 1
	_hit_log.append("%s at %s" % [source.name, Vector2i(at)])


# --- Camera trap rules ------------------------------------------------------

func _camera_rules() -> void:
	print("== camera rules")
	await _load("level_1_clock")
	var camera: SecurityCamera = _camera()
	var player: Player = _player()
	camera.rotation_speed = 0.0
	camera.set_view_angle(0.0)
	var in_view: Vector2 = camera.global_position + Vector2(360.0, 12.0)
	player.global_position = in_view
	var hits: Array[int] = [0]
	var spotted: Array[int] = [0]
	var count_hit := func(_p: Vector2, _s: Node) -> void: hits[0] += 1
	var count_spot := func(_p: Vector2) -> void: spotted[0] += 1
	Events.player_hit.connect(count_hit)
	Events.player_spotted.connect(count_spot)
	await _frames(int(camera.reaction_time * 60.0) - 4)
	_check(camera.is_seeing and hits[0] == 0, "reaction time: seen but not yet detected")
	await _frames(12)
	_check(hits[0] == 1 and spotted[0] == 1 and GameState.alarm_level == 1,
		"one detection = one player_hit, one player_spotted, alarm 1 (hits %d, spotted %d)" % [hits[0], spotted[0]])
	await _frames(int(camera.detection_cooldown * 60.0) - 30)
	_check(hits[0] == 1, "cooldown: no second detection right away")
	await _frames(60)
	_check(hits[0] == 2, "staying in view after the cooldown counts again (hits %d)" % hits[0])
	player.hide_in(camera)
	await _frames(5)
	_check(not camera.is_seeing, "a hidden player is not seen")
	player.unhide()
	Events.cameras_disabled.emit()
	await _frames(5)
	_check(not camera.enabled and not camera.is_seeing, "cameras_disabled switches the camera off")
	Events.player_hit.disconnect(count_hit)
	Events.player_spotted.disconnect(count_spot)
	await _unload()

	# Speed multiplier at runtime.
	await _load("level_1_clock")
	camera = _camera()
	var a: float = camera.get_view_angle()
	await _frames(30)
	var normal: float = fposmod(camera.get_view_angle() - a, 360.0)
	camera.speed_multiplier = 2.0
	a = camera.get_view_angle()
	await _frames(30)
	var fast: float = fposmod(camera.get_view_angle() - a, 360.0)
	_check(absf(fast - normal * 2.0) < 1.0, "speed_multiplier 2 doubles the rotation (%.1f -> %.1f deg)" % [normal, fast])

	# Lockdown restarts the attempt (checked through the HUD; no real reload here).
	_level.restart_on_lockdown = true
	_level.lockdown_restart_delay = 100.0
	GameState.raise_alarm(GameState.MAX_ALARM)
	await _frames(2)
	_check((_level.get_node("LevelHud") as LevelHud).get_banner().begins_with("LOCKDOWN"), "lockdown banner shows")
	await _unload()


# --- Level select -----------------------------------------------------------

func _menu_flow() -> void:
	print("== level select")
	GameState.reset()
	# Detach this test from "current scene", so scene changes do not free it.
	get_tree().current_scene = null
	get_tree().change_scene_to_file(LEVEL_SELECT)
	await _scene_named("LevelSelect")
	var names: Array[String] = ["Level1Clock", "Level2Shadows", "Level3Flip", "Level4TwoRoutes", "Level5Caught"]
	for i in names.size():
		_key(KEY_1 + i)
		var loaded: bool = await _scene_named(names[i])
		_check(loaded, "key %d loads %s" % [i + 1, names[i]])
		_key(KEY_ESCAPE)
		var back: bool = await _scene_named("LevelSelect")
		_check(back, "Esc returns to the level select")
	get_tree().current_scene.queue_free()
	await _frames(3)


func _key(code: int) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code as Key
		event.physical_keycode = code as Key
		event.pressed = pressed
		Input.parse_input_event(event)


func _scene_named(scene_name: String) -> bool:
	for i in 60:
		await get_tree().process_frame
		var scene: Node = get_tree().current_scene
		if scene != null and scene.name == scene_name:
			await _frames(3)
			return true
	return false


# --- Prediction and planning -------------------------------------------------

## Everything near a path that could hurt, with what is needed to predict it.
func _gather(points: PackedVector2Array) -> Dictionary:
	var area := Rect2(_player().global_position, Vector2.ZERO)
	for point: Vector2 in points:
		area = area.expand(point)
	var cameras: Array[Dictionary] = []
	for camera: SecurityCamera in _level.get_cameras():
		var reach: float = camera.cone_range + camera.pillar_radius + 32.0
		if camera.enabled and area.grow(reach).has_point(camera.global_position):
			cameras.append({"node": camera, "angles": camera.predict_angles(int((MAX_WAIT + HORIZON) / STEP), STEP),
				"original": camera.get_view_angle()})
	var lasers: Array[LaserTrap] = []
	for laser: LaserTrap in _level.get_lasers():
		var margin: float = laser.length + 32.0
		if laser is MovingLaser:
			margin += (laser as MovingLaser).travel.length()
		if laser.enabled and area.grow(margin).has_point(laser.global_position):
			lasers.append(laser)
	var turrets: Array[Dictionary] = []
	for turret: LaserTurret in _level.get_turrets():
		if not turret.enabled or not area.grow(turret.pulse_range + 64.0).has_point(turret.global_position):
			continue
		var volleys: Array[Dictionary] = turret.get_live_volleys()
		var upcoming: Array[Dictionary] = []
		var offset: int = 0
		while turret.get_time_to_volley(offset) <= MAX_WAIT + HORIZON:
			var index: int = turret.get_next_volley_index() + offset
			var entry: Dictionary = {"time": turret.get_time_to_volley(offset), "index": index}
			# Rings do not depend on the player: build them once.
			if turret.pattern == LaserTurret.Pattern.RING:
				entry.merge(turret.build_volley(index, Vector2.INF))
			upcoming.append(entry)
			offset += 1
		turrets.append({"node": turret, "live": volleys, "upcoming": upcoming})
	return {"cameras": cameras, "lasers": lasers, "turrets": turrets}


## Would a beam or a pulse touch a player standing at `at`, `time` s from now?
## `fired` holds the volleys fired between now and then, per turret.
func _light_at(world: Dictionary, fired: Array, at: Vector2, time: float) -> String:
	var body: Vector2 = at + SecurityCamera.PLAYER_CENTER
	for laser: LaserTrap in world["lasers"]:
		if laser.off_time > 0.0:
			var cycle: float = laser.on_time + laser.off_time
			var clock: float = laser.get("_clock")
			if fposmod(clock + time + laser.phase_offset, cycle) >= laser.on_time:
				continue
		var from: Vector2 = laser.global_position
		if laser is MovingLaser:
			from = (laser as MovingLaser).get_position_after(time)
		var length: float = laser.get("_effective_length")
		var to: Vector2 = from + Vector2.from_angle(deg_to_rad(laser.angle_degrees)) * length
		if Geometry2D.get_closest_point_to_segment(body, from, to).distance_to(body) < LASER_REACH:
			return laser.name
	var turrets: Array = world["turrets"]
	for i in turrets.size():
		var turret: LaserTurret = turrets[i]["node"]
		for volley: Dictionary in turrets[i]["live"] + fired[i]:
			var age: float = time - float(volley["time"])
			var traveled: float = age * turret.pulse_speed
			if age < 0.0 or traveled > turret.pulse_range:
				continue
			var directions: PackedVector2Array = volley["directions"]
			var distances: PackedFloat32Array = volley["distances"]
			for n in directions.size():
				if traveled <= distances[n]:
					var pulse: Vector2 = turret.global_position + directions[n] * (LaserTurret.MUZZLE + traveled)
					if pulse.distance_squared_to(body) < PULSE_REACH_SQ:
						return turret.name
	return ""


## Add the volleys that fire up to `time`, aimed at a player standing at `at`.
func _fire_until(world: Dictionary, fired: Array, next: Array[int], time: float, at: Vector2) -> void:
	var turrets: Array = world["turrets"]
	for i in turrets.size():
		var upcoming: Array = turrets[i]["upcoming"]
		while next[i] < upcoming.size() and float(upcoming[next[i]]["time"]) <= time:
			var entry: Dictionary = upcoming[next[i]]
			if not entry.has("directions"):
				var turret: LaserTurret = turrets[i]["node"]
				var volley: Dictionary = turret.build_volley(entry["index"], at + SecurityCamera.PLAYER_CENTER)
				volley["time"] = entry["time"]
				fired[i].append(volley)
			else:
				fired[i].append(entry)
			next[i] += 1
			while fired[i].size() > 24:
				fired[i].pop_front()


## A copy of the player's movement (Player._physics_normal / _physics_roll),
## without collisions: the routes keep clear of walls.
class Ghost:
	var position := Vector2.ZERO
	var velocity := Vector2.ZERO
	var roll_time: float = -1.0
	var roll_direction := Vector2.ZERO
	var cooldown: float = 0.0
	var waypoint: int = 0
	## A dodge was pressed last frame; the roll starts on this one.
	var pending: bool = false

	func is_rolling() -> bool:
		return roll_time >= 0.0

	func move(player: Player, direction: Vector2, roll: bool, delta: float) -> void:
		cooldown = maxf(cooldown - delta, 0.0)
		if roll_time >= 0.0:
			roll_time += delta
			var t: float = clampf(roll_time / player.roll_duration, 0.0, 1.0)
			velocity = roll_direction * lerpf(player.roll_start_speed, player.roll_end_speed, t * t)
			if t >= 1.0:
				roll_time = -1.0
				cooldown = player.roll_cooldown
				velocity = roll_direction * minf(player.roll_end_speed, player.max_speed)
		else:
			if direction != Vector2.ZERO:
				velocity = velocity.move_toward(direction * player.max_speed, player.acceleration * delta)
			else:
				velocity = velocity.move_toward(Vector2.ZERO, player.friction * delta)
			if pending and cooldown <= 0.0:
				roll_time = 0.0
				roll_direction = direction if direction != Vector2.ZERO else velocity.normalized()
				velocity = roll_direction * player.roll_start_speed
		pending = roll
		position += velocity * delta


func _ghost_of(player: Player) -> Ghost:
	var ghost := Ghost.new()
	ghost.position = player.global_position
	ghost.velocity = player.velocity
	if player.is_rolling():
		ghost.roll_time = player.get("_roll_time")
		ghost.roll_direction = player.get("_roll_dir")
	ghost.cooldown = player.get("_roll_cooldown_left")
	ghost.pending = _dodge_pending
	return ghost


## What a bot does on a frame while walking towards `target`: walk, roll through
## light that is about to hit, or stop for it if a roll is not ready.
func _decide(world: Dictionary, ghost: Ghost, target: Vector2, time: float) -> Dictionary:
	var player: Player = _player()
	var direction: Vector2 = ghost.position.direction_to(target)
	if ghost.is_rolling() or ghost.pending:
		return {"direction": direction, "roll": false}
	var fired: Array = []
	var next: Array[int] = []
	for turret: Dictionary in world["turrets"]:
		fired.append([])
		next.append(0)
	for ahead: float in [0.05, 0.1, 0.15]:
		var there: Vector2 = ghost.position + direction * player.max_speed * ahead
		_fire_until(world, fired, next, time + ahead, there)
		if _light_at(world, fired, there, time + ahead) == "":
			continue
		if ghost.cooldown <= 0.0 and _can_roll(ghost.position, direction):
			return {"direction": direction, "roll": true}
		if _light_at(world, fired, ghost.position, time + ahead) == "":
			return {"direction": Vector2.ZERO, "roll": false}
	return {"direction": direction, "roll": false}


## A roll goes straight: don't start one that would end up against a wall or prop.
func _can_roll(from: Vector2, direction: Vector2) -> bool:
	var shape := CircleShape2D.new()
	shape.radius = 16.0
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.collision_mask = 1
	query.transform = Transform2D(0.0, from + SecurityCamera.PLAYER_CENTER)
	query.motion = direction * ROLL_REACH
	return _player().get_world_2d().direct_space_state.cast_motion(query)[0] >= 1.0


## Predicted hits if the player waits `delay` s and then walks the path.
## Stops counting above `limit`.
func _simulate(world: Dictionary, points: PackedVector2Array, delay: float, limit: int) -> int:
	var player: Player = _player()
	var ghost: Ghost = _ghost_of(player)
	var fired: Array = []
	var next: Array[int] = []
	for turret: Dictionary in world["turrets"]:
		fired.append([])
		next.append(0)
	var cameras: Array = world["cameras"]
	var sight: Array[float] = []
	var cooldown: Array[float] = []
	for camera: Dictionary in cameras:
		sight.append(0.0)
		cooldown.append(0.0)
	var grace: float = player.get("_hit_grace_left")
	var hits: int = 0
	var wait_frames: int = roundi(delay / STEP)
	for frame in wait_frames + int(HORIZON / STEP):
		var now: float = frame * STEP
		var time: float = now + STEP
		var direction := Vector2.ZERO
		var roll: bool = false
		if frame >= wait_frames:
			while ghost.waypoint < points.size() and ghost.position.distance_to(points[ghost.waypoint]) <= ARRIVED:
				ghost.waypoint += 1
			if ghost.waypoint >= points.size():
				break
			var choice: Dictionary = _decide(world, ghost, points[ghost.waypoint], now)
			direction = choice["direction"]
			roll = choice["roll"]
		# Hazards run before the player moves.
		_fire_until(world, fired, next, time, ghost.position)
		grace -= STEP
		var invulnerable: bool = ghost.is_rolling() and ghost.roll_time <= player.roll_iframe_end
		var hit: bool = grace <= 0.0 and not invulnerable and _light_at(world, fired, ghost.position, time) != ""
		for i in cameras.size():
			var camera: SecurityCamera = cameras[i]["node"]
			cooldown[i] -= STEP
			var angles: PackedFloat32Array = cameras[i]["angles"]
			camera.set_view_angle(angles[mini(frame + 1, angles.size() - 1)])
			sight[i] = sight[i] + STEP if camera.can_see(ghost.position + SecurityCamera.PLAYER_CENTER) else 0.0
			if sight[i] > camera.reaction_time - 0.05 and cooldown[i] <= 0.0 and grace <= 0.0 and not invulnerable:
				hit = true
				cooldown[i] = camera.detection_cooldown
		if hit:
			hits += 1
			grace = player.hit_grace_time
			if hits > limit:
				break
		ghost.move(player, direction, roll, STEP)
	return hits


## How long to wait before walking this path. Weighs waiting against predicted
## hits: far from the inspector a hit is worth avoiding for a long time, with him
## close behind it is better to take it than to stand still.
func _plan(points: PackedVector2Array) -> float:
	var world: Dictionary = _gather(points)
	var penalty: float = 20.0
	var patience: float = MAX_WAIT
	if _level.chaser != null:
		var gap: float = _level.chaser.global_position.distance_to(_player().global_position)
		patience = clampf((gap - 160.0) / _level.chaser.current_speed(), 0.0, MAX_WAIT)
		if gap < 1000.0 and _hits < MAX_HITS:
			penalty = 5.0
	var best_delay: float = 0.0
	var best_cost: float = INF
	var best_hits: int = 0
	for i in int(patience / WAIT_STEP) + 1:
		var delay: float = i * WAIT_STEP
		if delay >= best_cost:
			break
		var limit: int = 9 if best_cost == INF else int((best_cost - delay) / penalty)
		var hits: int = _simulate(world, points, delay, limit)
		# A window must also survive being a little late.
		if hits == 0 and _simulate(world, points, delay + 0.07, 0) > 0:
			hits = 1
		var cost: float = delay + hits * penalty
		if cost < best_cost:
			best_cost = cost
			best_delay = delay
			best_hits = hits
	for camera: Dictionary in world["cameras"]:
		(camera["node"] as SecurityCamera).set_view_angle(camera["original"])
	_planned_hits = best_hits
	return best_delay


# --- Driving the player -----------------------------------------------------

## Walk the waypoints with the move actions; `careful` = roll through light.
func _walk(points: PackedVector2Array, careful: bool) -> void:
	var player: Player = _player()
	var world: Dictionary = _gather(points) if careful else {}
	if careful:
		world["cameras"] = []
	for target: Vector2 in points:
		var frames: int = 0
		while player.global_position.distance_to(target) > ARRIVED and frames < 900:
			if _won or _lost != &"" or (not careful and _hits >= GameState.MAX_ALARM):
				_release_moves()
				return
			var direction: Vector2 = player.global_position.direction_to(target)
			var roll: bool = false
			if careful:
				_refresh(world)
				var ghost: Ghost = _ghost_of(player)
				var choice: Dictionary = _decide(world, ghost, target, 0.0)
				direction = choice["direction"]
				roll = choice["roll"]
			_steer(direction)
			if roll:
				Input.action_press("dodge")
			_dodge_pending = roll
			await get_tree().physics_frame
			Input.action_release("dodge")
			if _level.chaser != null:
				_min_chaser = minf(_min_chaser, _level.chaser.global_position.distance_to(player.global_position))
			frames += 1
		if frames >= 900:
			_check(false, "player got stuck on the way to %s (at %s)" % [target, player.global_position])
	_release_moves()


## Update the turret part of a prediction to "now" (cheap enough for every frame).
func _refresh(world: Dictionary) -> void:
	for entry: Dictionary in world["turrets"]:
		var turret: LaserTurret = entry["node"]
		entry["live"] = turret.get_live_volleys()
		var upcoming: Array[Dictionary] = []
		var offset: int = 0
		while turret.get_time_to_volley(offset) <= 0.3:
			upcoming.append({"time": turret.get_time_to_volley(offset), "index": turret.get_next_volley_index() + offset})
			offset += 1
		entry["upcoming"] = upcoming


func _steer(direction: Vector2) -> void:
	_release_moves()
	if direction.x > 0.0:
		Input.action_press("move_right", direction.x)
	elif direction.x < 0.0:
		Input.action_press("move_left", -direction.x)
	if direction.y > 0.0:
		Input.action_press("move_down", direction.y)
	elif direction.y < 0.0:
		Input.action_press("move_up", -direction.y)


func _release_moves() -> void:
	for action: String in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(action)


func _tap(action: String) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)
	await _frames(2)


# --- Helpers ----------------------------------------------------------------

func _load(file: String) -> void:
	GameState.reset()
	_won = false
	_lost = &""
	_level = (load(DIR + file + ".tscn") as PackedScene).instantiate() as LevelBase
	# Count hits instead of reloading the scene under the test.
	_level.restart_on_lockdown = false
	add_child(_level)
	await _frames(5)


func _unload() -> void:
	_release_moves()
	_level.queue_free()
	_level = null
	await _frames(3)


func _player() -> Player:
	return _level.get_node("World/Player") as Player


func _camera() -> SecurityCamera:
	return _level.get_node("World/SecurityCamera") as SecurityCamera


func _nearest_door() -> Door:
	var best: Door = null
	var distance: float = INF
	for door: Door in _level.get_doors():
		var center: Vector2 = door.global_position + Vector2(door.size_tiles.x, -door.size_tiles.y) * Door.TILE * 0.5
		if center.distance_to(_player().global_position) < distance:
			distance = center.distance_to(_player().global_position)
			best = door
	return best


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok   ", label)
	else:
		_failures += 1
		print("  FAIL ", label)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _seconds(seconds: float) -> void:
	await _frames(roundi(seconds * 60.0))


func _until(condition: Callable, max_frames: int = 600) -> void:
	for i in max_frames:
		if condition.call():
			return
		await get_tree().physics_frame


func _watchdog() -> void:
	await _frames(TIMEOUT_FRAMES)
	print("LEVEL TEST: TIMEOUT")
	get_tree().quit(2)
