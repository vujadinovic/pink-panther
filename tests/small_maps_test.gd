extends Node
## The small maps (gallery, arena, crossroads) load in a match: spawns, 4 exits, a diamond, the Panther can leave his room.
## Run: godot --headless --fixed-fps 60 res://tests/small_maps_test.tscn

var _failures: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _run() -> void:
	for id: String in ["gallery", "arena", "crossroads"]:
		_check(MapCatalog.has_map(id), id + " is not in the map list")
		MapCatalog.selected_id = id
		var match_node := (load("res://scenes/match/match.tscn") as PackedScene).instantiate() as Match
		match_node.countdown_time = 0.0
		add_child(match_node)
		await _frames(3)
		var map: Map = match_node.get_map()
		_check(map.get_exit_ids() == [0, 1, 2, 3], id + ": exit ids " + str(map.get_exit_ids()))
		_check(map.get_diamond() != null, id + ": no diamond")
		var panther: Character = match_node.get_character(Roles.PANTHER)
		var scripted := ScriptedInput.new()
		panther.set_input(scripted)
		scripted.move = Vector2.RIGHT
		var start_x: float = panther.position.x
		await _frames(60)
		_check(panther.position.x > start_x + 100.0, id + ": the Panther does not walk")
		match_node.queue_free()
		await _frames(2)
		MatchState.reset()
		LocalView.set_view_role(Roles.PANTHER)
	MapCatalog.selected_id = MapCatalog.DEFAULT_ID
	if _failures.is_empty():
		print("SMALL MAPS TEST: PASS")
		get_tree().quit(0)
	else:
		for f in _failures:
			print("  FAIL: ", f)
		print("SMALL MAPS TEST: FAIL")
		get_tree().quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
