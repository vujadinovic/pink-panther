extends Node
## The fog polygon built with the wall grid must equal the one built with physics queries only.
## Run: godot --headless res://tests/perf/fog_equiv_test.tscn  (prints FOG EQUIV TEST: PASS)

var _fails: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	for map_id: String in ["standard", "museum", "arena", "serpent_gallery"]:
		await _test_map(map_id)
	MapCatalog.selected_id = MapCatalog.DEFAULT_ID
	print("FOG EQUIV TEST: ", "PASS" if _fails == 0 else "FAIL (%d)" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _test_map(map_id: String) -> void:
	MapCatalog.selected_id = map_id
	var match_node := (load("res://scenes/match/match.tscn") as PackedScene).instantiate() as Match
	match_node.countdown_time = 0.0
	add_child(match_node)
	for i in 3:
		await get_tree().physics_frame
	var fog := match_node.get_node("Fog") as FogOfWar
	var viewer: Character = LocalView.get_view_character()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var map: Map = match_node.get_map()
	var used: Rect2i = map.get_walls().get_used_rect()
	var compared: int = 0
	var mismatches: int = 0
	for n in 400:
		var tile := Vector2(rng.randi_range(used.position.x, used.end.x), rng.randi_range(used.position.y, used.end.y))
		# Also integer / half positions: rays along tile edges.
		var spot: Vector2 = tile * 64.0 + Vector2(rng.randf() * 64.0, rng.randf() * 64.0)
		if n % 4 == 0:
			spot = tile * 64.0 + Vector2(32.0, 32.0)
		elif n % 4 == 1:
			spot = tile * 64.0
		viewer.global_position = spot
		fog.use_cell_grid = true
		var with_grid: PackedVector2Array = fog._visibility_polygon(viewer).duplicate()
		fog.use_cell_grid = false
		var without: PackedVector2Array = fog._visibility_polygon(viewer).duplicate()
		compared += 1
		if with_grid != without:
			mismatches += 1
	fog.use_cell_grid = true
	fog._visibility_polygon(viewer)
	if fog._grid_w <= 0:
		mismatches += 1000
		print("wall grid was not built")
	print("%s: %d positions, %d mismatches" % [map_id, compared, mismatches])
	viewer.global_position = map.get_spawn_position(Roles.PANTHER) + Vector2(300.0, 100.0)
	var t0: int = Time.get_ticks_usec()
	fog.use_cell_grid = true
	for i in 100:
		fog._visibility_polygon(viewer)
	var t1: int = Time.get_ticks_usec()
	fog.use_cell_grid = false
	for i in 100:
		fog._visibility_polygon(viewer)
	var t2: int = Time.get_ticks_usec()
	print("  polygon ms: grid %.3f, physics only %.3f" % [float(t1 - t0) / 100000.0, float(t2 - t1) / 100000.0])
	_fails += mismatches
	match_node.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	MatchState.reset()
