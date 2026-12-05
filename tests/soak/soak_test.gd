extends Node
## Bot-vs-bot soak test: many full matches on every map with two scripted bots, looking for crashes, stuck
## states and rule bugs. Every physics frame it checks invariants (position finite and inside the map, not inside
## a wall, Clouseau outside the diamond's keep-out ring, phase not stuck, no stuck "rooted", nothing left over
## from the previous round) and prints every violation with the map, the seed and the match time.
## Run: godot --headless --fixed-fps 60 res://tests/soak/soak_test.tscn -- seeds=2
## Arguments after "--" (all optional): seeds=N (matches per map, default 2), seed0=N (first seed, default 1),
## maps=a,b (map ids, default all), duration=S (match length in seconds, default 90), verbose (end positions),
## trace (position jumps and a line per second: for reproducing one match).
## Reproduce one match: maps=museum seeds=1 seed0=17. Also grep the log for ERROR: tests/soak/run_soak.sh does it.
## Ends with "SOAK TEST: PASS" or "SOAK TEST: FAIL (n)".

const TILE: float = 64.0
const MATCH_SCENE: String = "res://scenes/match/match.tscn"
## Clouseau's feet must stay this far (tiles) from the diamond while the keep-out ring is up (it is 2.0).
const GUARD_MIN_TILES: float = 1.8
## A character rooted for longer than this (s) is a stuck effect (the longest real one is the 1.5 s paint slip).
const MAX_ROOTED: float = 4.0
const GUARD_LINGER: float = 5.0
const _DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

var seeds: int = 2
var seed0: int = 1
var map_ids: Array[String] = []
var duration: float = 90.0
var verbose: bool = false
var trace: bool = false

var violations: Array[String] = []
var warnings: Array[String] = []
var results: Array[String] = []
var _counts: Dictionary = {}  # "kind|map|seed" -> how many times

# State of the current match.
var _map_id: String = ""
var _seed: int = 0
var _match: Match
var _rng := RandomNumberGenerator.new()
var _grid_rect: Rect2i
var _passable: Dictionary = {}  # Vector2i -> true
var _bots: Dictionary = {}  # role -> Dictionary of bot state
var _rooted_for: Dictionary = {}
var _taken_at: float = -1.0
var _frame: int = 0
var _clouseau_mode: int = 0
var _wander_target: Vector2 = Vector2.ZERO
var _wander_left: float = 0.0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	PlayerProfile.persist = false
	PaymentStore.persist = false
	PaymentStore.reset_memory()
	_parse_args()
	var started: int = Time.get_ticks_msec()
	var total: int = 0
	for id: String in map_ids:
		for i in seeds:
			await _run_match(id, seed0 + i)
			total += 1
	MapCatalog.selected_id = MapCatalog.DEFAULT_ID
	MatchState.reset()
	print("---- SOAK SUMMARY: %d matches in %.1f s" % [total, (Time.get_ticks_msec() - started) / 1000.0])
	for line: String in results:
		print("  ", line)
	for line: String in warnings:
		print("  WARN: ", line)
	if violations.is_empty():
		print("SOAK TEST: PASS")
		get_tree().quit(0)
	else:
		for line: String in violations:
			print("  VIOLATION: ", line)
		print("SOAK TEST: FAIL (%d)" % violations.size())
		get_tree().quit(1)


func _parse_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "verbose":
			verbose = true
		elif arg == "trace":
			trace = true
			verbose = true
		elif arg.begins_with("seeds="):
			seeds = maxi(arg.get_slice("=", 1).to_int(), 1)
		elif arg.begins_with("seed0="):
			seed0 = arg.get_slice("=", 1).to_int()
		elif arg.begins_with("duration="):
			duration = maxf(arg.get_slice("=", 1).to_float(), 10.0)
		elif arg.begins_with("maps="):
			for id: String in arg.get_slice("=", 1).split(",", false):
				map_ids.append(id)
	if map_ids.is_empty():
		for entry: Dictionary in MapCatalog.list_maps():
			map_ids.append(String(entry["id"]))


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


## Record a violation (the first 3 per kind and match are printed in full, the rest only counted).
func _violate(kind: String, detail: String, soft: bool = false) -> void:
	var key: String = "%s|%s|%d" % [kind, _map_id, _seed]
	var n: int = int(_counts.get(key, 0)) + 1
	_counts[key] = n
	if n > 3:
		return
	var line: String = "[%s seed=%d t=%.1f] %s: %s" % [_map_id, _seed, MatchState.match_time, kind, detail]
	if soft:
		warnings.append(line)
	else:
		violations.append(line)
	print(("WARN " if soft else "VIOLATION ") + line)


# ---------------------------------------------------------------------------------------------------------------
# One match

func _run_match(map_id: String, rng_seed: int) -> void:
	_map_id = map_id
	_seed = rng_seed
	_rng.seed = hash("%s:%d" % [map_id, rng_seed])
	_rooted_for = {Roles.PANTHER: 0.0, Roles.CLOUSEAU: 0.0}
	_taken_at = -1.0
	_frame = 0
	_clouseau_mode = rng_seed % 5
	_wander_target = Vector2.ZERO
	_wander_left = 0.0
	MapCatalog.selected_id = map_id
	var leftover_effects: Dictionary = MatchState.effects.duplicate(true)
	_match = (load(MATCH_SCENE) as PackedScene).instantiate() as Match
	_match.countdown_time = 1.0
	_match.match_duration = duration
	_match.rng_seed = rng_seed
	add_child(_match)
	await _frames(3)
	var panther: Character = _match.get_character(Roles.PANTHER)
	var clouseau: Character = _match.get_character(Roles.CLOUSEAU)
	if panther == null or clouseau == null:
		_violate("spawn", "a character did not spawn")
		await _end_match()
		return
	# Nothing may be left from the previous round (MatchState effects, or state on the fresh characters).
	if not MatchState.effects.is_empty():
		_violate("leftover", "effects after the new match started: %s (before: %s)" % [MatchState.effects.keys(), leftover_effects.keys()])
	for character: Character in [panther, clouseau]:
		if character.is_move_overridden() or character.is_forced_moving() or not character._speed_modifiers.is_empty():
			_violate("leftover", "%s starts with a move override / forced move / speed modifier" % character.role)
	var pin := ScriptedInput.new()
	var cin := ScriptedInput.new()
	panther.set_input(pin)
	clouseau.set_input(cin)
	_build_grid()
	_bots = {
		Roles.PANTHER: _new_bot(panther, pin),
		Roles.CLOUSEAU: _new_bot(clouseau, cin),
	}
	var limit: int = int((duration + _match.countdown_time + 20.0) * 60.0)
	var countdown_frames: int = 0
	var ended_frames: int = 0
	while _frame < limit:
		await get_tree().physics_frame
		_frame += 1
		if not is_instance_valid(panther) or not is_instance_valid(clouseau):
			_violate("freed", "a character was freed during the match")
			break
		var phase: int = MatchState.phase
		if phase == MatchTypes.Phase.COUNTDOWN:
			countdown_frames += 1
			if countdown_frames > int((_match.countdown_time + 2.0) * 60.0):
				_violate("phase_stuck", "COUNTDOWN did not end")
				break
		elif phase == MatchTypes.Phase.PLAYING:
			_think(panther, pin)
			_think(clouseau, cin)
			_check_playing(panther, clouseau)
		elif phase == MatchTypes.Phase.ENDED:
			ended_frames += 1
			if ended_frames == 1:
				_check_end(panther, clouseau)
			# Let the end animation play out (3.2 s); the characters must stay sane meanwhile.
			_check_character(panther)
			_check_character(clouseau)
			if ended_frames > 300:
				break
		else:
			_violate("phase_stuck", "phase went back to IDLE during the match")
			break
	if MatchState.phase == MatchTypes.Phase.PLAYING:
		_violate("phase_stuck", "still PLAYING after %.0f s (the timer is %.0f s, time_left %.2f)" % [_frame / 60.0, duration, MatchState.time_left])
	var line: String = "%-17s seed %-3d mode %d %-9s winner %-8s at %.1f s%s" % [map_id, rng_seed, _clouseau_mode, str(MatchState.end_reason), str(MatchState.winner), MatchState.match_time,
			"  (diamond taken at %.1f)" % _taken_at if _taken_at >= 0.0 else ""]
	results.append(line)
	if verbose:
		print(line)
		print("    end positions: panther %s clouseau %s (tiles)" % [(panther.global_position / TILE).snappedf(0.1), (clouseau.global_position / TILE).snappedf(0.1)])
	await _end_match()


func _end_match() -> void:
	for role: StringName in _bots:
		(_bots[role]["input"] as ScriptedInput).move = Vector2.ZERO
	_bots.clear()
	if is_instance_valid(_match):
		_match.queue_free()
	await _frames(3)
	_match = null
	# Deliberately NOT MatchState.reset(): the next match must start clean by itself.


# ---------------------------------------------------------------------------------------------------------------
# Invariants

func _check_playing(panther: Character, clouseau: Character) -> void:
	_check_character(panther)
	_check_character(clouseau)
	if MatchState.diamond_holder != &"" and _taken_at < 0.0:
		_taken_at = MatchState.match_time
	# Clouseau outside the keep-out ring while it is up.
	var diamond: Diamond = _match.get_map().get_diamond()
	if diamond != null and is_instance_valid(diamond):
		var ring_up: bool = _taken_at < 0.0 or MatchState.match_time < _taken_at + GUARD_LINGER - 0.3
		var dist: float = clouseau.global_position.distance_to(diamond.global_position) / TILE
		if ring_up and dist < GUARD_MIN_TILES:
			_violate("guard", "Clouseau %.2f tiles from the diamond while the ring is up" % dist)
	# Rooted for ever.
	for character: Character in [panther, clouseau]:
		if MatchState.get_effect_flag(character.role, MatchTypes.PARAM_ROOTED):
			_rooted_for[character.role] += 1.0 / 60.0
			if _rooted_for[character.role] > MAX_ROOTED:
				_violate("rooted", "%s rooted for %.1f s: %s" % [character.role, _rooted_for[character.role], MatchState.get_effects(character.role).keys()])
				_rooted_for[character.role] = -1000.0  # report once
		else:
			_rooted_for[character.role] = 0.0
		if character._move_override_left > 5.0:
			_violate("override", "%s move override has %.1f s left" % [character.role, character._move_override_left])
	# Effects whose time ran out must be gone.
	for role: StringName in MatchState.effects:
		for id: StringName in MatchState.get_effects(role):
			if MatchState.get_effect_time_left(role, id) < -1.0:
				_violate("effect_stuck", "%s/%s overdue by %.1f s" % [role, id, -MatchState.get_effect_time_left(role, id)])


func _check_character(character: Character) -> void:
	var p: Vector2 = character.global_position
	if trace and character.has_meta("soak_last"):
		var jump: float = p.distance_to(character.get_meta("soak_last"))
		if jump > 40.0 and not character.is_forced_moving():
			print("    jump t=%.2f %s %.1f tiles to %s (clouseau at %s)" % [MatchState.match_time, character.role, jump / TILE,
					(p / TILE).snappedf(0.1), (_match.get_character(Roles.CLOUSEAU).global_position / TILE).snappedf(0.1)])
	character.set_meta("soak_last", p)
	if trace and _frame % 30 == 0 and MatchState.phase == MatchTypes.Phase.PLAYING:
		print("    t=%.1f %s %s effects %s" % [MatchState.match_time, character.role, (p / TILE).snappedf(0.1), MatchState.get_effects(character.role).keys()])
	if not (is_finite(p.x) and is_finite(p.y)) or not (is_finite(character.velocity.x) and is_finite(character.velocity.y)):
		_violate("not_finite", "%s position %s velocity %s" % [character.role, p, character.velocity])
		return
	var rect := Rect2(Vector2(_grid_rect.position) * TILE, Vector2(_grid_rect.size) * TILE)
	if not rect.has_point(p):
		_violate("out_of_bounds", "%s at %s (map %s)" % [character.role, p, rect])
		return
	var cell := Vector2i((p / TILE).floor())
	var walls: WallsLayer = _match.get_map().get_walls()
	if walls.is_wall(cell):
		_violate("in_wall", "%s feet at %s (cell %s) are inside a wall tile" % [character.role, p, cell])


func _check_end(panther: Character, clouseau: Character) -> void:
	var reason: StringName = MatchState.end_reason
	var gap: float = panther.global_position.distance_to(clouseau.global_position)
	if reason == MatchTypes.REASON_CAUGHT and gap > 90.0:
		_violate("catch", "caught with the characters %.0f px apart" % gap)
	if reason == MatchTypes.REASON_CAUGHT and MatchState.winner != Roles.CLOUSEAU:
		_violate("catch", "caught but the winner is %s" % MatchState.winner)
	if reason == MatchTypes.REASON_ESCAPED:
		if MatchState.winner != Roles.PANTHER or MatchState.diamond_holder != Roles.PANTHER:
			_violate("escape", "escaped without the diamond / winner %s" % MatchState.winner)
	if reason == MatchTypes.REASON_TIME_UP and absf(MatchState.match_time - duration) > 1.0:
		_violate("time_up", "time up at match time %.2f, expected %.0f" % [MatchState.match_time, duration])
	if reason == &"" or MatchState.winner == &"":
		_violate("end", "match ended without a winner / reason")


# ---------------------------------------------------------------------------------------------------------------
# Bots

func _new_bot(character: Character, input: ScriptedInput) -> Dictionary:
	return {"character": character, "input": input, "field": {}, "field_target": Vector2i(-9999, -9999),
			"field_age": 99.0, "last_pos": character.global_position, "still": 0.0, "jitter_left": 0.0,
			"jitter": Vector2.ZERO, "stuck_count": 0}


func _build_grid() -> void:
	var walls: WallsLayer = _match.get_map().get_walls()
	_grid_rect = walls.get_used_rect()
	_passable.clear()
	for y in range(_grid_rect.position.y, _grid_rect.end.y):
		for x in range(_grid_rect.position.x, _grid_rect.end.x):
			var cell := Vector2i(x, y)
			if not walls.is_wall(cell):
				_passable[cell] = true


func _diagonal_ok(cell: Vector2i, dir: Vector2i) -> bool:
	return dir.x == 0 or dir.y == 0 or (_passable.has(cell + Vector2i(dir.x, 0)) and _passable.has(cell + Vector2i(0, dir.y)))


## BFS distance field over passable cells from a target cell (8 neighbors, no corner cutting).
func _distance_field(target: Vector2i) -> Dictionary:
	var dist: Dictionary = {target: 0}
	var queue: Array[Vector2i] = [target]
	var head: int = 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		var d: int = int(dist[cell])
		for dir: Vector2i in _DIRS:
			var next: Vector2i = cell + dir
			if dist.has(next) or not _passable.has(next) or not _diagonal_ok(cell, dir):
				continue
			dist[next] = d + 1
			queue.append(next)
	return dist


func _target_position(role: StringName) -> Vector2:
	if role == Roles.CLOUSEAU:
		var chase: Vector2 = _match.get_character(Roles.PANTHER).global_position
		# Mode 0: chase the Panther. 1: wander. 2: stand at the diamond until it is taken. 3: stand still at his
		# spawn (the Panther escapes). 4: both stand still (the timer ends the match).
		if _clouseau_mode == 1:
			if _wander_left <= 0.0 or _wander_target == Vector2.ZERO:
				var cells: Array = _passable.keys()
				_wander_target = (Vector2(cells[_rng.randi() % cells.size()]) + Vector2(0.5, 0.5)) * TILE
				_wander_left = 8.0
			_wander_left -= 1.0 / 60.0
			return _wander_target
		if _clouseau_mode >= 3:
			return _match.get_map().get_spawn_position(Roles.CLOUSEAU)
		if _clouseau_mode == 2 and MatchState.diamond_holder == &"":
			return _match.get_map().get_diamond().global_position
		return chase
	if MatchState.diamond_holder == Roles.PANTHER:
		var exit: ExitZone = _match.get_map().get_exit(MatchState.get_active_exit_for(Roles.PANTHER))
		if exit != null:
			return exit.global_position
	return _match.get_map().get_diamond().global_position


func _think(character: Character, input: ScriptedInput) -> void:
	var bot: Dictionary = _bots[character.role]
	var delta: float = 1.0 / 60.0
	bot["field_age"] = float(bot["field_age"]) + delta
	var pos: Vector2 = character.global_position
	var target: Vector2 = _target_position(character.role)
	var target_cell := Vector2i((target / TILE).floor())
	# Refresh the field when the target moved to another cell (at most 4 times a second).
	if target_cell != bot["field_target"] and float(bot["field_age"]) > 0.25:
		bot["field"] = _distance_field(target_cell)
		bot["field_target"] = target_cell
		bot["field_age"] = 0.0
	var move: Vector2 = Vector2.ZERO
	if _clouseau_mode == 4 or (_clouseau_mode == 3 and character.role == Roles.CLOUSEAU):
		input.move = Vector2.ZERO
		_random_actions(input)
		return
	var cell := Vector2i((pos / TILE).floor())
	var field: Dictionary = bot["field"]
	if cell == bot["field_target"] or not field.has(cell):
		move = (target - pos).normalized()
	else:
		var best: Vector2i = cell
		var best_d: int = int(field[cell])
		for dir: Vector2i in _DIRS:
			var next: Vector2i = cell + dir
			if field.has(next) and int(field[next]) < best_d and _diagonal_ok(cell, dir):
				best_d = int(field[next])
				best = next
		move = ((Vector2(best) + Vector2(0.5, 0.5)) * TILE - pos).normalized()
	# Stuck? Walk a random direction for a moment.
	var free: bool = MatchState.can_move(character.role) and not character.is_move_overridden() and not character.is_forced_moving()
	if free and pos.distance_to(bot["last_pos"]) < 8.0:
		bot["still"] = float(bot["still"]) + delta
	else:
		bot["still"] = 0.0
		bot["last_pos"] = pos
	if float(bot["still"]) > 1.0 and float(bot["jitter_left"]) <= 0.0:
		bot["jitter"] = Vector2.from_angle(_rng.randf() * TAU)
		bot["jitter_left"] = 0.6
		bot["still"] = 0.0
		bot["last_pos"] = pos
		bot["stuck_count"] = int(bot["stuck_count"]) + 1
		if int(bot["stuck_count"]) == 12:
			_violate("bot_stuck", "%s was stuck 12 times (nav or collision problem near %s)" % [character.role, pos], true)
	if float(bot["jitter_left"]) > 0.0:
		bot["jitter_left"] = float(bot["jitter_left"]) - delta
		move = (move * 0.3 + bot["jitter"]).normalized()
	input.move = move
	_random_actions(input)


func _random_actions(input: ScriptedInput) -> void:
	if _rng.randf() < 0.012:
		input.press_roll()
	for slot in 3:
		if _rng.randf() < 0.006:
			input.press(slot)
