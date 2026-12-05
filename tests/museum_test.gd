extends Node
## Test of the museum map (scenes/world/maps/museum.tscn): layout, the menu's map choice, lasers and cameras.
## Run: godot --headless res://tests/museum_test.tscn

const MUSEUM_PATH: String = "res://scenes/world/maps/museum.tscn"

var _failures: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_layout()
	await _test_map_choice()
	await _test_lasers_and_cameras()
	MapCatalog.selected_id = MapCatalog.DEFAULT_ID
	if _failures.is_empty():
		print("MUSEUM TEST: PASS")
		get_tree().quit(0)
	else:
		for f in _failures:
			print("  FAIL: ", f)
		print("MUSEUM TEST: FAIL (%d)" % _failures.size())
		get_tree().quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _scripted(character: Character) -> ScriptedInput:
	var scripted := ScriptedInput.new()
	character.set_input(scripted)
	return scripted


func _start_match() -> Match:
	var match_node := (load("res://scenes/match/match.tscn") as PackedScene).instantiate() as Match
	match_node.countdown_time = 0.0
	add_child(match_node)
	await _frames(3)
	return match_node


func _end_match(match_node: Match) -> void:
	match_node.queue_free()
	await _frames(2)
	MatchState.reset()
	LocalView.set_view_role(Roles.PANTHER)


func _test_layout() -> void:
	var map := (load(MUSEUM_PATH) as PackedScene).instantiate() as Map
	add_child(map)
	await _frames(2)
	_check(map.get_exit_ids() == [0, 1, 2, 3], "exit ids: %s" % str(map.get_exit_ids()))
	_check(map.get_doors().size() == 7, "expected 7 doors, got %d" % map.get_doors().size())
	var panther_spawn: Vector2 = map.get_spawn_position(Roles.PANTHER)
	var clouseau_spawn: Vector2 = map.get_spawn_position(Roles.CLOUSEAU)
	var diamond_at: Vector2 = map.get_diamond().global_position
	# A mirror image: the spawns are on the left, one above the other; the diamond is in the vault on the right.
	_check(panther_spawn.y < 10.0 * Map.TILE and clouseau_spawn.y > 38.0 * Map.TILE, "the spawns are not top-left and bottom-left")
	_check(absf(panther_spawn.x - clouseau_spawn.x) < Map.TILE, "the spawns are not above each other")
	_check(absf((panther_spawn.y + clouseau_spawn.y) / 2.0 - diamond_at.y) < 1.5 * Map.TILE, "the diamond is not on the middle row")
	_check(diamond_at.x > 90.0 * Map.TILE and diamond_at.x < 99.0 * Map.TILE and diamond_at.y > 19.0 * Map.TILE and diamond_at.y < 28.0 * Map.TILE, "the diamond is not in the vault")
	_check(map.get_node("World/Hazards").get_child_count() == 14, "expected 6 lasers + 8 cameras")
	# The door between the maze and the vault wing opens for a Panther walking up to it.
	var door: Door = null
	for candidate: Door in map.get_doors():
		if candidate.global_position == Vector2(84, 16) * Map.TILE:
			door = candidate
	_check(door != null, "no door at x 84, y 14-15")
	if door != null:
		var panther := (load("res://scenes/characters/panther.tscn") as PackedScene).instantiate() as Panther
		panther.position = Vector2(82.5, 15.0) * Map.TILE   # last maze column, next to the door
		map.get_characters_root().add_child(panther)
		var input: ScriptedInput = _scripted(panther)
		await _frames(2)
		_check(not door.is_open, "the door is open with nobody near")
		input.move = Vector2.RIGHT
		await _frames(100)
		_check(panther.position.x > 85.5 * Map.TILE, "the Panther did not pass the door: x=%.0f" % panther.position.x)
		panther.queue_free()
	map.queue_free()
	await _frames(2)


## The match uses the map chosen in the menu (camera bounds, spawns and exits too).
func _test_map_choice() -> void:
	_check(MapCatalog.has_map("museum"), "the museum is not in the map list")
	MapCatalog.selected_id = "museum"
	var match_node: Match = await _start_match()
	var map: Map = match_node.get_map()
	_check(map.scene_file_path == MUSEUM_PATH, "the match did not load the museum: " + map.scene_file_path)
	var panther: Character = match_node.get_character(Roles.PANTHER)
	_check(panther != null and panther.global_position.distance_to(map.get_spawn_position(Roles.PANTHER)) < 2.0, "Panther is not at the museum spawn")
	await _end_match(match_node)
	MapCatalog.selected_id = MapCatalog.DEFAULT_ID
	match_node = await _start_match()
	_check(match_node.get_map().scene_file_path == MapCatalog.DEFAULT_PATH, "the standard map is not back")
	await _end_match(match_node)


## A laser that is on and a camera that looks at the Panther reveal him (the laser slows him too).
func _test_lasers_and_cameras() -> void:
	MapCatalog.selected_id = "museum"
	var match_node: Match = await _start_match()
	var panther: Character = match_node.get_character(Roles.PANTHER)
	var laser: LaserBarrier = match_node.get_map().get_node("World/Hazards/Laser00") as LaserBarrier
	_check(laser != null and panther != null, "no laser or no Panther")
	if laser != null and panther != null:
		panther.global_position = laser.global_position + Vector2.RIGHT.rotated(deg_to_rad(laser.angle_degrees)) * laser.length / 2.0
		var waited: int = 0
		while not laser.is_on and waited < 400:
			await _frames(1)
			waited += 1
		await _frames(3)
		_check(laser.is_on, "the laser never switched on")
		_check(MatchState.is_revealed(Roles.PANTHER), "the laser did not reveal the Panther")
		_check(MatchState.get_speed_multiplier(Roles.PANTHER) < 1.0, "the laser did not slow the Panther")
	await _end_match(match_node)

	match_node = await _start_match()
	panther = match_node.get_character(Roles.PANTHER)
	var camera: SecurityCamera = null
	for child: Node in match_node.get_map().get_node("World/Hazards").get_children():
		if child is SecurityCamera and (child as SecurityCamera).facing_degrees == 90.0:
			camera = child as SecurityCamera
	_check(camera != null, "no camera looking down")
	if camera != null:
		camera.sweep_degrees = 0.0   # look straight ahead so the test spot is the same every time
		await _frames(2)
		panther.global_position = camera.global_position + Vector2.RIGHT.rotated(deg_to_rad(camera._angle)) * 300.0
		await _frames(3)
		_check(MatchState.is_revealed(Roles.PANTHER), "the camera did not reveal the Panther")
		# Clouseau gets an arrow toward the Panther for 5 s (only in his view).
		_check(is_equal_approx(MatchState.get_effect_time_left(Roles.PANTHER, CameraTrackArrow.TRACK_EFFECT), camera.track_time) \
			or MatchState.get_effect_time_left(Roles.PANTHER, CameraTrackArrow.TRACK_EFFECT) > camera.track_time - 0.2,
			"the camera did not start the 5 s tracking arrow")
		var arrow := get_tree().get_first_node_in_group(CameraTrackArrow.GROUP) as CameraTrackArrow
		_check(arrow != null, "no CameraTrackArrow in the match")
		if arrow != null:
			await get_tree().process_frame
			_check(not arrow.visible, "the arrow shows in the Panther's view")
			LocalView.set_view_role(Roles.CLOUSEAU)
			await get_tree().process_frame
			await get_tree().process_frame
			_check(arrow.visible, "the arrow does not show in Clouseau's view")
			var clouseau: Character = match_node.get_character(Roles.CLOUSEAU)
			var to_arrow: Vector2 = arrow.global_position - (clouseau.global_position + Vector2(0.0, -arrow.body_height))
			var to_panther: Vector2 = panther.global_position - clouseau.global_position
			_check(absf(angle_difference(to_arrow.angle(), to_panther.angle())) < 0.2, "the arrow does not point toward the Panther")
	await _end_match(match_node)
