extends Node
## Headless test of the first-level prototypes. Owned by area D.
##   godot --headless --fixed-fps 60 res://tests/level_prototypes_test.tscn
## Exit code 0 = all checks passed.
##
## For each level it checks the shared rules, then PLAYS it: it searches for safe
## moments to start walking (using the camera's real can_see()), and steers the
## player along a route with the normal input actions.
## The "safe start window" lines show how forgiving a level is: use them when
## tuning camera speeds and angles.

const DIR := "res://scenes/levels/"
const LEVEL_SELECT := "res://scenes/ui/level_select.tscn"
const TIMEOUT_FRAMES := 60 * 600

const ROUTE_1: Array[Vector2] = [Vector2(84, 104), Vector2(120, 70), Vector2(180, 48),
	Vector2(260, 48), Vector2(340, 70), Vector2(390, 110), Vector2(418, 142)]
const ROUTE_2: Array[Vector2] = [Vector2(100, 96), Vector2(128, 68), Vector2(180, 46),
	Vector2(270, 46), Vector2(350, 68), Vector2(390, 110), Vector2(418, 142)]
const ROUTE_3_HALL: Array[Vector2] = [Vector2(68, 100), Vector2(110, 66), Vector2(192, 46),
	Vector2(280, 66), Vector2(340, 110), Vector2(380, 144)]
const ROUTE_3_CORRIDOR: Array[Vector2] = [Vector2(480, 144), Vector2(576, 144), Vector2(720, 144)]
const LASERS_3_X: Array[float] = [464.0, 560.0, 656.0]
const ROUTE_4_CENTER: Array[Vector2] = [Vector2(86, 156), Vector2(130, 154), Vector2(240, 134),
	Vector2(320, 120), Vector2(434, 104)]
const ROUTE_4_SIDE_A: Array[Vector2] = [Vector2(76, 154), Vector2(42, 168), Vector2(42, 232),
	Vector2(214, 232)]
const ROUTE_4_SIDE_B: Array[Vector2] = [Vector2(272, 232), Vector2(440, 232), Vector2(440, 168),
	Vector2(436, 106)]
const ROUTE_5_VAULT: Array[Vector2] = [Vector2(56, 90), Vector2(110, 58), Vector2(168, 46),
	Vector2(230, 56), Vector2(290, 100), Vector2(326, 142)]
const ROUTE_5_ESCAPE: Array[Vector2] = [Vector2(390, 156), Vector2(450, 182), Vector2(505, 200),
	Vector2(545, 232), Vector2(600, 242)]

var _failures: int = 0
var _won: bool = false
var _lost: StringName = &""
var _level: Node = null


func _ready() -> void:
	Events.game_won.connect(func() -> void: _won = true)
	Events.game_lost.connect(func(reason: StringName) -> void: _lost = reason)
	_watchdog()
	await _run()
	print("LEVEL TEST: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _run() -> void:
	for file: String in ["level_1_clock", "level_2_shadows", "level_3_flip",
			"level_4_two_routes", "level_5_caught"]:
		print("== ", file)
		await _common_checks(file)
	await _play_simple("level_1_clock", ROUTE_1, 0.15)
	await _play_simple("level_2_shadows", ROUTE_2, 0.15)
	await _play_level_3()
	await _play_level_4()
	await _play_level_5()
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

	# Exit before the theft: hint, no win.
	player.global_position = exit.global_position + Vector2(0.0, exit.size.y * 0.5)
	camera.enabled = false
	await _frames(5)
	_check(exit.is_hint_visible() and not _won, "exit without diamond shows the hint")
	camera.enabled = true
	player.global_position = start
	await _frames(5)

	# E steals the diamond.
	await _tap("interact")
	_check(diamond.is_taken and GameState.has_diamond, "E steals the diamond")
	_check(not diamond.is_prompt_visible(), "prompt disappears after the theft")

	# Standing still behind the wall is safe, even after the rules change.
	await _frames(60 * 12)
	_check(GameState.alarm_level == 0, "waiting at the start for 12 s stays safe (alarm %d)" % GameState.alarm_level)
	await _unload()


# --- Playthroughs -----------------------------------------------------------

func _play_simple(file: String, route: Array[Vector2], min_window: float) -> void:
	print("== play ", file)
	await _load(file)
	await _tap("interact")
	var delay: float = _plan(route, _camera(), 1.0, 0.0, min_window, "walk")
	if delay >= 0.0:
		await _seconds(delay)
		await _walk(route)
		await _frames(10)
		_check(_won and GameState.alarm_level == 0, "reaches the exit unseen (won %s, alarm %d)" % [_won, GameState.alarm_level])
	await _unload()


func _play_level_3() -> void:
	print("== play level_3_flip")
	await _load("level_3_flip")
	var camera: SecurityCamera = _camera()
	var lasers: Array[LaserTrap] = []
	lasers.assign(_level.call("get_lasers"))
	_check(lasers.size() == 3 and lasers.all(func(l: LaserTrap) -> bool: return not l.enabled),
		"lasers are off before the theft")
	_check(not (_level.get_node("AlertLight") as AlertLight).is_alert, "light is normal before the theft")
	await _tap("interact")
	_check(lasers.all(func(l: LaserTrap) -> bool: return l.enabled), "theft switches the lasers on")
	_check((_level.get_node("AlertLight") as AlertLight).is_alert, "theft turns the light red")
	var alert: float = _level.get("alert_speed_multiplier")
	var spin: float = _level.get("spin_up_time")
	var delay: float = _plan(ROUTE_3_HALL, camera, alert, spin, 0.15, "hall")
	if delay >= 0.0:
		await _seconds(delay)
		await _walk(ROUTE_3_HALL)
		_check(camera.speed_multiplier > 2.0, "camera sped up (x%.1f)" % camera.speed_multiplier)
		_check(GameState.alarm_level == 0, "crosses the hall unseen (alarm %d)" % GameState.alarm_level)
		await _walk(ROUTE_3_CORRIDOR, LASERS_3_X)
		await _frames(10)
		_check(_won and GameState.alarm_level == 0, "rolls through all three lasers (won %s, alarm %d)" % [_won, GameState.alarm_level])
	await _unload()

	# Walking through without rolling must cost alarm.
	await _load("level_3_flip")
	await _tap("interact")
	_camera().enabled = false
	_player().global_position = ROUTE_3_HALL[-1]
	await _walk(ROUTE_3_CORRIDOR)
	_check(GameState.alarm_level >= 2, "walking through the lasers raises the alarm (alarm %d)" % GameState.alarm_level)
	await _unload()


func _play_level_4() -> void:
	print("== play level_4_two_routes")
	# Short route across the center.
	await _load("level_4_two_routes")
	await _tap("interact")
	var camera: SecurityCamera = _camera()
	var delay: float = _plan(ROUTE_4_CENTER, camera, 1.0, 0.0, 0.1, "short route")
	if delay >= 0.0:
		await _seconds(delay)
		await _walk(ROUTE_4_CENTER)
		await _frames(10)
		_check(_won and GameState.alarm_level == 0, "short route works (won %s, alarm %d)" % [_won, GameState.alarm_level])
	await _unload()

	# Long route behind the wall.
	await _load("level_4_two_routes")
	await _tap("interact")
	camera = _camera()
	var side: Array[Vector2] = []
	side.append_array(ROUTE_4_SIDE_A)
	side.append_array(ROUTE_4_SIDE_B)
	var exposed: int = 0
	var original: float = camera.get_view_angle()
	var samples: PackedVector2Array = _sample(_player().global_position, side, 4.0)
	for degrees in range(0, 360, 2):
		camera.set_view_angle(float(degrees))
		for point: Vector2 in samples:
			if camera.can_see(point + SecurityCamera.PLAYER_CENTER):
				exposed += 1
	camera.set_view_angle(original)
	_check(exposed == 0, "side corridor route is never visible to the camera (%d hits)" % exposed)
	var laser := _level.get_node("World/CorridorLaser") as LaserTrap
	await _walk(ROUTE_4_SIDE_A)
	await _until(func() -> bool: return laser.is_on)
	await _until(func() -> bool: return not laser.is_on)
	await _walk(ROUTE_4_SIDE_B)
	await _frames(10)
	_check(_won and GameState.alarm_level == 0, "long route works by waiting for the laser (won %s, alarm %d)" % [_won, GameState.alarm_level])
	await _unload()


func _play_level_5() -> void:
	print("== play level_5_caught")
	for reaction: float in [0.3, 0.8, 1.5, 2.2, 3.0]:
		await _escape_level_5(reaction)
		_check(_won, "player who reacts after %.1f s escapes (won %s, lost '%s')" % [reaction, _won, _lost])
		await _unload()

	# Standing still after the alarm gets you caught.
	await _escape_level_5(-1.0)
	_check(_lost == &"caught", "standing still gets you caught (lost '%s')" % _lost)
	await _unload()


## reaction < 0 = never run.
func _escape_level_5(reaction: float) -> void:
	await _load("level_5_caught")
	var trap := _level.get_node("World/TrapCamera") as SecurityCamera
	_check(not trap.enabled, "second camera sleeps before the theft")
	await _tap("interact")
	var delay: float = _plan(ROUTE_5_VAULT, _camera(), 1.0, 0.0, 0.15, "vault")
	if delay < 0.0:
		return
	await _seconds(delay)
	await _walk(ROUTE_5_VAULT)
	_check(GameState.alarm_level == 0 and not _level.get("is_triggered"), "leaves the vault unseen")
	# Walk into the gallery until the camera gets us.
	await _walk([ROUTE_5_ESCAPE[0]] as Array[Vector2], [], func() -> bool: return _level.get("is_triggered"))
	_check(_level.get("is_triggered"), "the gallery camera cannot be avoided")
	if reaction < 0.0:
		await _until(func() -> bool: return _lost != &"", 60 * 15)
		return
	await _seconds(reaction)
	await _walk(ROUTE_5_ESCAPE)
	await _frames(10)
	var chaser := _level.get("chaser") as TempChaseInspector
	if chaser != null:
		print("        chaser distance at the end: %.0f px, alarm %d" %
			[chaser.global_position.distance_to(_player().global_position), GameState.alarm_level])
	_check(chaser != null, "inspector entered")


# --- Camera trap rules ------------------------------------------------------

func _camera_rules() -> void:
	print("== camera rules")
	await _load("level_1_clock")
	var camera: SecurityCamera = _camera()
	var player: Player = _player()
	camera.rotation_speed = 0.0
	camera.set_view_angle(0.0)
	var in_view: Vector2 = camera.global_position + Vector2(90.0, 3.0)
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
	_level.set("lockdown_restart_delay", 100.0)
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


# --- Planning ---------------------------------------------------------------

## Looks for start delays (within one camera turn from now) at which walking the
## route without stopping is never detected. Returns the middle of the widest
## such window, or -1.
func _plan(route: Array[Vector2], camera: SecurityCamera, alert: float, spin: float,
		min_fraction: float, label: String) -> float:
	var step: float = 1.0 / 30.0
	var points: PackedVector2Array = _sample(_player().global_position, route, _player().max_speed * step)
	var original: float = camera.get_view_angle()
	var period: float = 360.0 / (absf(camera.rotation_speed) * alert)
	var count: int = ceili(period / 0.1)
	var safe: Array[bool] = []
	for i in count:
		var delay: float = i * 0.1
		var seen_for: float = 0.0
		var ok: bool = true
		for n in points.size():
			var t: float = delay + n * step
			camera.set_view_angle(original + camera.rotation_speed * _turn_time(t, alert, spin))
			seen_for = seen_for + step if camera.can_see(points[n] + SecurityCamera.PLAYER_CENTER) else 0.0
			# Keep a little margin below the real reaction time.
			if seen_for > camera.reaction_time - 0.07:
				ok = false
				break
		safe.append(ok)
	camera.set_view_angle(original)

	var best_start: int = -1
	var best_length: int = 0
	var length: int = 0
	for i in count * 2:
		length = length + 1 if safe[i % count] else 0
		if length > best_length and length <= count and i - length + 1 < count:
			best_length = length
			best_start = i - length + 1
	var fraction: float = float(safe.count(true)) / float(count)
	print("        safe start window, %s: %d%% of the time, widest %.1f s (turn %.1f s, walk %.1f s)" %
		[label, roundi(fraction * 100.0), best_length * 0.1, period, points.size() * step])
	_check(fraction >= min_fraction, "%s: safe window is at least %d%%" % [label, roundi(min_fraction * 100.0)])
	if best_start < 0:
		return -1.0
	return (best_start + (best_length - 1) * 0.5) * 0.1


## Effective "unmultiplied" rotation time after t seconds, with a linear spin-up
## from x1 to x alert over spin seconds.
func _turn_time(t: float, alert: float, spin: float) -> float:
	if spin <= 0.0:
		return t * alert
	if t < spin:
		return t + (alert - 1.0) * t * t / (2.0 * spin)
	return spin * (1.0 + alert) * 0.5 + alert * (t - spin)


## Points along the polyline from `from`, one every `spacing` px.
func _sample(from: Vector2, route: Array[Vector2], spacing: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var position: Vector2 = from
	for target: Vector2 in route:
		while position.distance_to(target) > spacing:
			position = position.move_toward(target, spacing)
			points.append(position)
		position = target
		points.append(position)
	return points


# --- Driving the player -----------------------------------------------------

## Walk the waypoints with the move actions. Rolls shortly before each x in roll_at.
func _walk(route: Array, roll_at: Array = [], stop_when: Callable = Callable()) -> void:
	var player: Player = _player()
	var rolled: Array[float] = []
	for target: Vector2 in route:
		var frames: int = 0
		while player.global_position.distance_to(target) > 3.0 and frames < 600:
			if _won or _lost != &"" or (stop_when.is_valid() and stop_when.call()):
				_release_moves()
				return
			_steer(player.global_position.direction_to(target))
			for x: float in roll_at:
				var gap: float = x - player.global_position.x
				if gap > 0.0 and gap < 18.0 and not rolled.has(x) and not player.is_rolling():
					rolled.append(x)
					Input.action_press("dodge")
			await get_tree().physics_frame
			Input.action_release("dodge")
			frames += 1
		if frames >= 600:
			_check(false, "player got stuck on the way to %s (at %s)" % [target, player.global_position])
	_release_moves()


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
	_level = (load(DIR + file + ".tscn") as PackedScene).instantiate()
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
