extends Node
## Foundation smoke test. Run: godot --headless res://tests/smoke_test.tscn

const AUTOLOAD_NAMES: Array[String] = ["MatchState", "LocalView", "Net", "NetSync"]
const ARCHIVED_CLASSES: Array[String] = [
	"Player", "PlayerVisual", "Inspector", "PaintableWall", "HazardArea", "Key" + "Colors",
]
const INPUT_ACTIONS: Array[String] = [
	"p1_roll", "p2_roll", "p2_boost",
	"p1_move_left", "p1_move_right", "p1_move_up", "p1_move_down",
	"p1_ability_1", "p1_ability_2", "p1_ability_3",
	"p2_move_left", "p2_move_right", "p2_move_up", "p2_move_down",
	"p2_ability_1", "p2_ability_2", "p2_ability_3",
	"switch_view", "restart",
]
const OLD_ACTIONS: Array[String] = ["dodge", "paint", "throw", "interact"]

var _failures: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_boot()
	await _test_characters()
	await _test_map()
	await _test_match()
	await _test_objectives()
	await _test_abilities()
	await _test_fog()
	await _test_network_hooks()
	if _failures.is_empty():
		print("SMOKE TEST: PASS")
		get_tree().quit(0)
	else:
		for f in _failures:
			print("  FAIL: ", f)
		print("SMOKE TEST: FAIL (%d)" % _failures.size())
		get_tree().quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _test_boot() -> void:
	await _frames(1)
	for autoload_name: String in AUTOLOAD_NAMES:
		_check(get_node_or_null("/root/" + autoload_name) != null, "autoload missing: " + autoload_name)
	_check(not Net.is_networked(), "Net must be local")
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		var global_name: String = str(entry["class"])
		_check(not ARCHIVED_CLASSES.has(global_name), "archived class is loaded: " + global_name)
	for action: String in INPUT_ACTIONS:
		_check(InputMap.has_action(action), "input action missing: " + action)
	for action: String in OLD_ACTIONS:
		_check(not InputMap.has_action(action), "old input action still exists: " + action)


func _scripted(character: Character) -> ScriptedInput:
	var scripted := ScriptedInput.new()
	character.set_input(scripted)
	return scripted


func _test_characters() -> void:
	var room: Node2D = (load("res://scenes/characters/character_test.tscn") as PackedScene).instantiate()
	add_child(room)
	await _frames(2)
	var panther := room.get_node("Panther") as Character
	var clouseau := room.get_node("Clouseau") as Character
	var panther_input: ScriptedInput = _scripted(panther)
	_scripted(clouseau)
	var panther_start: Vector2 = panther.position
	var clouseau_start: Vector2 = clouseau.position
	panther_input.move = Vector2.RIGHT
	await _frames(30)
	_check(panther.position.x - panther_start.x > 120.0, "Panther did not move right")
	_check(panther.facing.x > 0.9, "Panther does not face right")
	_check(clouseau.position.distance_to(clouseau_start) < 1.0, "Clouseau moved without input")
	_check(panther.is_locally_controlled(), "Panther is not locally controlled")
	panther_input.move = Vector2.ZERO
	await _frames(10)
	panther.position = Vector2(200, 384)
	var forced_start: float = panther.position.x
	panther.start_forced_move(Vector2.RIGHT * 840.0, Vector2.RIGHT * 320.0, 0.32, &"roll")
	_check(panther.is_forced_moving(), "forced move did not start")
	await _frames(21)
	var covered: float = panther.position.x - forced_start
	_check(not panther.is_forced_moving(), "forced move did not end")
	_check(covered > 150.0 and covered < 260.0, "forced move covered %.0f px" % covered)
	_check(Character.find(get_tree(), Roles.CLOUSEAU) == clouseau, "Character.find(clouseau) failed")
	panther.position = Vector2(1100, 200)
	panther_input.move = Vector2.RIGHT
	await _frames(60)
	_check(panther.position.x < 1280.0 and panther.position.x > 1200.0, "wall did not stop the Panther: x=%.0f" % panther.position.x)
	room.queue_free()
	await _frames(2)


## The world position of the center of a map cell.
func _cell_center(x: int, y: int) -> Vector2:
	return (Vector2(x, y) + Vector2(0.5, 0.5)) * Map.TILE


func _test_map() -> void:
	var map := (load("res://scenes/world/map.tscn") as PackedScene).instantiate() as Map
	add_child(map)
	await _frames(2)
	_check(map.get_exit_ids() == [0, 1, 2, 3], "exit ids: %s" % str(map.get_exit_ids()))
	_check(map.get_doors().size() == 23, "expected 23 doors, got %d" % map.get_doors().size())
	var panther_spawn: Vector2 = map.get_spawn_position(Roles.PANTHER)
	var clouseau_spawn: Vector2 = map.get_spawn_position(Roles.CLOUSEAU)
	_check(panther_spawn.y < 10.0 * Map.TILE, "Panther spawn is not in the top rooms")
	_check(clouseau_spawn.y > 17.0 * Map.TILE, "Clouseau spawn is not in the bottom rooms")
	_check(absf(panther_spawn.x - clouseau_spawn.x) < Map.TILE, "the spawns are not opposite each other")
	_check(map.get_diamond().global_position.x > 101.0 * Map.TILE, "the diamond is not in the vault")
	_check(map.get_walls().get_cell_source_id(Vector2i(0, 0)) != -1, "no wall at (0, 0)")
	var door: Door = null
	for candidate: Door in map.get_doors():
		if candidate.global_position == Vector2(7, 12) * Map.TILE:
			door = candidate
	_check(door != null, "no door at cells x 7-8, y 10-11")
	if door != null:
		await _walk_through_door(map, door)
	map.queue_free()
	await _frames(2)


func _walk_through_door(map: Map, door: Door) -> void:
	var panther := (load("res://scenes/characters/panther.tscn") as PackedScene).instantiate() as Panther
	panther.position = _cell_center(8, 7)
	map.get_characters_root().add_child(panther)
	var input: ScriptedInput = _scripted(panther)
	await _frames(2)
	_check(not door.is_open, "the door is open with nobody near")
	input.move = Vector2.DOWN
	await _frames(40)
	_check(door.is_open, "the door did not open")
	_check(panther.position.y > 10.0 * Map.TILE, "the Panther did not enter the door: y=%.0f" % panther.position.y)
	await _frames(60)
	input.move = Vector2.ZERO
	await _frames(ceili(door.close_delay * Engine.physics_ticks_per_second) + 20)
	_check(not door.is_open, "the door did not close")
	panther.queue_free()


## A fresh match, added to the tree. `rules` overrides Match exports before _ready.
func _start_match(rules: Dictionary = {}) -> Match:
	var match_node := (load("res://scenes/match/match.tscn") as PackedScene).instantiate() as Match
	match_node.countdown_time = 0.0
	for property: String in rules:
		match_node.set(property, rules[property])
	add_child(match_node)
	await _frames(3)
	return match_node


func _end_match(match_node: Match) -> void:
	match_node.queue_free()
	await _frames(2)
	MatchState.reset()
	LocalView.set_view_role(Roles.PANTHER)


func _test_match() -> void:
	var match_node: Match = await _start_match()
	await _frames(2)
	var panther: Character = match_node.get_character(Roles.PANTHER)
	var clouseau: Character = match_node.get_character(Roles.CLOUSEAU)
	_check(panther != null and clouseau != null, "characters were not spawned")
	if panther == null or clouseau == null:
		await _end_match(match_node)
		return
	var root: Node = match_node.get_map().get_characters_root()
	_check(panther.get_parent() == root and clouseau.get_parent() == root, "characters are not under Characters")
	_check(panther.global_position.distance_to(match_node.get_map().get_spawn_position(Roles.PANTHER)) < 2.0, "Panther is not at its spawn")
	_check(MatchState.phase == MatchTypes.Phase.PLAYING, "the match is not playing")
	_check(LocalView.view_role == Roles.PANTHER, "the view is not the Panther")
	var camera := match_node.get_node("ViewCamera") as GameCamera
	_check(camera.target == panther, "the camera does not follow the Panther")
	LocalView.toggle_view()
	await _frames(2)
	_check(camera.target == clouseau, "the camera did not switch to Clouseau")
	_check(panther.is_locally_controlled() and clouseau.is_locally_controlled(), "characters are not locally controlled")
	var before: float = MatchState.time_left
	await _frames(30)
	_check(MatchState.time_left < before, "the timer does not run")
	await _end_match(match_node)


## Put a character in the middle of an exit mat and let the physics see it.
func _stand_on_exit(character: Character, match_node: Match, exit_id: int) -> void:
	var exit: ExitZone = match_node.get_map().get_exit(exit_id)
	character.global_position = exit.global_position + exit.get_rect().get_center()
	await _frames(3)


func _take_diamond(match_node: Match) -> void:
	var panther: Character = match_node.get_character(Roles.PANTHER)
	panther.global_position = match_node.get_map().get_diamond().global_position
	await _frames(3)


func _test_objectives() -> void:
	await _test_fixed_exit()
	await _test_random_exit()
	await _test_catch()
	await _test_time_up()


func _test_fixed_exit() -> void:
	var match_node: Match = await _start_match({"exit_mode": MatchTypes.ExitMode.FIXED})
	var panther: Character = match_node.get_character(Roles.PANTHER)
	await _take_diamond(match_node)
	_check(MatchState.diamond_holder == Roles.PANTHER, "the Panther did not take the diamond")
	_check(MatchState.active_exit_id == 0, "fixed mode: active exit is %d" % MatchState.active_exit_id)
	_check(is_equal_approx(MatchState.get_speed_multiplier(Roles.PANTHER), 0.85), "no carry penalty")
	await _stand_on_exit(panther, match_node, 1)
	_check(MatchState.is_playing(), "a wrong exit ended the match")
	await _stand_on_exit(panther, match_node, 0)
	_check(MatchState.phase == MatchTypes.Phase.ENDED, "the exit did not end the match")
	_check(MatchState.winner == Roles.PANTHER and MatchState.end_reason == MatchTypes.REASON_ESCAPED, "wrong escape result")
	await _end_match(match_node)


func _test_random_exit() -> void:
	var match_node: Match = await _start_match({"exit_mode": MatchTypes.ExitMode.RANDOM, "rng_seed": 7})
	await _take_diamond(match_node)
	var active: int = MatchState.active_exit_id
	_check([0, 1, 2, 3].has(active), "random mode: active exit is %d" % active)
	_check(MatchState.get_active_exit_for(Roles.CLOUSEAU) == -1, "Clouseau knows the exit")
	_check(MatchState.get_active_exit_for(Roles.PANTHER) == active, "the Panther does not know the exit")
	await _stand_on_exit(match_node.get_character(Roles.PANTHER), match_node, active)
	_check(MatchState.winner == Roles.PANTHER, "random mode: escape failed")
	await _end_match(match_node)


func _test_catch() -> void:
	var match_node: Match = await _start_match()
	var panther: Character = match_node.get_character(Roles.PANTHER)
	var clouseau: Character = match_node.get_character(Roles.CLOUSEAU)
	clouseau.global_position = panther.global_position
	await _frames(3)
	_check(MatchState.winner == Roles.CLOUSEAU and MatchState.end_reason == MatchTypes.REASON_CAUGHT, "no catch")
	var input: ScriptedInput = _scripted(panther)
	var before: Vector2 = panther.position
	input.move = Vector2.RIGHT
	await _frames(10)
	_check(panther.position.distance_to(before) < 1.0, "the Panther moves after the end")
	await _end_match(match_node)


func _test_time_up() -> void:
	var match_node: Match = await _start_match({"match_duration": 0.5})
	await _frames(50)
	_check(MatchState.winner == Roles.CLOUSEAU and MatchState.end_reason == MatchTypes.REASON_TIME_UP, "no time up")
	await _end_match(match_node)


func _test_abilities() -> void:
	await _test_roll()
	await _test_footprints()
	await _test_boost()
	await _test_reveal_and_effects()


func _test_roll() -> void:
	var match_node: Match = await _start_match()
	var panther: Character = match_node.get_character(Roles.PANTHER)
	var clouseau: Character = match_node.get_character(Roles.CLOUSEAU)
	# Both roll the same way (Clouseau without slides); his roll key does not start the boost.
	for setting: String in ["roll_start_speed", "roll_end_speed", "roll_duration", "roll_cooldown", "roll_recovery_multiplier", "roll_recovery_duration"]:
		_check(panther.get(setting) == clouseau.get(setting), "the two rolls differ in %s" % setting)
	await _check_roll(panther)
	await _check_roll(clouseau)
	_check(not clouseau.is_boosting(), "Clouseau's roll key started his boost")
	await _end_match(match_node)


## The Panther leaves one paw print every 2 s of walking; each print stays 10 s.
func _test_footprints() -> void:
	var match_node: Match = await _start_match()
	var panther: Character = match_node.get_character(Roles.PANTHER)
	var trail := match_node.get_map().get_node("FloorDecals/FootprintTrail") as FootprintTrail
	_check(trail != null, "the Panther has no footprint trail")
	if trail == null:
		await _end_match(match_node)
		return
	_check(is_equal_approx(trail.interval, 2.0) and is_equal_approx(trail.lifetime, 10.0), "prints are not one per 2 s for 10 s")
	var input: ScriptedInput = _scripted(panther)
	input.move = Vector2.RIGHT
	await _frames(60)
	input.move = Vector2.LEFT
	await _frames(70)
	_check(trail._prints.size() == 1, "%d prints after ~2.2 s of walking (want 1)" % trail._prints.size())
	input.move = Vector2.ZERO
	await _frames(120)
	_check(trail._prints.size() == 1, "standing still left a print")
	await _frames(300)
	_check(trail._prints.size() == 1, "a print was gone before 10 s")
	await _frames(200)
	_check(trail._prints.is_empty(), "a print stayed longer than 10 s")
	await _end_match(match_node)


func _check_roll(character: Character) -> void:
	var who: String = character.role
	var input: ScriptedInput = _scripted(character)
	input.move = Vector2.RIGHT
	await _frames(3)
	var start: Vector2 = character.position
	input.press_roll()
	input.move = Vector2.ZERO
	var anims: Array[StringName] = [&"roll"]
	if character.role == Roles.PANTHER:
		anims.append(&"slide")
	_check(anims.has(character.anim), "%s: roll animation is '%s'" % [who, character.anim])
	_check(not character.request_roll(), "%s: rolled during a roll" % who)
	await _frames(25)
	var covered: float = character.position.x - start.x
	_check(covered > 270.0 and covered < 320.0, "%s: roll covered %.0f px (want about 4.6 tiles)" % [who, covered])
	_check(not character.request_roll(), "%s: roll ignores its cooldown" % who)
	# Right after the roll he is slow for a moment.
	_check(character.is_recovering_from_roll(), "%s: no slowdown after the roll" % who)
	input.move = Vector2.RIGHT
	await _frames(5)
	_check(character.move_speed < character.max_speed * 0.98, "%s: speed %.0f right after a roll (want slowed)" % [who, character.move_speed])
	await _frames(20)
	_check(not character.is_recovering_from_roll() and character.move_speed > character.max_speed * 0.95, "%s: the slowdown after a roll did not end" % who)
	input.move = Vector2.ZERO
	await _frames(35)
	MatchState.request_effect(character.role, &"root", 0.5, {"rooted": true})
	_check(not character.request_roll(), "%s: rolled while rooted" % who)
	await _frames(40)
	MatchState.request_effect(character.role, &"mute", 0.5, {"silenced": true})
	_check(character.request_roll(), "%s: roll did not come back (silence must not block it)" % who)
	await _frames(30)


func _test_boost() -> void:
	var match_node: Match = await _start_match()
	var clouseau: Character = match_node.get_character(Roles.CLOUSEAU)
	var panther: Character = match_node.get_character(Roles.PANTHER)
	var input: ScriptedInput = _scripted(clouseau)
	_check(is_equal_approx(clouseau.boost_multiplier, 1.15) and clouseau.boost_duration == 2.0 and clouseau.boost_cooldown == 3.0, "boost is not +15%% for 2 s with a 3 s cooldown")
	_check(not panther.request_boost(), "the Panther boosted (only Clouseau has the boost)")
	input.move = Vector2.RIGHT
	await _frames(30)
	_check(absf(clouseau.move_speed - clouseau.max_speed) < 2.0, "Clouseau's normal speed is %.0f" % clouseau.move_speed)
	input.press_boost()
	_check(clouseau.is_boosting() and clouseau.get_boost_cooldown_left() > 2.9, "the boost did not start")
	await _frames(30)
	_check(absf(clouseau.move_speed - clouseau.max_speed * 1.15) < 3.0, "boosted speed is %.0f (want max_speed x 1.15)" % clouseau.move_speed)
	_check(not clouseau.request_boost(), "boosted during the boost / cooldown")
	await _frames(100)
	_check(not clouseau.is_boosting() and absf(clouseau.move_speed - clouseau.max_speed) < 2.0, "the boost did not end after 2 s (speed %.0f)" % clouseau.move_speed)
	_check(not clouseau.request_boost(), "the boost ignores its cooldown")
	# A slow from an ability multiplies with the boost.
	await _frames(200)
	MatchState.request_effect(Roles.CLOUSEAU, &"slow", 3.0, {"speed_mult": 0.5})
	_check(clouseau.request_boost(), "the boost did not come back after the cooldown")
	await _frames(30)
	_check(absf(clouseau.move_speed - clouseau.max_speed * 0.5 * 1.15) < 3.0, "slow x boost speed is %.0f (want max_speed x 0.575)" % clouseau.move_speed)
	# Rooted: no boost.
	input.move = Vector2.ZERO
	await _frames(400)
	MatchState.request_effect(Roles.CLOUSEAU, &"root", 0.5, {"rooted": true})
	_check(not clouseau.request_boost(), "boosted while rooted")
	await _end_match(match_node)


func _test_reveal_and_effects() -> void:
	var match_node: Match = await _start_match()
	var clouseau: Character = match_node.get_character(Roles.CLOUSEAU)
	var input: ScriptedInput = _scripted(clouseau)
	MatchState.request_effect(Roles.CLOUSEAU, &"mute", 0.5, {"silenced": true})
	_check(not clouseau.request_ability(2), "a silenced character used an ability")
	await _frames(40)
	# Blackout (slot 2): it does not change Clouseau's speed, which is checked below.
	_check(clouseau.request_ability(2), "the Blackout did not activate")
	MatchState.request_effect(Roles.PANTHER, &"revealed", 2.0, {MatchTypes.PARAM_REVEALED: true})
	_check(MatchState.has_effect(Roles.PANTHER, &"revealed"), "no revealed effect")
	_check(MatchState.is_revealed(Roles.PANTHER), "the Panther is not revealed")
	await _frames(132)
	_check(not MatchState.is_revealed(Roles.PANTHER), "the reveal did not expire")
	MatchState.request_effect(Roles.CLOUSEAU, &"slow", 1.0, {"speed_mult": 0.5})
	input.move = Vector2.RIGHT
	await _frames(30)
	_check(absf(clouseau.move_speed - clouseau.max_speed * 0.5) < 2.0, "slowed speed is %.0f" % clouseau.move_speed)
	input.move = Vector2.ZERO
	await _frames(40)
	MatchState.request_effect(Roles.CLOUSEAU, &"root", 1.0, {"rooted": true})
	var before: Vector2 = clouseau.position
	input.move = Vector2.RIGHT
	await _frames(20)
	_check(clouseau.position.distance_to(before) < 1.0, "a rooted character moved")
	await _end_match(match_node)


func _test_fog() -> void:
	var match_node: Match = await _start_match()
	var panther: Character = match_node.get_character(Roles.PANTHER)
	var clouseau: Character = match_node.get_character(Roles.CLOUSEAU)
	var fog := match_node.get_node("Fog") as FogOfWar
	var mask := fog.get_node("Mask") as Polygon2D
	await _frames(3)
	_check(not clouseau.visible, "Clouseau is visible through the walls")
	_check(panther.visible, "the viewed Panther is hidden")
	var home: Vector2 = clouseau.global_position
	clouseau.global_position = panther.global_position + Vector2(3.0 * Map.TILE, 0.0)
	await _frames(3)
	_check(clouseau.visible, "Clouseau in the same room is hidden")
	clouseau.global_position = home
	await _frames(3)
	MatchState.request_effect(Roles.PANTHER, &"revealed", 2.0, {MatchTypes.PARAM_REVEALED: true})
	LocalView.set_view_role(Roles.CLOUSEAU)
	await _frames(3)
	_check(panther.visible, "the revealed Panther is hidden")
	_check(mask.polygon.size() == fog.ray_count, "visibility polygon has %d points" % mask.polygon.size())
	_check(mask.visible, "the fog is off")
	await _frames(132)
	_check(not panther.visible, "the Panther stays visible after the reveal")
	LocalView.toggle_view()
	await _frames(3)
	_check(panther.visible, "the Panther is hidden from his own view")
	MatchState.request_end(Roles.CLOUSEAU, MatchTypes.REASON_TIME_UP)
	await _frames(3)
	_check(panther.visible and clouseau.visible, "a character is hidden after the end")
	_check(not mask.visible, "the fog stays after the end")
	await _end_match(match_node)


## Only the hooks NET-1 / NET-2 build on; no networking.
func _test_network_hooks() -> void:
	await _test_authority_hooks()
	await _test_character_hooks()


func _test_authority_hooks() -> void:
	var match_node: Match = await _start_match({"exit_mode": MatchTypes.ExitMode.RANDOM, "rng_seed": 7})
	var before: Dictionary = MatchState.get_snapshot()
	await _take_diamond(match_node)
	var active: int = MatchState.active_exit_id
	_check(int(MatchState.get_snapshot(Roles.CLOUSEAU)["active_exit_id"]) == -1, "the snapshot leaks the exit to Clouseau")
	_check(int(MatchState.get_snapshot(Roles.PANTHER)["active_exit_id"]) == active, "the Panther snapshot lacks the exit")
	var after: Dictionary = MatchState.get_snapshot()

	var forwarded: Array[StringName] = []
	var holders: Array[StringName] = []
	var on_forward: Callable = func(method: StringName, _args: Array) -> void: forwarded.append(method)
	var on_holder: Callable = func(holder: StringName) -> void: holders.append(holder)
	MatchState.request_forwarded.connect(on_forward)
	MatchState.is_authority = false
	MatchState.request_effect(Roles.CLOUSEAU, &"slow", 5.0, {"speed_mult": 0.5})
	_check(forwarded == [&"request_effect"], "the request was not forwarded: %s" % str(forwarded))
	_check(not MatchState.has_effect(Roles.CLOUSEAU, &"slow"), "a non-authority peer stored the effect")
	MatchState.report_catch()
	_check(MatchState.is_playing(), "a non-authority peer judged a catch")
	MatchState.apply_snapshot(before)
	MatchState.diamond_holder_changed.connect(on_holder)
	MatchState.apply_snapshot(after)
	_check(MatchState.diamond_holder == Roles.PANTHER, "apply_snapshot did not set the holder")
	_check(holders == [Roles.PANTHER], "diamond_holder_changed: %s" % str(holders))
	MatchState.is_authority = true
	MatchState.request_forwarded.disconnect(on_forward)
	MatchState.diamond_holder_changed.disconnect(on_holder)

	MatchState.handle_forwarded_request(&"request_effect", [Roles.CLOUSEAU, &"slow", 5.0, {"speed_mult": 0.5}])
	_check(MatchState.has_effect(Roles.CLOUSEAU, &"slow"), "the forwarded request was not applied")
	MatchState.handle_forwarded_request(&"reset", [])
	_check(MatchState.diamond_holder == Roles.PANTHER, "a request outside the whitelist ran")
	await _end_match(match_node)


func _test_character_hooks() -> void:
	var match_node := (load("res://scenes/match/match.tscn") as PackedScene).instantiate() as Match
	match_node.countdown_time = 0.0
	var spawned: Array[Character] = []
	match_node.character_spawned.connect(func(character: Character) -> void: spawned.append(character))
	add_child(match_node)
	await _frames(3)
	_check(spawned.size() == 2, "character_spawned fired %d times" % spawned.size())
	var panther: Character = match_node.get_character(Roles.PANTHER)
	var clouseau: Character = match_node.get_character(Roles.CLOUSEAU)
	var slots: AbilitySlots = clouseau.get_abilities()

	var changed: Array[CharacterInput] = []
	panther.input_changed.connect(func(new_input: CharacterInput) -> void: changed.append(new_input))
	panther.set_input(CharacterInput.new())
	var before: Vector2 = panther.position
	Input.action_press("p1_move_right")
	await _frames(15)
	Input.action_release("p1_move_right")
	_check(changed.size() == 1, "input_changed was not emitted")
	_check(panther.position.distance_to(before) < 1.0, "a character with a plain input moves on keys")

	var routed: Array[int] = []
	clouseau.ability_router = func(_character: Character, slot: int) -> bool:
		routed.append(slot)
		return true
	_check(clouseau.request_ability(0) and routed == [0], "the ability router was not used")
	_check(slots.get_cooldown_left(0) == 0.0, "a routed request ran the ability")
	clouseau.ability_router = Callable()

	slots.play_remote(0)
	await _frames(2)
	_check(slots.get_cooldown_left(0) == 0.0 and not MatchState.is_revealed(Roles.PANTHER), "play_remote ran the ability")
	var activated: Array = []
	slots.ability_activated.connect(func(slot: int, id: StringName) -> void: activated.append([slot, id]))
	_check(clouseau.request_ability(0), "Speed Up did not activate")
	_check(activated == [[0, &"speed_up"]], "ability_activated: %s" % str(activated))

	var objects: Array[String] = []
	slots.world_object_spawned.connect(
			func(_slot: int, path: String, _at: Vector2, _data: Dictionary) -> void: objects.append(path))
	var root: Node = match_node.get_map().get_ability_objects_root()
	var object: Node2D = slots.get_ability(0).spawn_world_object("res://scenes/world/diamond.tscn", Vector2(512, 512))
	_check(object != null and object.get_parent() == root, "spawn_world_object did not add the node")
	_check(objects.size() == 1, "world_object_spawned was not emitted")
	if object != null:
		object.queue_free()
	await _end_match(match_node)
