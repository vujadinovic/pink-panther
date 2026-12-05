extends Node
## Abilities and hazards on ALL maps (MapCatalog.list_maps()).
## Run: godot --headless --fixed-fps 60 res://tests/maps_abilities/maps_abilities_test.tscn
## Optional after "--": maps=id1,id2 (only these maps), quick (fewer samples), seed=N.
## Must end with "MAPS ABILITIES TEST: PASS". Per map it checks:
##  1. Painted Door: every exit spot is floor under a wall face, free of bodies, not on a door or an exit hatch,
##     connected to the Panther's spawn; for many Clouseau positions every candidate obeys the distance rules;
##     from many wall-side Panther positions the wall search only returns real wall cells. Counts "no valid spot".
##  2. Paint Spill: the triangle never covers wall cells and never reaches a point behind a wall.
##  3. Lasso: real throws from many places; the pulled Panther is never inside a wall, never jumps, and stops
##     `stop_tiles` from Clouseau.
##  4. DiamondGuard: with the ring as a wall, no part of the map is cut off for Clouseau; the Panther reaches the diamond.
##  5. Hazards: lasers on floor and inside the map, cameras not in walls, their cones are wall-checked.
##  6. Spawns on floor, exits 0-3 and the diamond reachable from both spawns.

const TILE: float = 64.0
const SUB: float = 16.0
const BODY_R: float = 16.0
const BODY_LIFT: float = 12.0
const DOOR_SLOT: int = 2
const SPILL_SLOT: int = 1
const LASSO_SLOT: int = 1

var _failures: Array[String] = []
var _quick: bool = false
var _rng := RandomNumberGenerator.new()
var _only: PackedStringArray = []
## Per map: lines for the summary.
var _summary: Array[String] = []

# Per map state
var _walls: WallsLayer
var _map: Map
var _tag: String = ""


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var seed_value: int = 4242
	for arg: String in OS.get_cmdline_user_args():
		if arg == "quick":
			_quick = true
		elif arg.begins_with("maps="):
			_only = arg.substr(5).split(",")
		elif arg.begins_with("seed="):
			seed_value = int(arg.substr(5))
	_rng.seed = seed_value
	seed(seed_value)
	var maps: Array[Dictionary] = MapCatalog.list_maps()
	for entry: Dictionary in maps:
		var id: String = String(entry["id"])
		if not _only.is_empty() and not _only.has(id):
			continue
		await _test_map(id)
	MapCatalog.selected_id = MapCatalog.DEFAULT_ID
	print("")
	print("---- summary ----")
	for line: String in _summary:
		print(line)
	if _failures.is_empty():
		print("MAPS ABILITIES TEST: PASS")
		get_tree().quit(0)
	else:
		print("MAPS ABILITIES TEST: FAIL (%d)" % _failures.size())
		get_tree().quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append("[%s] %s" % [_tag, message])
		if _failures.size() <= 400:
			print("  FAIL: [%s] %s" % [_tag, message])


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


# ----- grid helpers -----

func _cell_of(p: Vector2) -> Vector2i:
	return _walls.local_to_map(_walls.to_local(p))


func _cell_rect(cell: Vector2i) -> Rect2:
	var top_left: Vector2 = _walls.to_global(_walls.map_to_local(cell)) - Vector2(TILE, TILE) * 0.5
	return Rect2(top_left, Vector2(TILE, TILE))


func _is_wall_at(p: Vector2) -> bool:
	return _walls.is_wall(_cell_of(p))


func _is_floor_at(p: Vector2) -> bool:
	var c: Vector2i = _cell_of(p)
	return _walls.is_floor(c) and not _walls.is_wall(c)


## How deep a circle sits in wall cells (px, 0 = free).
func _circle_depth(center: Vector2, radius: float) -> float:
	var c: Vector2i = _cell_of(center)
	var depth: float = 0.0
	for dx in range(-2, 3):
		for dy in range(-2, 3):
			var cell := Vector2i(c.x + dx, c.y + dy)
			if not _walls.is_wall(cell):
				continue
			var r: Rect2 = _cell_rect(cell)
			var closest := Vector2(clampf(center.x, r.position.x, r.end.x), clampf(center.y, r.position.y, r.end.y))
			var d: float = center.distance_to(closest)
			if center == closest:
				d = -1.0
			depth = maxf(depth, radius - d)
	return depth


## A character with its feet at `feet` fits (floor, clear of walls).
func _feet_ok(feet: Vector2) -> bool:
	return _is_floor_at(feet) and _circle_depth(feet + Vector2(0.0, -BODY_LIFT), BODY_R) <= 0.5


## Deepest wall point (px inside a wall cell) on the segment a-b, sampled every 6 px.
func _segment_wall_depth(a: Vector2, b: Vector2) -> float:
	var length: float = a.distance_to(b)
	var steps: int = maxi(1, int(length / 6.0))
	var worst: float = 0.0
	for i in steps + 1:
		var p: Vector2 = a.lerp(b, float(i) / float(steps))
		var c: Vector2i = _cell_of(p)
		if _walls.is_wall(c):
			var r: Rect2 = _cell_rect(c)
			var inside: float = minf(minf(p.x - r.position.x, r.end.x - p.x), minf(p.y - r.position.y, r.end.y - p.y))
			worst = maxf(worst, inside)
	return worst


## Flood fill over the map on a SUB px grid. Returns Dictionary Vector2i -> true. `ring_radius` (px, distance
## from `ring_center` to the body center; 0 = off) blocks points like the DiamondGuard does.
func _flood(start_feet: Vector2, ring_center: Vector2, ring_radius: float) -> Dictionary:
	var visited: Dictionary = {}
	var start: Vector2i = _sub_of(start_feet)
	var queue: Array[Vector2i] = [start]
	visited[start] = true
	var head: int = 0
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while head < queue.size():
		var s: Vector2i = queue[head]
		head += 1
		for d: Vector2i in dirs:
			var n: Vector2i = s + d
			if visited.has(n):
				continue
			var p: Vector2 = _sub_pos(n)
			if not _feet_ok(p):
				continue
			if ring_radius > 0.0 and (p + Vector2(0.0, -BODY_LIFT)).distance_to(ring_center) < ring_radius:
				continue
			visited[n] = true
			queue.append(n)
	return visited


func _sub_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / SUB), floori(p.y / SUB))


func _sub_pos(s: Vector2i) -> Vector2:
	return (Vector2(s) + Vector2(0.5, 0.5)) * SUB


## True if any visited sub point lies within `radius` of `p`.
func _reaches(visited: Dictionary, p: Vector2, radius: float) -> bool:
	var s: Vector2i = _sub_of(p)
	var n: int = int(ceil(radius / SUB))
	for dx in range(-n, n + 1):
		for dy in range(-n, n + 1):
			var key := Vector2i(s.x + dx, s.y + dy)
			if visited.has(key) and _sub_pos(key).distance_to(p) <= radius:
				return true
	return false


## Nearest passable feet position to `p` (the spawn markers may sit between sub points).
func _snap_feet(p: Vector2) -> Vector2:
	if _feet_ok(p):
		return p
	var best: Vector2 = p
	var best_d: float = INF
	for dx in range(-8, 9):
		for dy in range(-8, 9):
			var q: Vector2 = p + Vector2(dx, dy) * 8.0
			if _feet_ok(q) and q.distance_to(p) < best_d:
				best_d = q.distance_to(p)
				best = q
	return best


func _random_floor_points(count: int) -> Array[Vector2]:
	var cells: Array[Vector2i] = []
	for cell: Vector2i in _walls.floor_layer.get_used_cells():
		if not _walls.is_wall(cell):
			cells.append(cell)
	var result: Array[Vector2] = []
	var guard: int = 0
	while result.size() < count and guard < count * 40 and not cells.is_empty():
		guard += 1
		var cell: Vector2i = cells[_rng.randi() % cells.size()]
		var p: Vector2 = _cell_rect(cell).position + Vector2(_rng.randf_range(0.2, 0.8), _rng.randf_range(0.2, 0.8)) * TILE
		if _feet_ok(p):
			result.append(p)
	return result


# ----- one map -----

func _test_map(id: String) -> void:
	_tag = id
	var start_failures: int = _failures.size()
	MapCatalog.selected_id = id
	var match_node := (load("res://scenes/match/match.tscn") as PackedScene).instantiate() as Match
	match_node.countdown_time = 0.0
	match_node.match_duration = 100000.0
	add_child(match_node)
	await _frames(3)
	_map = match_node.get_map()
	_walls = _map.get_walls()
	var panther: Character = match_node.get_character(Roles.PANTHER)
	var clouseau: Character = match_node.get_character(Roles.CLOUSEAU)
	panther.set_input(ScriptedInput.new())
	clouseau.set_input(ScriptedInput.new())
	var used: Rect2i = _walls.floor_layer.get_used_rect()
	print("== map %s: floor rect %s, doors %d, exits %s ==" % [id, used, _map.get_doors().size(), _map.get_exit_ids()])
	var info: Array[String] = []

	_test_spawns_exits(info)
	_test_guard_ring(info)
	_test_hazards(info)
	_test_spill(panther, info)
	await _test_door(panther, clouseau, info)
	await _test_lasso(panther, clouseau, info)

	match_node.queue_free()
	await _frames(3)
	MatchState.reset()
	var bad: int = _failures.size() - start_failures
	var line: String = "%-17s %s | %s" % [id, "ok" if bad == 0 else "FAILURES %d" % bad, "; ".join(info)]
	_summary.append(line)
	print(line)


# ----- 6 -----

func _test_spawns_exits(info: Array[String]) -> void:
	var p_spawn: Vector2 = _map.get_spawn_position(Roles.PANTHER)
	var c_spawn: Vector2 = _map.get_spawn_position(Roles.CLOUSEAU)
	_check(_is_floor_at(p_spawn), "Panther spawn %s is not on floor" % p_spawn)
	_check(_is_floor_at(c_spawn), "Clouseau spawn %s is not on floor" % c_spawn)
	_check(_circle_depth(p_spawn + Vector2(0, -BODY_LIFT), BODY_R) <= 0.5, "Panther spawn %s overlaps a wall" % p_spawn)
	_check(_circle_depth(c_spawn + Vector2(0, -BODY_LIFT), BODY_R) <= 0.5, "Clouseau spawn %s overlaps a wall" % c_spawn)
	var diamond: Diamond = _map.get_diamond()
	_check(diamond != null, "no diamond")
	var from_p: Dictionary = _flood(_snap_feet(p_spawn), Vector2.ZERO, 0.0)
	var from_c: Dictionary = _flood(_snap_feet(c_spawn), Vector2.ZERO, 0.0)
	_check(from_p.has(_sub_of(_snap_feet(c_spawn))), "Clouseau spawn is not reachable from the Panther spawn")
	if diamond != null:
		var dpos: Vector2 = diamond.global_position
		_check(_reaches(from_p, dpos, 40.0), "diamond %s not reachable from the Panther spawn" % dpos)
		_check(_reaches(from_c, dpos, 40.0), "diamond %s not reachable from the Clouseau spawn" % dpos)
	var ids: Array[int] = _map.get_exit_ids()
	for exit_id: int in [0, 1, 2, 3]:
		_check(ids.has(exit_id), "exit %d missing" % exit_id)
	for exit: ExitZone in _map.get_exits():
		var r: Rect2 = exit.get_rect()
		var center: Vector2 = exit.to_global(r.get_center())
		var slack: float = maxf(r.size.x, r.size.y) * 0.5 + 24.0
		_check(_reaches(from_p, center, slack), "exit %d not reachable from the Panther spawn" % exit.exit_id)
		_check(_reaches(from_c, center, slack), "exit %d not reachable from the Clouseau spawn" % exit.exit_id)
	info.append("reach %d pts" % from_p.size())


# ----- 4 -----

func _test_guard_ring(info: Array[String]) -> void:
	var guard: DiamondGuard = _map.get_node("FloorDecals/DiamondGuard") as DiamondGuard
	_check(guard != null, "no DiamondGuard")
	if guard == null:
		return
	var zone := guard.get_node("Zone") as CollisionShape2D
	var radius: float = (zone.shape as CircleShape2D).radius + BODY_R
	var center: Vector2 = zone.global_position
	var diamond: Vector2 = _map.get_diamond().global_position
	_check(guard.global_position.distance_to(diamond) < 1.0, "guard is not on the diamond")
	var c_spawn: Vector2 = _snap_feet(_map.get_spawn_position(Roles.CLOUSEAU))
	var p_spawn: Vector2 = _snap_feet(_map.get_spawn_position(Roles.PANTHER))
	_check((c_spawn + Vector2(0, -BODY_LIFT)).distance_to(center) > radius, "Clouseau spawn is inside the ring")
	var free: Dictionary = _flood(c_spawn, Vector2.ZERO, 0.0)
	var ringed: Dictionary = _flood(c_spawn, center, radius)
	var cut: int = 0
	var inside: int = 0
	var first_cut := Vector2.ZERO
	for s: Vector2i in free:
		var p: Vector2 = _sub_pos(s)
		if (p + Vector2(0, -BODY_LIFT)).distance_to(center) < radius:
			inside += 1
			continue
		if not ringed.has(s):
			cut += 1
			first_cut = p
	_check(cut == 0, "the DiamondGuard ring cuts off %d sub points for Clouseau (e.g. at %s)" % [cut, first_cut])
	# The Panther is not blocked by the ring.
	var panther_flood: Dictionary = _flood(p_spawn, Vector2.ZERO, 0.0)
	_check(_reaches(panther_flood, diamond, 40.0), "the Panther cannot reach the diamond")
	info.append("ring takes %d pts, cut %d" % [inside, cut])


# ----- 5 -----

func _test_hazards(info: Array[String]) -> void:
	var hazards: Node = _map.get_node("World/Hazards")
	var lasers: int = 0
	var cameras: int = 0
	var cam_checks: int = 0
	var bounds: Rect2i = _walls.floor_layer.get_used_rect()
	for h: Node in hazards.get_children():
		var laser := h as LaserBarrier
		if laser != null:
			lasers += 1
			var dir: Vector2 = Vector2.RIGHT.rotated(deg_to_rad(laser.angle_degrees))
			_check(laser.length >= TILE * 0.5, "laser %s too short (%.0f)" % [laser.name, laser.length])
			var steps: int = int(laser.length / 16.0)
			for i in range(1, steps):
				var p: Vector2 = laser.global_position + dir * (float(i) * 16.0)
				if not _is_floor_at(p):
					_check(false, "laser %s at %s: beam point %s (%.0f px along) is not on floor" % [laser.name, laser.global_position, p, i * 16.0])
					break
			_check(bounds.has_point(_cell_of(laser.global_position)), "laser %s outside the map" % laser.name)
			_check(bounds.has_point(_cell_of(laser.global_position + dir * laser.length)), "laser %s ends outside the map" % laser.name)
		var cam := h as SecurityCamera
		if cam != null:
			cameras += 1
			_check(bounds.has_point(_cell_of(cam.global_position)), "camera %s outside the map" % cam.name)
			_check(not _is_wall_at(cam.global_position + Vector2(0, -1)), "camera %s at %s is inside a wall" % [cam.name, cam.global_position])
			_check(_is_floor_at(cam.global_position + Vector2(0, -1)), "camera %s at %s is not on floor" % [cam.name, cam.global_position])
			# Cone wall check: whenever _can_see says yes, no wall may lie on the line (independent grid ray).
			var targets: Array[Vector2] = _random_floor_points(150 if _quick else 600)
			for t: Vector2 in targets:
				var to: Vector2 = t - cam.global_position
				if to.length() > cam.cone_range or to.length() < 20.0:
					continue
				cam._angle = rad_to_deg(to.angle())
				var sees: bool = cam._can_see(t)
				cam_checks += 1
				if sees:
					var depth: float = _segment_wall_depth(cam.global_position + to.normalized() * 12.0, t)
					_check(depth < 4.0, "camera %s at %s sees %s through a wall (%.0f px deep)" % [cam.name, cam.global_position, t, depth])
	info.append("lasers %d cameras %d (%d cone checks)" % [lasers, cameras, cam_checks])


# ----- 2 -----

func _test_spill(panther: Character, info: Array[String]) -> void:
	var ability := panther.get_abilities().get_ability(SPILL_SLOT) as PaintSpillAbility
	_check(ability != null, "slot 2 is not Paint Spill")
	if ability == null:
		return
	var samples: int = 25 if _quick else 120
	var dirs: Array[Vector2] = [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN,
			Vector2(1, 1).normalized(), Vector2(-1, 1).normalized(), Vector2(1, -1).normalized(), Vector2(-1, -1).normalized()]
	var bad: int = 0
	var total: int = 0
	var pts: Array[Vector2] = _random_floor_points(samples)
	# Also positions hugging walls (as close as the body allows).
	var hug: Array[Vector2] = []
	for p: Vector2 in pts:
		for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var q: Vector2 = p
			for i in 40:
				var n: Vector2 = q + d * 4.0
				if not _feet_ok(n):
					break
				q = n
			hug.append(q)
	pts.append_array(hug)
	for p: Vector2 in pts:
		for dir: Vector2 in dirs:
			total += 1
			var poly: PackedVector2Array = ability._build_triangle(p, dir)
			if poly.size() < 4:
				continue
			var global_poly := PackedVector2Array()
			for v: Vector2 in poly:
				global_poly.append(p + v)
			var worst: float = 0.0
			var worst_at := Vector2.ZERO
			for i in range(1, global_poly.size() - 1):
				var depth: float = _segment_wall_depth(p, global_poly[i])
				if depth > worst:
					worst = depth
					worst_at = global_poly[i]
			# Lattice points inside the polygon must not be in a wall.
			var bounds := Rect2(global_poly[0], Vector2.ZERO)
			for v: Vector2 in global_poly:
				bounds = bounds.expand(v)
			var inside_wall: float = 0.0
			var y: float = bounds.position.y
			while y <= bounds.end.y:
				var x: float = bounds.position.x
				while x <= bounds.end.x:
					var q := Vector2(x, y)
					if _is_wall_at(q) and Geometry2D.is_point_in_polygon(q, global_poly):
						var c: Rect2 = _cell_rect(_cell_of(q))
						var inside: float = minf(minf(q.x - c.position.x, c.end.x - q.x), minf(q.y - c.position.y, c.end.y - q.y))
						inside_wall = maxf(inside_wall, inside)
					x += 8.0
				y += 8.0
			if worst > 18.0 or inside_wall > 6.0:
				bad += 1
				_check(false, "paint at feet %s facing %s: ray %.0f px into a wall (at %s), polygon covers wall %.0f px deep" % [p, dir, worst, worst_at, inside_wall])
	info.append("spill %d tri, bad %d" % [total, bad])


# ----- 1 -----

func _test_door(panther: Character, clouseau: Character, info: Array[String]) -> void:
	var ability := panther.get_abilities().get_ability(DOOR_SLOT) as PaintedDoorAbility
	_check(ability != null, "slot 3 is not Painted Door")
	if ability == null:
		return
	var diamond_pos: Vector2 = _map.get_diamond().global_position
	panther.global_position = _snap_feet(_map.get_spawn_position(Roles.PANTHER))
	clouseau.global_position = _snap_feet(_map.get_spawn_position(Roles.CLOUSEAU))
	await _frames(2)
	ability._build_spots()
	var spots: Array[Vector2] = ability._exit_spots
	var wall_cells: Array[Vector2i] = ability._exit_walls
	var reach: Dictionary = _flood(_snap_feet(_map.get_spawn_position(Roles.PANTHER)), Vector2.ZERO, 0.0)
	var ring_r: float = TILE * DiamondGuard.RADIUS_TILES
	var in_ring: int = 0
	for i in spots.size():
		var s: Vector2 = spots[i]
		var cell: Vector2i = _cell_of(s)
		_check(_walls.is_floor(cell) and not _walls.is_wall(cell), "door spot %s is not floor" % s)
		_check(_walls.is_wall(cell + Vector2i.UP), "door spot %s is not under a wall" % s)
		_check(wall_cells[i] == cell + Vector2i.UP, "door spot %s wall cell mismatch" % s)
		_check(_circle_depth(s + Vector2(0, -BODY_LIFT), 18.0) <= 0.5, "door spot %s: body overlaps a wall" % s)
		for door: Door in _map.get_doors():
			var r: Rect2 = door.get_rect()
			var dr := Rect2(door.to_global(r.position), r.size)
			_check(not dr.has_point(s), "door spot %s is on a door" % s)
		for exit: ExitZone in _map.get_exits():
			var r: Rect2 = exit.get_rect()
			var hr := Rect2(exit.to_global(r.position), r.size)
			_check(not hr.has_point(s), "door spot %s is on exit hatch %d" % [s, exit.exit_id])
		if not _reaches(reach, s, 24.0):
			_check(false, "door spot %s is not reachable from the Panther spawn" % s)
		if s.distance_to(diamond_pos) < ring_r + 16.0:
			in_ring += 1
	# Candidate rules for many Clouseau positions, before and after the theft.
	var c_points: Array[Vector2] = _random_floor_points(80 if _quick else 300)
	var empty_counts: Array[int] = [0, 0]
	for phase in 2:
		if phase == 1:
			MatchState.report_diamond_touched(Roles.PANTHER)
			await _frames(2)
			_check(MatchState.diamond_holder == Roles.PANTHER, "could not take the diamond for the test")
		var goal: Vector2 = ability.get_goal_position()
		for cp: Vector2 in c_points:
			clouseau.global_position = cp
			var cands: Array[int] = ability.get_exit_candidates()
			if cands.is_empty():
				empty_counts[phase] += 1
			for idx: int in cands:
				var s: Vector2 = spots[idx]
				_check(s.distance_to(goal) >= cp.distance_to(goal) + ability.behind_margin_tiles * TILE - 1.0,
						"candidate %s not behind Clouseau at %s (goal %s)" % [s, cp, goal])
				_check(s.distance_to(cp) >= ability.min_clouseau_distance_tiles * TILE - 1.0,
						"candidate %s too near Clouseau at %s" % [s, cp])
	# Wall search from many places next to walls (the real _find_wall with physics rays).
	var near_wall: Array[Vector2] = []
	var tries: int = 0
	var want: int = 25 if _quick else 80
	var sample_cells: Array[Vector2i] = []
	for cell: Vector2i in _walls.get_used_cells():
		if _walls.is_floor(cell + Vector2i.DOWN) and not _walls.is_wall(cell + Vector2i.DOWN):
			sample_cells.append(cell)
	while near_wall.size() < want and tries < want * 20 and not sample_cells.is_empty():
		tries += 1
		var wc: Vector2i = sample_cells[_rng.randi() % sample_cells.size()]
		var feet: Vector2 = _cell_rect(wc + Vector2i.DOWN).position + Vector2(_rng.randf_range(0.3, 0.7) * TILE, _rng.randf_range(0.45, 0.8) * TILE)
		if _feet_ok(feet):
			near_wall.append(feet)
	var found: int = 0
	for feet: Vector2 in near_wall:
		panther.global_position = feet
		panther.velocity = Vector2.ZERO
		panther.facing = Vector2.UP
		await _frames(1)
		var w: Dictionary = ability._find_wall()
		if w.is_empty():
			continue
		found += 1
		var cell: Vector2i = w["cell"]
		var normal: Vector2 = w["normal"]
		_check(_walls.is_wall(cell), "found wall cell %s at feet %s is not a wall" % [cell, feet])
		_check(_is_floor_at(_cell_rect(cell).get_center() + normal * TILE), "wall %s at feet %s: its open side %s is not floor" % [cell, feet, normal])
	# Full uses: really paint, jump, and check where he lands (a fresh, not yet stolen state).
	MatchState.reset()
	MatchState.start_countdown()
	await _frames(5)
	var landed: int = 0
	var uses: int = 0
	var use_points: Array[Vector2] = near_wall.slice(0, 10 if _quick else 24)
	for feet: Vector2 in use_points:
		if MatchState.phase != MatchTypes.Phase.PLAYING:
			break
		ability._cooldown_left = 0.0
		clouseau.global_position = _snap_feet(diamond_pos + Vector2(-TILE * 3.0, 0.0))
		panther.global_position = feet
		panther.velocity = Vector2.ZERO
		panther.facing = Vector2.UP
		await _frames(2)
		if not panther.request_ability(DOOR_SLOT):
			continue
		uses += 1
		await _frames(50)
		var pos: Vector2 = panther.global_position
		_check(_circle_depth(pos + Vector2(0, -BODY_LIFT), 14.0) <= 1.0, "after the door jump (from feet %s) he stands in a wall at %s" % [feet, pos])
		_check(_is_floor_at(pos), "after the door jump (from %s) his feet are not on floor: %s" % [feet, pos])
		_check(_reaches(reach, pos, 40.0), "after the door jump (from %s) he is cut off at %s" % [feet, pos])
		landed += 1
		await _frames(30)
	var pct_b: float = 100.0 * float(empty_counts[0]) / float(maxi(1, c_points.size()))
	var pct_a: float = 100.0 * float(empty_counts[1]) / float(maxi(1, c_points.size()))
	info.append("door spots %d (near diamond %d), no-spot %.0f%% before / %.0f%% carrying, wall found %d/%d, jumps %d/%d" % [
			spots.size(), in_ring, pct_b, pct_a, found, near_wall.size(), landed, uses])
	_check(spots.size() > 0, "no Painted Door exit spots at all")
	if pct_b > 70.0 or pct_a > 70.0:
		print("  WARNING: [%s] Painted Door has no valid spot for %.0f%% / %.0f%% of Clouseau positions" % [_tag, pct_b, pct_a])


# ----- 3 -----

func _test_lasso(panther: Character, clouseau: Character, info: Array[String]) -> void:
	var ability := clouseau.get_abilities().get_ability(LASSO_SLOT) as LassoAbility
	_check(ability != null, "slot 2 of Clouseau is not Lasso")
	if ability == null:
		return
	MatchState.reset()
	MatchState.start_countdown()
	await _frames(5)
	var dirs: Array[Vector2] = [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN,
			Vector2(1, 1).normalized(), Vector2(-1, 1).normalized(), Vector2(1, -1).normalized(), Vector2(-1, -1).normalized()]
	var wanted: int = 8 if _quick else 24
	var hits: int = 0
	var throws: int = 0
	var worst_step: float = 0.0
	var min_gap_all: float = INF
	var max_pull: float = 0.0
	var spots: Array[Vector2] = _random_floor_points(wanted * 8)
	for c_pos: Vector2 in spots:
		if throws >= wanted:
			break
		var dir: Vector2 = dirs[_rng.randi() % dirs.size()]
		var dist: float = _rng.randf_range(2.0, 7.0) * TILE
		var p_pos: Vector2 = c_pos + dir * dist
		if not _feet_ok(p_pos) or _segment_wall_depth(c_pos, p_pos) > 0.0:
			continue
		if MatchState.phase != MatchTypes.Phase.PLAYING:
			MatchState.reset()
			MatchState.start_countdown()
			await _frames(5)
		throws += 1
		ability._cooldown_left = 0.0
		clouseau.global_position = c_pos
		clouseau.velocity = Vector2.ZERO
		clouseau.facing = dir
		panther.global_position = p_pos
		panther.velocity = Vector2.ZERO
		await _frames(2)
		var start_gap: float = panther.global_position.distance_to(clouseau.global_position)
		_check(clouseau.request_ability(LASSO_SLOT), "lasso could not be thrown at %s" % c_pos)
		var landed: bool = false
		var prev: Vector2 = panther.global_position
		var min_gap: float = INF
		var frames: int = 0
		while frames < 200:
			await _frames(1)
			frames += 1
			if MatchState.has_effect(Roles.PANTHER, &"lasso"):
				landed = true
			var now: Vector2 = panther.global_position
			var step: float = now.distance_to(prev)
			prev = now
			if landed:
				worst_step = maxf(worst_step, step)
				_check(step < 14.0, "lasso pull: Panther jumped %.0f px in one frame (clouseau %s, panther start %s)" % [step, c_pos, p_pos])
				_check(_circle_depth(now + Vector2(0, -BODY_LIFT), 14.0) <= 1.0, "lasso pull: Panther inside a wall at %s (clouseau %s, start %s)" % [now, c_pos, p_pos])
				min_gap = minf(min_gap, now.distance_to(clouseau.global_position))
			if landed and not MatchState.has_effect(Roles.PANTHER, &"lasso") and frames > 20:
				break
		if landed:
			hits += 1
			var end_gap: float = panther.global_position.distance_to(clouseau.global_position)
			var pulled: float = start_gap - end_gap
			max_pull = maxf(max_pull, pulled)
			min_gap_all = minf(min_gap_all, min_gap)
			var stop: float = ability.stop_tiles * TILE
			if start_gap > stop + 8.0:
				_check(min_gap >= stop - 10.0, "lasso pull went to %.0f px from Clouseau (stop %.0f), clouseau %s panther start %s" % [min_gap, stop, c_pos, p_pos])
			_check(pulled < 4.8 * TILE, "lasso pulled %.0f px closer (limit about 3.5 tiles)" % pulled)
		await _frames(100)
	info.append("lasso throws %d hits %d, max pull %.1f t, min gap %.1f t, max step %.1f px" % [
			throws, hits, max_pull / TILE, min_gap_all / TILE if min_gap_all < INF else -1.0, worst_step])
	_check(hits > 0 or throws == 0, "no lasso throw hit the Panther on this map (%d throws)" % throws)
