extends SceneTree
## Builds scenes/world/map.tscn from scratch out of tools/map_layout.txt.
## Run:  godot --headless --script res://tools/build_map.gd
## Another map (shows up in the main menu by itself, see MapCatalog):
##   godot --headless --script res://tools/build_map.gd -- layout=res://tools/maps/<id>.txt out=res://scenes/world/maps/<id>.tscn
##
## Legend: '#' wall  '.' floor  'D' door gap  'P' / 'C' spawns  '0'-'9' exits  '$' diamond  ' ' nothing
##         'h' / 'v' laser barrier (a run of cells = one beam)  'n' 's' 'e' 'w' camera (look direction)

const LAYOUT_PATH := "res://tools/map_layout.txt"
const OUT_PATH := "res://scenes/world/map.tscn"
const TILE: int = 64
const SOURCE_ID: int = 0
const FLOOR_TILE := Vector2i(0, 0)
const WALL_TILE := Vector2i(2, 0)

var _failed: bool = false
var _layout_path: String = LAYOUT_PATH
var _out_path: String = OUT_PATH


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("layout="):
			_layout_path = arg.trim_prefix("layout=")
		elif arg.begins_with("out="):
			_out_path = arg.trim_prefix("out=")
	var rows: PackedStringArray = _read_layout()
	if _failed:
		quit(1)
		return
	var map: Node2D = _build(rows)
	if _failed:
		map.free()
		quit(1)
		return
	var door_count: int = map.get_node("World/Doors").get_child_count()
	var exit_count: int = map.get_node("FloorDecals/Exits").get_child_count()
	var packed := PackedScene.new()
	var err: Error = packed.pack(map)
	if err == OK:
		err = ResourceSaver.save(packed, _out_path)
	map.free()
	if err != OK:
		push_error("build_map: cannot save %s: %s" % [_out_path, error_string(err)])
		quit(1)
		return
	_stabilize_ids()
	print("build_map: %dx%d, %d doors, %d exits -> OK" % [rows[0].length(), rows.size(), door_count, exit_count])
	quit(0)


func _fail(message: String) -> void:
	_failed = true
	push_error("build_map: " + message)


func _read_layout() -> PackedStringArray:
	var text: String = FileAccess.get_file_as_string(_layout_path)
	var rows: PackedStringArray = text.replace("\r", "").trim_suffix("\n").split("\n")
	if text.is_empty():
		_fail("cannot read " + _layout_path)
		return rows
	for y in rows.size():
		if rows[y].length() != rows[0].length():
			_fail("row %d has length %d, expected %d" % [y, rows[y].length(), rows[0].length()])
	return rows


func _build(rows: PackedStringArray) -> Node2D:
	var map := Node2D.new()
	map.name = "Map"
	map.set_script(load("res://scripts/world/map.gd"))
	var tile_set := load("res://assets/world/world_tileset.tres") as TileSet

	var floor_layer := TileMapLayer.new()
	floor_layer.tile_set = tile_set
	_add(map, map, floor_layer, "Floor")
	var decals: Node2D = _add(map, map, Node2D.new(), "FloorDecals")
	var exits: Node2D = _add(map, decals, Node2D.new(), "Exits")
	var world: Node2D = _add(map, map, Node2D.new(), "World")
	world.y_sort_enabled = true
	var walls := TileMapLayer.new()
	walls.set_script(load("res://scripts/world/walls_layer.gd"))
	walls.tile_set = tile_set
	walls.y_sort_enabled = true
	_add(map, world, walls, "Walls")
	var doors: Node2D = _add(map, world, Node2D.new(), "Doors")
	doors.y_sort_enabled = true

	var markers: Dictionary = {}  # char -> Array[Vector2i]
	for y in rows.size():
		for x in rows[y].length():
			var symbol: String = rows[y][x]
			var cell := Vector2i(x, y)
			if symbol == " ":
				continue
			if symbol == "#":
				walls.set_cell(cell, SOURCE_ID, WALL_TILE)
				continue
			floor_layer.set_cell(cell, SOURCE_ID, FLOOR_TILE)
			if symbol == ".":
				continue
			if not (symbol in ["D", "P", "C", "$", "h", "v", "n", "s", "e", "w"] or symbol.is_valid_int()):
				_fail("unknown symbol '%s' at %s" % [symbol, cell])
			if not markers.has(symbol):
				markers[symbol] = []
			(markers[symbol] as Array).append(cell)
	walls.set("floor_layer", floor_layer)
	walls.call("retile")

	_add_doors(map, doors, markers.get("D", []))
	_add_exits(map, exits, markers)
	var diamond_cell: Vector2i = _single(markers, "$")
	var diamond: Node2D = _instance(map, world, "res://scenes/world/diamond.tscn", "Diamond")
	diamond.position = Vector2((diamond_cell.x + 0.5) * TILE, (diamond_cell.y + 1) * TILE - 8.0)
	var hazards: Node2D = _add(map, world, Node2D.new(), "Hazards")
	hazards.y_sort_enabled = true
	_add_lasers(map, hazards, markers)
	_add_cameras(map, hazards, markers)
	# Paintings, sconces, tables, lamps: placed from the cells when the map enters the tree.
	var decor := Node2D.new()
	decor.set_script(load("res://scripts/world/museum_decor.gd"))
	_add(map, world, decor, "Decor")
	decor.y_sort_enabled = true
	var ability_objects: Node2D = _add(map, world, Node2D.new(), "AbilityObjects")
	ability_objects.y_sort_enabled = true
	var characters: Node2D = _add(map, world, Node2D.new(), "Characters")
	characters.y_sort_enabled = true

	var spawns: Node2D = _add(map, map, Node2D.new(), "Spawns")
	for entry: Array in [["P", "PantherSpawn"], ["C", "ClouseauSpawn"]]:
		var cell: Vector2i = _single(markers, entry[0])
		var marker: Node2D = _add(map, spawns, Marker2D.new(), entry[1])
		marker.position = (Vector2(cell) + Vector2(0.5, 0.5)) * TILE
	return map


func _add(map: Node, parent: Node, node: Node2D, node_name: String) -> Node2D:
	node.name = node_name
	parent.add_child(node)
	if node != map:
		node.owner = map
	return node


func _instance(map: Node, parent: Node, scene_path: String, node_name: String) -> Node2D:
	var packed := load(scene_path) as PackedScene
	var node := packed.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node2D
	return _add(map, parent, node, node_name)


func _single(markers: Dictionary, symbol: String) -> Vector2i:
	var cells: Array = markers.get(symbol, [])
	if cells.size() != 1:
		_fail("expected exactly one '%s', found %d" % [symbol, cells.size()])
		return Vector2i.ZERO
	return cells[0]


## The bounding rect of the cells; fails if the cells do not fill it.
func _bounds(cells: Array, what: String) -> Rect2i:
	var rect := Rect2i(cells[0], Vector2i.ONE)
	for cell: Vector2i in cells:
		rect = rect.merge(Rect2i(cell, Vector2i.ONE))
	if rect.size.x * rect.size.y != cells.size():
		_fail("%s at %s is not a rectangle" % [what, rect.position])
	return rect


## One door per 4-connected group of 'D' cells, named in row-major order.
func _add_doors(map: Node, parent: Node, cells: Array) -> void:
	var open: Dictionary = {}
	for cell: Vector2i in cells:
		open[cell] = true
	var count: int = 0
	for start: Vector2i in cells:
		if not open.has(start):
			continue
		var group: Array = []
		var stack: Array[Vector2i] = [start]
		open.erase(start)
		while not stack.is_empty():
			var cell: Vector2i = stack.pop_back()
			group.append(cell)
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if open.has(cell + step):
					open.erase(cell + step)
					stack.append(cell + step)
		var rect: Rect2i = _bounds(group, "door")
		var door: Node2D = _instance(map, parent, "res://scenes/world/door.tscn", "Door%02d" % count)
		door.set("size_tiles", rect.size)
		door.position = Vector2(rect.position.x, rect.end.y) * TILE
		count += 1


## One LaserBarrier per straight run of 'h' (horizontal beam) or 'v' (vertical beam) cells.
## The beam spans the whole run, from the edge of its first cell to the edge of its last.
func _add_lasers(map: Node, parent: Node, markers: Dictionary) -> void:
	var count: int = 0
	for symbol: String in ["h", "v"]:
		var open: Dictionary = {}
		for cell: Vector2i in markers.get(symbol, []):
			open[cell] = true
		var step: Vector2i = Vector2i.RIGHT if symbol == "h" else Vector2i.DOWN
		for start: Vector2i in markers.get(symbol, []):
			if not open.has(start) or open.has(start - step):
				continue
			var length: int = 0
			while open.has(start + step * length):
				open.erase(start + step * length)
				length += 1
			var laser := Node2D.new()
			laser.set_script(load("res://scripts/world/laser_barrier.gd"))
			_add(map, parent, laser, "Laser%02d" % count)
			laser.set("length", float(length * TILE))
			laser.set("angle_degrees", 0.0 if symbol == "h" else 90.0)
			laser.set("phase_offset", float((start.x * 7 + start.y * 3) % 10) * 0.28)
			if symbol == "h":
				laser.position = Vector2(start.x * TILE, (start.y + 0.5) * TILE)
			else:
				laser.position = Vector2((start.x + 0.5) * TILE, start.y * TILE)
			count += 1


## Cameras: 'n' 's' 'e' 'w' = the direction the camera looks in (up, down, right, left).
func _add_cameras(map: Node, parent: Node, markers: Dictionary) -> void:
	var facing: Dictionary = {"n": -90.0, "s": 90.0, "e": 0.0, "w": 180.0}
	var count: int = 0
	for symbol: String in ["n", "s", "e", "w"]:
		for cell: Vector2i in markers.get(symbol, []):
			var camera := Node2D.new()
			camera.set_script(load("res://scripts/world/security_camera.gd"))
			_add(map, parent, camera, "Camera%02d" % count)
			camera.set("facing_degrees", facing[symbol])
			camera.set("phase_offset", float((cell.x * 5 + cell.y * 3) % 7) * 1.0)
			camera.position = (Vector2(cell) + Vector2(0.5, 0.5)) * TILE
			count += 1


func _add_exits(map: Node, parent: Node, markers: Dictionary) -> void:
	var count: int = 0
	for digit in 10:
		if not markers.has(str(digit)):
			continue
		if digit != count:
			_fail("exit ids must be 0..N-1 without gaps (exit %d is missing)" % count)
		var rect: Rect2i = _bounds(markers[str(digit)], "exit %d" % digit)
		var exit: Node2D = _instance(map, parent, "res://scenes/world/exit_zone.tscn", "Exit%d" % digit)
		exit.set("exit_id", digit)
		exit.set("size_tiles", rect.size)
		exit.position = Vector2(rect.position.x, rect.end.y) * TILE
		count += 1


## The saver gives resources and nodes random ids. Replace them with counted ones,
## so the same layout always gives the same file.
func _stabilize_ids() -> void:
	var text: String = FileAccess.get_file_as_string(_out_path)
	var ids := RegEx.create_from_string("\\[ext_resource [^\\]]*? id=\"([^\"]+)\"\\]|\\[sub_resource [^\\]]*? id=\"([^\"]+)\"\\]")
	var index: int = 1
	for found: RegExMatch in ids.search_all(text):
		var old: String = found.get_string(1) if found.get_string(1) != "" else found.get_string(2)
		text = text.replace("\"%s\"" % old, "\"id_%d\"" % index)
		index += 1
	var node_ids := RegEx.create_from_string(" unique_id=\\d+")
	text = node_ids.sub(text, "", true)
	var uid := RegEx.create_from_string("(\\[gd_scene [^\\]]*?) uid=\"uid://[a-z0-9]+\"")
	text = uid.sub(text, "$1")
	var file := FileAccess.open(_out_path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
