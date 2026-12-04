extends SceneTree
## Builds the jewelry store level (scenes/world/jewelry_store.tscn) from the data below: floors, walls
## (generated around the floors), the round diamond hall, 8 rooms, corridors, furniture, pickups, lasers,
## cameras, the red door, the exit and the detective. Run (after --import, and after
## `build_tileset.gd` if the art changed):
##   godot --headless --script res://tools/build_jewelry_level.gd
## Edit the layout here and re-run. (Tile data in a .tscn is one binary blob, so only ONE person edits
## the map, and this script is the source of truth.)
##
## All positions are in TILES (1 tile = 16 world units); x to the right, y down.
## Floor row = tile atlas row (see tools/jewelry_art.py): 0 corridor, 1 lobby marble, 2 parquet, 3 checker,
## 4 vault steel, 5 burgundy carpet, 6 ruby carpet, 7 teal tile, 8 pink marble, 9 hall mosaic, 10 gold.
## Wall style = 0 brick, 1 wood, 2 steel, 3 cream stone.

const OUT_PATH := "res://scenes/world/jewelry_store.tscn"
const U := 16.0
const SOURCE_ID := 0
const COL_TOP := 4

# name, rect (x, y, w, h), floor row, wall style
const ROOMS: Array = [
	["nw_vault", Rect2i(3, 3, 22, 18), 4, 2],
	["n_office", Rect2i(36, 3, 29, 18), 5, 1],
	["ne_ruby", Rect2i(76, 3, 22, 18), 6, 3],
	["w_gems", Rect2i(3, 28, 22, 25), 3, 0],
	["e_pearls", Rect2i(76, 28, 22, 25), 7, 0],
	["sw_watches", Rect2i(3, 60, 22, 18), 2, 1],
	["lobby", Rect2i(36, 60, 29, 18), 1, 3],
	["se_gallery", Rect2i(76, 60, 22, 18), 8, 3],
]
const CORRIDORS: Array[Rect2i] = [
	Rect2i(25, 10, 11, 3), Rect2i(65, 10, 11, 3),      # NW-N, N-NE
	Rect2i(12, 21, 3, 7), Rect2i(85, 21, 3, 7),        # NW-W, NE-E
	Rect2i(12, 53, 3, 7), Rect2i(85, 53, 3, 7),        # W-SW, E-SE
	Rect2i(25, 66, 11, 3), Rect2i(65, 66, 11, 3),      # SW-lobby, lobby-SE
	Rect2i(49, 21, 2, 9),                              # office -> hall (behind the red door)
]
const HALL_CENTER := Vector2(50.0, 40.0)   # in grid lines (cell centers are +0.5)
const HALL_RADIUS := 10.0
const HALL_WALL_STYLE := 3

var _root: Node2D
var _floor: TileMapLayer
var _walls: TileMapLayer
var _world: Node2D
var _floor_cells: Dictionary = {}   # Vector2i -> Vector2i(row, wall style)
var _counts: Dictionary = {}


func _initialize() -> void:
	_root = Node2D.new()
	_root.name = "JewelryStore"
	var tile_set := load("res://assets/world/world_tileset.tres") as TileSet

	_floor = _layer("Floor", tile_set)
	_walls = _layer("Walls", tile_set)
	_walls.set_script(load("res://scripts/world/walls_layer.gd"))
	_world = Node2D.new()
	_world.name = "World"
	_world.y_sort_enabled = true
	_root.add_child(_world)
	_world.owner = _root

	_paint_floors()
	_paint_walls()
	_walls.set("floor_layer", _floor)
	_walls.call("retile")

	_build_lobby()
	_build_sw()
	_build_nw()
	_build_w()
	_build_n()
	_build_ne()
	_build_e()
	_build_se()
	_build_hall()
	_build_corridors()
	_build_player_and_exit()
	_build_detective()
	_build_camera_and_nav()

	var packed := PackedScene.new()
	var err := packed.pack(_root)
	if err == OK:
		err = ResourceSaver.save(packed, OUT_PATH)
	print("Saved %s (%s)  floor cells: %d, wall cells: %d" % [OUT_PATH, error_string(err), _floor_cells.size(), _walls.get_used_cells().size()])
	print("Objects: ", _counts)
	_root.free()
	quit(0 if err == OK else 1)


# --- Tiles -------------------------------------------------------------------

func _layer(layer_name: String, tile_set: TileSet) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.name = layer_name
	layer.tile_set = tile_set
	layer.scale = Vector2(0.5, 0.5)  # 32 px art on a 16 unit cell
	_root.add_child(layer)
	layer.owner = _root
	return layer


func _paint_floors() -> void:
	for room: Array in ROOMS:
		var rect: Rect2i = room[1]
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				_floor_cells[Vector2i(x, y)] = Vector2i(room[2], room[3])
	for rect: Rect2i in CORRIDORS:
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				_floor_cells[Vector2i(x, y)] = Vector2i(0, 0)
	# The round hall: mosaic floor with a gold ring and a gold medallion in the middle.
	for y in range(int(HALL_CENTER.y - HALL_RADIUS) - 1, int(HALL_CENTER.y + HALL_RADIUS) + 2):
		for x in range(int(HALL_CENTER.x - HALL_RADIUS) - 1, int(HALL_CENTER.x + HALL_RADIUS) + 2):
			var d: float = Vector2(x + 0.5, y + 0.5).distance_to(HALL_CENTER)
			if d > HALL_RADIUS:
				continue
			var gold: bool = d < 2.6 or absf(d - 6.0) < 0.6
			_floor_cells[Vector2i(x, y)] = Vector2i(10 if gold else 9, HALL_WALL_STYLE)
	for cell: Vector2i in _floor_cells:
		var info: Vector2i = _floor_cells[cell]
		_floor.set_cell(cell, SOURCE_ID, Vector2i((cell.x + cell.y) & 1, info.x))


func _paint_walls() -> void:
	# A wall cell is any non-floor cell with floor within 2 cells sideways, 2 below, or 3 above... i.e. the
	# floor is at (dx -2..2, dy -2..3) from it. A horizontal wall above a floor is then 3 tiles thick.
	var best: Dictionary = {}   # Vector2i -> [distance, style]
	for cell: Vector2i in _floor_cells:
		var style: int = (_floor_cells[cell] as Vector2i).y
		for dy in range(-3, 3):
			for dx in range(-2, 3):
				var w := Vector2i(cell.x + dx, cell.y + dy)
				if _floor_cells.has(w):
					continue
				var dist: int = absi(dx) + absi(dy) * 2 - (3 if dy < 0 else 0)
				if not best.has(w) or dist < (best[w] as Array)[0]:
					best[w] = [dist, style]
	for w: Vector2i in best:
		_walls.set_cell(w, SOURCE_ID, Vector2i(COL_TOP, (best[w] as Array)[1]))


# --- Helpers -----------------------------------------------------------------

func _count(key: String) -> void:
	_counts[key] = int(_counts.get(key, 0)) + 1


func _inst(path: String, pos_tiles: Vector2, props: Dictionary = {}, parent: Node = null) -> Node2D:
	var node := (load(path) as PackedScene).instantiate() as Node2D
	node.position = pos_tiles * U
	for key: String in props:
		node.set(key, props[key])
	var p: Node = parent if parent != null else _world
	p.add_child(node, true)
	node.owner = _root
	return node


## Furniture. cx = center x, by = bottom (floor point) y, both in tiles. item = optional pickup on its top.
func _prop(kind: String, cx: float, by: float, item: String = "") -> Prop:
	var prop := _inst("res://scenes/world/prop.tscn", Vector2(cx, by), {"kind": kind}) as Prop
	_count(kind)
	if item != "":
		_pickup(item, cx, by, prop.top_height())
	return prop


func _pickup(kind: String, cx: float, by: float, height: float = 5.0) -> void:
	_inst("res://scenes/items/pickup.tscn", Vector2(cx, by), {"kind": kind, "height": height})
	_count("pickup")


func _laser(tx: float, ty: float, angle: float, on: float, off: float, phase: float, length: float = 600.0) -> void:
	_inst("res://scenes/traps/laser_trap.tscn", Vector2(tx, ty), {
		"length": length, "angle_degrees": angle, "on_time": on, "off_time": off, "phase_offset": phase,
	})
	_count("laser")


func _camera(tx: float, ty: float, angle: float, sweep: float = 45.0, phase: float = 0.0, speed: float = 28.0) -> void:
	_inst("res://scenes/traps/security_camera.tscn", Vector2(tx, ty), {
		"center_angle_degrees": angle, "sweep_degrees": sweep, "phase_offset": phase, "sweep_speed": speed,
	})
	_count("camera")


# --- Rooms -------------------------------------------------------------------

func _build_lobby() -> void:
	# Start room: marble, sofas, a counter, two cheap cases. One camera, no lasers.
	for x: float in [37.8, 62.2]:
		_prop("plant", x, 63.2)
		_prop("plant", x, 77.6)
	_prop("sofa", 42.0, 64.0)
	_prop("sofa", 58.0, 64.0)
	_prop("counter", 50.0, 66.0)
	_pickup("coins", 48.8, 66.0, 15.0)
	_pickup("watch", 51.2, 66.0, 15.0)
	_prop("display_case", 44.5, 70.0, "watch")
	_prop("display_case", 55.5, 70.0, "coins")
	_prop("table", 41.0, 73.0, "coins")
	_prop("table", 59.0, 73.0, "ring")
	_camera(50.0, 60.2, 90.0, 40.0)


func _build_sw() -> void:
	# Watch gallery (parquet): watch and ring cases along the north wall, laser lanes across the room.
	var items: Array[String] = ["watch", "ring", "watch", "ring"]
	for i in 4:
		_prop("display_case", 6.5 + i * 4.0, 64.0, items[i])
	_prop("table", 14.0, 73.0, "coins")
	_prop("plant", 4.5, 63.4)
	_prop("plant", 23.0, 63.4)
	_pickup("gold_bar", 6.0, 76.0)
	_pickup("emerald", 22.0, 76.0)
	_laser(3.0, 68.5, 0.0, 1.0, 1.4, 0.0)
	_laser(3.0, 71.5, 0.0, 1.0, 1.4, 1.2)
	_laser(20.5, 61.0, 90.0, 0.8, 1.6, 0.5, 200.0)
	_camera(5.0, 60.2, 45.0, 40.0)


func _build_nw() -> void:
	# Gold vault (steel): safes with gold bars, a vertical laser grid that only lets one lane through.
	for i in 4:
		_prop("safe", 6.5 + i * 4.0, 7.0, "gold_bar")
	_prop("counter", 6.0, 14.0)
	_pickup("gold_bar", 5.2, 14.0, 15.0)
	_pickup("gold_bar", 6.8, 14.0, 15.0)
	_prop("table", 19.5, 14.0, "coins")
	_laser(8.5, 9.0, 90.0, 1.0, 2.0, 0.0, 250.0)
	_laser(12.5, 9.0, 90.0, 1.0, 2.0, 1.0, 250.0)
	_laser(16.5, 9.0, 90.0, 1.0, 2.0, 2.0, 250.0)
	_laser(3.0, 18.0, 0.0, 0.8, 1.6, 0.3)
	_pickup("ruby", 4.5, 19.8)
	_pickup("sapphire", 22.5, 19.8)
	_camera(23.0, 3.2, 135.0, 40.0, 1.0)


func _build_w() -> void:
	# Gem room (checker): ruby / emerald / sapphire cases in two rows, crossing lasers, two cameras.
	var gems: Array[String] = ["ruby", "emerald", "sapphire", "ruby", "emerald", "sapphire", "ruby", "emerald"]
	for i in 4:
		_prop("display_case", 6.5 + i * 4.0, 33.0, gems[i])
		_prop("display_case", 6.5 + i * 4.0, 48.0, gems[i + 4])
	_prop("plant", 4.6, 39.0)
	_prop("plant", 22.4, 39.0)
	_prop("table", 14.0, 42.0, "pearls")
	_laser(3.0, 38.5, 0.0, 1.0, 1.5, 0.0)
	_laser(12.5, 34.0, 90.0, 0.9, 1.8, 0.8, 250.0)
	_camera(4.0, 28.2, 60.0, 40.0)
	_camera(23.0, 28.2, 120.0, 40.0, 1.5)


func _build_n() -> void:
	# Office (carpet): the red door to the diamond hall is at the south, behind the corridor.
	_prop("counter", 50.0, 12.0)
	_pickup("ring", 48.8, 12.0, 15.0)
	_pickup("watch", 51.2, 12.0, 15.0)
	_prop("display_case", 40.5, 7.0, "sapphire")
	_prop("display_case", 59.5, 7.0, "emerald")
	_prop("sofa", 41.0, 19.5)
	_prop("sofa", 59.0, 19.5)
	_prop("plant", 37.8, 5.6)
	_prop("plant", 62.2, 5.6)
	_pickup("coins", 62.0, 15.5)
	_pickup("gold_bar", 38.0, 15.5)
	_laser(44.5, 5.0, 90.0, 1.2, 1.2, 0.0, 300.0)
	_laser(55.5, 5.0, 90.0, 1.2, 1.2, 1.2, 300.0)
	_laser(36.0, 16.5, 0.0, 1.0, 1.6, 0.6)
	_camera(37.8, 3.2, 45.0, 45.0)
	_camera(62.2, 3.2, 135.0, 45.0, 2.0)


func _build_ne() -> void:
	# Ruby salon (red carpet): the RED KEY lies on the pedestal in the middle, in a lattice of lasers.
	var pedestal := _prop("pedestal", 87.0, 12.0)
	_pickup("key_red", 87.0, 12.0, pedestal.top_height() + 3.0)
	for pos: Vector2 in [Vector2(80.5, 7.0), Vector2(93.5, 7.0), Vector2(80.5, 17.0), Vector2(93.5, 17.0)]:
		_prop("display_case", pos.x, pos.y, "ruby")
	_pickup("emerald", 78.0, 19.8)
	_pickup("gold_bar", 96.0, 19.8)
	_laser(76.0, 9.5, 0.0, 1.0, 1.0, 0.0)
	_laser(76.0, 14.5, 0.0, 1.0, 1.0, 1.0)
	_laser(83.5, 4.0, 90.0, 0.8, 1.6, 0.5, 250.0)
	_laser(90.5, 4.0, 90.0, 0.8, 1.6, 1.5, 250.0)
	_camera(87.0, 3.2, 90.0, 55.0, 1.0)


func _build_e() -> void:
	# Pearl lounge (teal): sofas, tables with pearls, emerald cases, two cameras and a laser lane.
	_prop("sofa", 80.0, 31.0)
	_prop("sofa", 94.0, 31.0)
	_prop("table", 80.0, 40.0, "pearls")
	_prop("table", 94.0, 40.0, "pearls")
	for i in 4:
		_prop("display_case", 80.5 + i * 4.0, 49.0, "emerald" if i % 2 == 0 else "sapphire")
	_prop("plant", 78.0, 38.0)
	_prop("plant", 96.0, 38.0)
	_pickup("gold_bar", 87.0, 36.0)
	_laser(86.5, 29.0, 90.0, 0.9, 1.8, 0.0, 300.0)
	_laser(76.0, 44.5, 0.0, 1.0, 1.4, 0.7)
	_camera(78.5, 28.2, 50.0, 40.0)
	_camera(95.5, 28.2, 130.0, 40.0, 1.5)


func _build_se() -> void:
	# Necklace gallery (pink marble): pearls and rings, staggered laser lanes.
	var items: Array[String] = ["pearls", "ring", "pearls", "ring"]
	for i in 4:
		_prop("display_case", 80.5 + i * 4.0, 64.0, items[i])
		_prop("display_case", 80.5 + i * 4.0, 75.0, "ruby" if i % 2 == 0 else "pearls")
	_prop("plant", 78.0, 63.4)
	_prop("plant", 96.0, 63.4)
	_pickup("coins", 87.0, 70.0)
	_laser(76.0, 67.5, 0.0, 1.0, 1.4, 0.0)
	_laser(76.0, 71.5, 0.0, 1.0, 1.4, 1.2)
	_camera(87.0, 60.2, 90.0, 50.0, 0.5)


func _build_hall() -> void:
	# The round diamond hall (the "sphere"): the DIAMOND on a pedestal in the exact middle.
	var pedestal := _prop("pedestal", HALL_CENTER.x, HALL_CENTER.y + 1.0)
	_pickup("diamond", HALL_CENTER.x, HALL_CENTER.y + 1.0, pedestal.top_height() + 4.0)
	# A ring of cases (not at the north, where the door corridor comes in).
	var kinds: Array[String] = ["gold_bar", "ruby", "emerald", "sapphire", "gold_bar", "ruby", "emerald", "sapphire"]
	for i in 8:
		var a: float = deg_to_rad(22.5 + i * 45.0)
		_prop("display_case", HALL_CENTER.x + cos(a) * 7.6, HALL_CENTER.y + 0.5 + sin(a) * 7.6, kinds[i])
	_prop("plant", 43.2, 40.5)
	_prop("plant", 56.8, 40.5)
	# Four lasers from the diagonals aim at the pedestal and take turns: one is always on.
	var target: Vector2 = Vector2(HALL_CENTER.x, HALL_CENTER.y + 0.8)
	var emitters: Array[Vector2] = [Vector2(56.0, 34.0), Vector2(56.0, 46.0), Vector2(44.0, 46.0), Vector2(44.0, 34.0)]
	for i in 4:
		var e: Vector2 = emitters[i]
		var angle: float = rad_to_deg((target - e).angle())
		_laser(e.x, e.y, angle, 1.0, 3.0, i * 1.0, 220.0)
	_camera(47.2, 30.2, 90.0, 55.0, 0.0)
	_camera(52.8, 30.2, 90.0, 55.0, 2.0)
	# The red door: 2 x 3 tiles, bottom-left corner at tile (49, 24).
	var door := _inst("res://scenes/world/interactables/door.tscn", Vector2(49.0, 24.0), {"color_name": "red"})
	door.name = "RedDoor"


func _build_corridors() -> void:
	# A few coins and gold bars in the corridors, as a reward for the cautious.
	_pickup("coins", 30.5, 11.5)
	_pickup("coins", 70.5, 11.5)
	_pickup("gold_bar", 13.5, 24.5)
	_pickup("gold_bar", 86.5, 24.5)
	_pickup("coins", 13.5, 56.5)
	_pickup("ring", 86.5, 56.5)
	_pickup("coins", 30.5, 67.5)
	_pickup("coins", 70.5, 67.5)
	_pickup("ruby", 50.0, 26.0)


func _build_player_and_exit() -> void:
	var exit_zone := _inst("res://scenes/world/interactables/exit_zone.tscn", Vector2(50.0, 78.0))
	exit_zone.name = "Exit"
	var player := _inst("res://scenes/player/player.tscn", Vector2(50.0, 72.5))
	player.name = "Player"


func _build_detective() -> void:
	# He patrols the west side (gem room -> corridor -> watch gallery) until something spots the player.
	var inspector := _inst("res://scenes/inspector/inspector.tscn", Vector2(14.0, 41.0))
	inspector.name = "Inspector"
	var points: Array[Vector2] = [
		Vector2(8.5, 34.5), Vector2(18.5, 45.5), Vector2(13.5, 56.5), Vector2(9.5, 71.5),
		Vector2(18.5, 71.5), Vector2(13.5, 56.5),
	]
	var packed := PackedVector2Array()
	for p: Vector2 in points:
		packed.append(p * U)
	inspector.set("patrol_points", packed)
	_count("inspector")


func _build_camera_and_nav() -> void:
	var player := _world.get_node("Player")
	var cam := Camera2D.new()
	cam.name = "Camera"
	cam.set_script(load("res://scripts/world/game_camera.gd"))
	cam.zoom = Vector2(2.0, 2.0)
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 7.0
	_root.add_child(cam)
	cam.owner = _root
	cam.set("target", player)
	cam.set("bounds_layer", _walls)
	var nav := Node.new()
	nav.name = "NavGrid"
	nav.set_script(load("res://scripts/world/nav_grid.gd"))
	_root.add_child(nav)
	nav.owner = _root
	nav.set("walls", _walls)
	nav.set("floor_layer", _floor)
