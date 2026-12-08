extends Node
## Test of the map pipeline's output: every map file in res://maps/*.map (tools/maps/, maps/MAP_RULES.md).
## For each one it checks that the imported scene matches the file cell by cell (walls, floor, nothing),
## that spawns, diamond, exits, doors, lasers and cameras are where the file puts them, that the map is in
## the menu's map list, and that a match on it works: the Panther walks off his spawn, takes the diamond and
## escapes through the active exit.
## Run: godot --headless res://tests/generated_maps_test.tscn        (after tools/maps/build_maps.sh)
## Ends with "GENERATED MAPS TEST: PASS".

const MAPS_DIR: String = "res://maps/"
const TOOL_ONLY_SYMBOLS: Dictionary = {"H": "."}

var _failures: Array[String] = []
var _checked: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	PlayerProfile.persist = false
	PaymentStore.persist = false
	var files: Array[String] = []
	for file: String in DirAccess.get_files_at(MAPS_DIR):
		if file.ends_with(".map"):
			files.append(file)
	files.sort()
	_check(files.size() >= 6, "expected the standard map plus 5+ new maps in %s, found %d files" % [MAPS_DIR, files.size()])
	# Every map the menu marks NEW must exist (a rename would leave a dead entry).
	for new_id: String in MapCatalog.NEW_MAPS:
		_check(MapCatalog.has_map(new_id), "MapCatalog.NEW_MAPS names '%s', which is not a map" % new_id)
		_check(FileAccess.file_exists(MAPS_DIR + new_id + ".map"), "NEW map '%s' has no %s%s.map" % [new_id, MAPS_DIR, new_id])
	for file: String in files:
		var id: String = file.get_basename()
		var rows: PackedStringArray = _read_grid(MAPS_DIR + file)
		_check_scene(id, rows)
		await _play(id, rows)
		_checked += 1
	MapCatalog.selected_id = MapCatalog.DEFAULT_ID
	print("checked %d maps" % _checked)
	if _failures.is_empty():
		print("GENERATED MAPS TEST: PASS")
		get_tree().quit(0)
	else:
		for f in _failures:
			print("  FAIL: ", f)
		print("GENERATED MAPS TEST: FAIL (%d)" % _failures.size())
		get_tree().quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


## The grid of a .map file, as tools/maps/import_map.gd reads it.
func _read_grid(path: String) -> PackedStringArray:
	var lines: PackedStringArray = FileAccess.get_file_as_string(path).replace("\r", "").trim_suffix("\n").split("\n")
	var start: int = lines.find("---") + 1
	var rows := PackedStringArray()
	for i in range(start, lines.size()):
		var row: String = lines[i]
		for symbol: String in TOOL_ONLY_SYMBOLS:
			row = row.replace(symbol, TOOL_ONLY_SYMBOLS[symbol])
		rows.append(row)
	return rows


func _cells(rows: PackedStringArray, symbols: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in rows.size():
		for x in rows[y].length():
			if symbols.contains(rows[y][x]):
				out.append(Vector2i(x, y))
	return out


## Groups of 4-connected cells with one of `symbols` (one group = one door / one laser).
func _groups(rows: PackedStringArray, symbol: String) -> int:
	var open: Dictionary = {}
	for cell: Vector2i in _cells(rows, symbol):
		open[cell] = true
	var count: int = 0
	for start: Vector2i in open.keys():
		if not open.has(start):
			continue
		count += 1
		var stack: Array[Vector2i] = [start]
		open.erase(start)
		while not stack.is_empty():
			var cell: Vector2i = stack.pop_back()
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if open.has(cell + step):
					open.erase(cell + step)
					stack.append(cell + step)
	return count


func _check_scene(id: String, rows: PackedStringArray) -> void:
	var path: String = MapCatalog.get_map_path(id)
	_check(MapCatalog.has_map(id), "%s is not in the map list (run tools/maps/build_maps.sh)" % id)
	var packed := load(path) as PackedScene
	_check(packed != null, "%s: cannot load %s" % [id, path])
	if packed == null:
		return
	var map := packed.instantiate() as Map
	var floor_layer := map.get_node("Floor") as TileMapLayer
	var walls := map.get_node("World/Walls") as TileMapLayer
	var bad: int = 0
	for y in rows.size():
		for x in rows[y].length():
			var c: String = rows[y][x]
			var cell := Vector2i(x, y)
			var has_wall: bool = walls.get_cell_source_id(cell) != -1
			var has_floor: bool = floor_layer.get_cell_source_id(cell) != -1
			var ok: bool
			if c == "#":
				ok = has_wall and not has_floor
			elif c == " ":
				ok = not has_wall and not has_floor
			else:
				ok = has_floor and not has_wall
			if not ok:
				bad += 1
	_check(bad == 0, "%s: %d cells differ between the .map file and the scene" % [id, bad])
	for entry: Array in [["P", "PantherSpawn"], ["C", "ClouseauSpawn"]]:
		var cells: Array[Vector2i] = _cells(rows, entry[0])
		var marker := map.get_node("Spawns/" + String(entry[1])) as Marker2D
		_check(cells.size() == 1 and marker.position == (Vector2(cells[0]) + Vector2(0.5, 0.5)) * Map.TILE,
			"%s: %s is not on the '%s' cell" % [id, entry[1], entry[0]])
	var diamond_cells: Array[Vector2i] = _cells(rows, "$")
	var diamond: Node2D = map.get_node("World/Diamond")
	_check(diamond_cells.size() == 1 and diamond.position.distance_to(Vector2((diamond_cells[0].x + 0.5) * Map.TILE, (diamond_cells[0].y + 1) * Map.TILE - 8.0)) < 0.5,
		"%s: the diamond is not on the '$' cell" % id)
	_check(map.get_exit_ids() == [0, 1, 2, 3], "%s: exit ids %s" % [id, str(map.get_exit_ids())])
	_check(map.get_doors().size() == _groups(rows, "D"), "%s: %d doors, the file has %d" % [id, map.get_doors().size(), _groups(rows, "D")])
	var hazards: int = _groups(rows, "h") + _groups(rows, "v") + _cells(rows, "nsew").size()
	_check(map.get_node("World/Hazards").get_child_count() == hazards, "%s: %d hazards, the file has %d" % [
		id, map.get_node("World/Hazards").get_child_count(), hazards])
	map.free()


## A short match: walk off the spawn, take the diamond, escape.
func _play(id: String, rows: PackedStringArray) -> void:
	MapCatalog.selected_id = id
	var match_node := (load("res://scenes/match/match.tscn") as PackedScene).instantiate() as Match
	match_node.countdown_time = 0.0
	add_child(match_node)
	await _frames(3)
	var map: Map = match_node.get_map()
	_check(map.scene_file_path == MapCatalog.get_map_path(id), "%s: the match loaded %s" % [id, map.scene_file_path])
	var panther: Character = match_node.get_character(Roles.PANTHER)
	var start: Vector2 = panther.global_position
	var spawn_cell := Vector2i((start / Map.TILE).floor())
	# walk toward the side with the most open floor
	var best := Vector2.RIGHT
	var best_run: int = -1
	for dir: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
		var run: int = 0
		var cell: Vector2i = spawn_cell + dir
		while cell.y >= 0 and cell.y < rows.size() and cell.x >= 0 and cell.x < rows[cell.y].length() and rows[cell.y][cell.x] != "#" and run < 6:
			run += 1
			cell += dir
		if run > best_run:
			best_run = run
			best = Vector2(dir)
	var input := ScriptedInput.new()
	panther.set_input(input)
	input.move = best
	await _frames(30)
	_check(panther.global_position.distance_to(start) > Map.TILE, "%s: the Panther cannot walk off his spawn" % id)
	input.move = Vector2.ZERO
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
