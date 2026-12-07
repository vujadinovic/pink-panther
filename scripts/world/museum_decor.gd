class_name MuseumDecor
extends Node2D
## Fills the map with museum decoration when it enters the tree: paintings and sconces on the
## wall faces, console tables and floor lamps where a room is deep enough, busts on pedestals
## along the side walls of big rooms. Decoration has no collision and no gameplay effect.
## Placement depends only on the map's cells, so every peer builds the same decoration.
## Lives at Map/World/Decor (y-sorted), added by tools/build_map.gd.
## Pieces whose base has the same y share one DecorItem (one node and one draw call per row,
## the pieces in the order they were placed; see DecorItem).

## Tile size in px (1 tile = 64 px).
const TILE: int = 64

## Build the decoration in _ready().
@export var enabled: bool = true
## Target space between two paintings on a long wall, in tiles.
@export var painting_spacing_tiles: float = 4.0
## Floor depth (tiles of floor straight out from the wall) a table or lamp needs.
## 2-tile corridors stay clear; rooms get furniture.
@export var furniture_min_depth_tiles: int = 3
## No floor furniture this close to a door, exit, spawn, diamond or hazard, in tiles.
@export var keep_clear_tiles: float = 1.6
## No wall decoration this close to a hazard (camera, laser), in tiles.
@export var wall_keep_clear_tiles: float = 1.0
## About one side-wall spot in this many gets a bust on a pedestal.
@export var pedestal_rarity: int = 9
## Map theme: the same places get that theme's props (ThemeArt). Empty = the museum look.
## Set by tools/maps/import_map.gd from the map file's `theme:` header.
@export var theme: StringName = &""
## Themes only: about one open floor cell in this many gets a flat floor decal (a rug, snow, an oil
## stain, petals ...), all in one DecorItem under Map/FloorDecals. 0 = none.
@export var floor_decal_rarity: int = 23

## False gives every piece its own DecorItem (the old way; tests compare both).
static var merge_rows: bool = true

var _walls: TileMapLayer
var _floor: TileMapLayer
var _keep_out_rects: Array[Rect2] = []
var _keep_out_points: Array[Vector2] = []
var _hazard_segments: Array[PackedVector2Array] = []
var _furniture_spots: Array[Vector2] = []
# Base y (px) -> the DecorItem that draws that row.
var _rows: Dictionary = {}


func _ready() -> void:
	y_sort_enabled = true
	if enabled:
		build()


## Removes the old decoration and places it again.
func build() -> void:
	for child: Node in get_children():
		child.free()
	_rows.clear()
	_walls = get_parent().get_node_or_null("Walls") as TileMapLayer
	if _walls == null:
		return
	_floor = _walls.get("floor_layer") as TileMapLayer
	if _floor == null:
		return
	_collect_keep_outs()
	_furniture_spots.clear()
	for run: Array[Vector2i] in _face_runs():
		_decorate_run(run)
	_decorate_side_walls()
	if theme != &"" and floor_decal_rarity > 0:
		_decorate_floor()


func _is_wall(cell: Vector2i) -> bool:
	return _walls.get_cell_source_id(cell) != -1


func _is_floor(cell: Vector2i) -> bool:
	return _floor.get_cell_source_id(cell) != -1 and not _is_wall(cell)


## A small stable hash of a cell, so the choices are the same on every computer.
func _hash(cell: Vector2i, salt: int = 0) -> int:
	var h: int = cell.x * 73856093 ^ cell.y * 19349663 ^ salt * 83492791
	h = (h ^ (h >> 13)) * 1274126177
	return absi(h ^ (h >> 16))


func _collect_keep_outs() -> void:
	_keep_out_rects.clear()
	_keep_out_points.clear()
	_hazard_segments.clear()
	var map: Node = get_parent().get_parent()
	for door: Node in get_parent().get_node("Doors").get_children():
		var size: Vector2i = door.get("size_tiles")
		var pos: Vector2 = (door as Node2D).position
		_keep_out_rects.append(Rect2(pos - Vector2(0, size.y * TILE), Vector2(size) * TILE))
	var exits: Node = map.get_node_or_null("FloorDecals/Exits")
	if exits != null:
		for exit: Node in exits.get_children():
			var size: Vector2i = exit.get("size_tiles")
			var pos: Vector2 = (exit as Node2D).position
			_keep_out_rects.append(Rect2(pos - Vector2(0, size.y * TILE), Vector2(size) * TILE))
	var diamond: Node2D = get_parent().get_node_or_null("Diamond") as Node2D
	if diamond != null:
		_keep_out_points.append(diamond.position)
	var spawns: Node = map.get_node_or_null("Spawns")
	if spawns != null:
		for spawn: Node in spawns.get_children():
			_keep_out_points.append((spawn as Node2D).position)
	var hazards: Node = get_parent().get_node_or_null("Hazards")
	if hazards != null:
		for hazard: Node in hazards.get_children():
			var from: Vector2 = (hazard as Node2D).position
			var to: Vector2 = from
			if hazard is LaserBarrier:
				var angle: float = deg_to_rad(float(hazard.get("angle_degrees")))
				to = from + Vector2.from_angle(angle) * float(hazard.get("length"))
			_hazard_segments.append(PackedVector2Array([from, to]))


func _near_hazard(point: Vector2, distance_tiles: float) -> bool:
	for segment: PackedVector2Array in _hazard_segments:
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(point, segment[0], segment[1])
		if closest.distance_to(point) < distance_tiles * TILE:
			return true
	return false


## True when floor furniture may stand at this point.
func _furniture_allowed(point: Vector2) -> bool:
	var margin: float = keep_clear_tiles * TILE
	for rect: Rect2 in _keep_out_rects:
		if rect.grow(margin).has_point(point):
			return false
	for keep: Vector2 in _keep_out_points:
		if keep.distance_to(point) < margin:
			return false
	for spot: Vector2 in _furniture_spots:
		if spot.distance_to(point) < 1.5 * TILE:
			return false
	return not _near_hazard(point, keep_clear_tiles)


## Wall faces (a wall cell with floor right below it), as horizontal runs, left to right.
func _face_runs() -> Array[Array]:
	var faces: Dictionary = {}
	for cell: Vector2i in _walls.get_used_cells():
		if _is_floor(cell + Vector2i.DOWN):
			faces[cell] = true
	var cells: Array = faces.keys()
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var runs: Array[Array] = []
	for cell: Vector2i in cells:
		if faces.has(cell + Vector2i.LEFT):
			continue
		var run: Array[Vector2i] = []
		var at: Vector2i = cell
		while faces.has(at):
			run.append(at)
			at += Vector2i.RIGHT
		runs.append(run)
	return runs


## How many floor cells go straight down from under this face cell (up to `limit`).
func _depth_below(face: Vector2i, limit: int) -> int:
	var depth: int = 0
	while depth < limit and _is_floor(face + Vector2i(0, depth + 1)):
		depth += 1
	return depth


func _decorate_run(run: Array[Vector2i]) -> void:
	var length: int = run.size()
	var first: Vector2i = run[0]
	var left_x: float = float(first.x * TILE)
	var face_bottom: float = float((first.y + 1) * TILE)
	if length == 1:
		var center := Vector2(left_x + TILE / 2.0, face_bottom)
		if _near_hazard(center + Vector2(0, TILE / 2.0), wall_keep_clear_tiles):
			return
		if _hash(first, 1) % 2 == 0:
			_add(DecorItem.Kind.SCONCE, center, 0.0, 0)
		else:
			_add(DecorItem.Kind.PAINTING, center, 30.0, _hash(first, 2))
		return
	var count: int = maxi(1, roundi(float(length) / painting_spacing_tiles))
	var slot: float = float(length) / float(count)
	# Where two slots meet, one sconce is enough: true when the slot before put one at its right end.
	var previous_right: bool = false
	for i in count:
		var center_tiles: float = slot * (float(i) + 0.5)
		var center := Vector2(left_x + center_tiles * TILE, face_bottom)
		var cell := Vector2i(first.x + int(center_tiles), first.y)
		var painting_tiles: float = clampf(slot - 1.4, 0.75, 2.2)
		var left_taken: bool = previous_right
		previous_right = false
		if _near_hazard(center + Vector2(0, TILE / 2.0), wall_keep_clear_tiles):
			continue
		_add(DecorItem.Kind.PAINTING, center, painting_tiles * TILE, _hash(cell, 3))
		var sconce_offset: float = (painting_tiles / 2.0 + 0.4) * TILE
		if slot - painting_tiles >= 1.2:
			for side: float in [-1.0, 1.0]:
				if side < 0.0 and left_taken:
					continue
				var at: Vector2 = center + Vector2(side * sconce_offset, 0)
				if not _near_hazard(at + Vector2(0, TILE / 2.0), wall_keep_clear_tiles):
					_add(DecorItem.Kind.SCONCE, at, 0.0, 0)
					previous_right = side > 0.0
		_try_furniture_under(center, painting_tiles, cell)


## A console table under the painting, if the room is deep enough there.
func _try_furniture_under(center: Vector2, painting_tiles: float, cell: Vector2i) -> void:
	var span: int = maxi(1, ceili(painting_tiles))
	var start_x: int = int(floor(center.x / TILE - painting_tiles / 2.0))
	for x in range(start_x, start_x + span):
		if _depth_below(Vector2i(x, cell.y), furniture_min_depth_tiles) < furniture_min_depth_tiles:
			return
	var feet: Vector2 = center + Vector2(0, 36.0)
	if not _furniture_allowed(feet + Vector2(0, TILE / 2.0)):
		return
	var table_width: float = clampf(painting_tiles * TILE * 0.9, 44.0, 96.0)
	_add(DecorItem.Kind.TABLE, feet, table_width, _hash(cell, 4))
	_furniture_spots.append(feet)


## Busts on pedestals and floor lamps along the side walls of big rooms.
func _decorate_side_walls() -> void:
	for cell: Vector2i in _floor.get_used_cells():
		if not _is_floor(cell) or _hash(cell, 5) % maxi(1, pedestal_rarity) != 0:
			continue
		for side: int in [-1, 1]:
			if not _is_wall(cell + Vector2i(side, 0)):
				continue
			# Room around it: floor out from the wall, above and below (not a corridor or a corner).
			var open: bool = true
			for step in range(1, furniture_min_depth_tiles + 1):
				if not _is_floor(cell + Vector2i(-side * step, 0)):
					open = false
			for dy: int in [-1, 1]:
				if not _is_floor(cell + Vector2i(0, dy)) or not _is_floor(cell + Vector2i(-side, dy)):
					open = false
			if not open:
				continue
			var feet := Vector2((cell.x + 0.5 - side * 0.12) * TILE, (cell.y + 0.75) * TILE)
			if not _furniture_allowed(feet):
				continue
			var kind: DecorItem.Kind = DecorItem.Kind.PEDESTAL if _hash(cell, 6) % 3 != 0 else DecorItem.Kind.FLOOR_LAMP
			_add(kind, feet, 0.0, 0)
			_furniture_spots.append(feet)


func _add(kind: DecorItem.Kind, at: Vector2, item_width: float, variant: int) -> void:
	var spot: Vector2 = at.round()
	if merge_rows and _rows.has(spot.y):
		var row: DecorItem = _rows[spot.y]
		row.add_part(kind, item_width, variant, spot - row.position)
		return
	var item := DecorItem.new()
	item.theme = theme
	item.position = spot
	item.setup(kind, item_width, variant)
	add_child(item)
	_rows[spot.y] = item


## Flat theme decals on open floor (5x5 cells of floor around them), away from doors, exits, spawns,
## the diamond, hazards and furniture. One DecorItem for the whole map, under Map/FloorDecals (below
## the characters and the fog), so it costs one draw call.
func _decorate_floor() -> void:
	var decals: Node = get_parent().get_parent().get_node_or_null("FloorDecals")
	if decals == null:
		return
	var old: Node = decals.get_node_or_null("ThemeFloorDecor")
	if old != null:
		old.free()
	var item := DecorItem.new()
	item.name = "ThemeFloorDecor"
	item.theme = theme
	var cells: Array[Vector2i] = _floor.get_used_cells()
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	for cell: Vector2i in cells:
		if _hash(cell, 7) % floor_decal_rarity != 0 or not _open_around(cell, 2):
			continue
		var at: Vector2 = (Vector2(cell) + Vector2(0.5, 0.5)) * TILE
		if not _furniture_allowed(at):
			continue
		item.add_part(DecorItem.Kind.FLOOR_DECAL, 0.0, _hash(cell, 8), at)
		_furniture_spots.append(at)
	if item.get_part_count() == 0:
		item.free()
		return
	decals.add_child(item)
	decals.move_child(item, 0)


## True when every cell within `radius` (a square) is floor.
func _open_around(cell: Vector2i, radius: int) -> bool:
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			if not _is_floor(cell + Vector2i(dx, dy)):
				return false
	return true
