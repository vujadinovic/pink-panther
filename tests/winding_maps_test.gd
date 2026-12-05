extends Node
## Test of the three winding maps (tools/generate_winding_maps.py): each one loads in a match from the
## menu's map choice, has its exits, doors and hazards, the Panther can walk off his spawn, take the
## diamond and escape through the active exit.
## Run: godot --headless res://tests/winding_maps_test.tscn

const MAP_IDS: Array[String] = ["serpent_gallery", "sculpture_garden", "grand_atrium"]

var _failures: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	for id: String in MAP_IDS:
		await _test_map(id)
	MapCatalog.selected_id = MapCatalog.DEFAULT_ID
	if _failures.is_empty():
		print("WINDING MAPS TEST: PASS")
		get_tree().quit(0)
	else:
		for f in _failures:
			print("  FAIL: ", f)
		print("WINDING MAPS TEST: FAIL (%d)" % _failures.size())
		get_tree().quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _test_map(id: String) -> void:
	_check(MapCatalog.has_map(id), "%s is not in the map list" % id)
	MapCatalog.selected_id = id
	var match_node := (load("res://scenes/match/match.tscn") as PackedScene).instantiate() as Match
	match_node.countdown_time = 0.0
	add_child(match_node)
	await _frames(3)
	var map: Map = match_node.get_map()
	_check(map.scene_file_path == MapCatalog.get_map_path(id), "%s: the match loaded %s" % [id, map.scene_file_path])
	_check(map.get_exit_ids() == [0, 1, 2, 3], "%s: exit ids %s" % [id, str(map.get_exit_ids())])
	_check(map.get_doors().size() == 4, "%s: expected 4 vault doors, got %d" % [id, map.get_doors().size()])
	_check(map.get_node("World/Hazards").get_child_count() == 12, "%s: expected 6 lasers + 6 cameras" % id)
	var panther_spawn: Vector2 = map.get_spawn_position(Roles.PANTHER)
	var clouseau_spawn: Vector2 = map.get_spawn_position(Roles.CLOUSEAU)
	_check(absf(panther_spawn.x - clouseau_spawn.x) < 1.0 and panther_spawn.y < clouseau_spawn.y, "%s: spawns are not mirrored" % id)

	# The Panther walks off his spawn (not stuck in a wall).
	var panther: Character = match_node.get_character(Roles.PANTHER)
	var input := ScriptedInput.new()
	panther.set_input(input)
	input.move = Vector2.RIGHT
	await _frames(30)
	_check(panther.global_position.x > panther_spawn.x + Map.TILE, "%s: the Panther cannot walk off his spawn" % id)
	input.move = Vector2.ZERO

	# Diamond, then the active exit: the Panther escapes.
	panther.global_position = map.get_diamond().global_position
	await _frames(5)
	_check(MatchState.diamond_holder == Roles.PANTHER, "%s: the diamond was not taken" % id)
	var exit_id: int = MatchState.active_exit_id
	_check(exit_id >= 0, "%s: no active exit" % id)
	if exit_id >= 0:
		panther.global_position = map.get_exit(exit_id).global_position + Vector2(1.0, -1.0) * Map.TILE
		await _frames(5)
		_check(MatchState.phase == MatchTypes.Phase.ENDED and MatchState.winner == Roles.PANTHER,
			"%s: the Panther did not escape through exit %d" % [id, exit_id])
	match_node.queue_free()
	await _frames(2)
	MatchState.reset()
	LocalView.set_view_role(Roles.PANTHER)
