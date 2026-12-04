class_name NavGrid
extends Node
## Walking grid for the inspector's pathfinding (owned by area C). One per level, in group "nav_grid".
## It is built ONCE from the Walls and Floor TileMapLayers (a cell is walkable if it has floor and no
## wall) and is a plain AStarGrid2D (cheap, no navmesh). Closed doors are solid until they open.
##
## The inspector asks find_path(from, to) a few times a second; it returns world positions.

## The layer with the walls (cells of any wall tile are solid).
@export var walls: TileMapLayer
## The floor layer (cells without floor are solid: void).
@export var floor_layer: TileMapLayer

var _astar := AStarGrid2D.new()
var _doors: Array[Door] = []


func _ready() -> void:
	add_to_group("nav_grid")
	if walls == null or floor_layer == null:
		push_error("NavGrid needs the walls and floor layers")
		return
	var used: Rect2i = floor_layer.get_used_rect().grow(1)
	_astar.region = used
	_astar.cell_size = Vector2.ONE
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.update()
	for y in range(used.position.y, used.end.y):
		for x in range(used.position.x, used.end.x):
			var cell := Vector2i(x, y)
			var open: bool = floor_layer.get_cell_source_id(cell) != -1 and walls.get_cell_source_id(cell) == -1
			if not open:
				_astar.set_point_solid(cell, true)
	Events.door_opened.connect(_on_door_opened.unbind(1))
	# Doors and props are children of the level: look them up after everything is ready.
	_collect_doors.call_deferred()


func _collect_doors() -> void:
	for node: Node in get_tree().get_nodes_in_group("doors"):
		var door := node as Door
		if door != null:
			_doors.append(door)
	# Furniture blocks the inspector too: the cells under a prop's footprint are solid.
	for node: Node in get_tree().get_nodes_in_group("props"):
		var prop := node as Prop
		if prop == null:
			continue
		var info: Array = Prop.KINDS[prop.kind]
		var half_w: float = float(info[2]) * 0.5
		var depth: float = float(info[3])
		var top_left: Vector2i = world_to_cell(prop.global_position + Vector2(-half_w, -depth))
		var bottom_right: Vector2i = world_to_cell(prop.global_position + Vector2(half_w, -1.0))
		for y in range(top_left.y, bottom_right.y + 1):
			for x in range(top_left.x, bottom_right.x + 1):
				if _astar.is_in_boundsv(Vector2i(x, y)):
					_astar.set_point_solid(Vector2i(x, y), true)
	_refresh_doors()


func _refresh_doors() -> void:
	for door: Door in _doors:
		var rect: Rect2 = Rect2(door.global_position + Vector2(0.0, -door.size_tiles.y * Door.TILE), Vector2(door.size_tiles * Door.TILE))
		var top_left: Vector2i = world_to_cell(rect.position + Vector2(1.0, 1.0))
		var bottom_right: Vector2i = world_to_cell(rect.end - Vector2(1.0, 1.0))
		for y in range(top_left.y, bottom_right.y + 1):
			for x in range(top_left.x, bottom_right.x + 1):
				var cell := Vector2i(x, y)
				if _astar.is_in_boundsv(cell):
					# Opening a door only unblocks cells that had floor.
					var has_floor: bool = floor_layer.get_cell_source_id(cell) != -1
					_astar.set_point_solid(cell, not door.is_open or not has_floor)


func _on_door_opened() -> void:
	_refresh_doors()


## Cell (16 world units) that contains this world position.
func world_to_cell(world: Vector2) -> Vector2i:
	return floor_layer.local_to_map(floor_layer.to_local(world))


## World position of the center of a cell.
func cell_to_world(cell: Vector2i) -> Vector2:
	return floor_layer.to_global(floor_layer.map_to_local(cell))


## True if the world position is on a walkable cell.
func is_walkable(world: Vector2) -> bool:
	var cell: Vector2i = world_to_cell(world)
	return _astar.is_in_boundsv(cell) and not _astar.is_point_solid(cell)


## Path from one world position to another as world positions (cell centers), empty if there is none.
## The first point is the start cell. If a position is inside a wall, the nearest walkable neighbour is used.
func find_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var a: Vector2i = _nearest_open(world_to_cell(from))
	var b: Vector2i = _nearest_open(world_to_cell(to))
	var out := PackedVector2Array()
	if a.x == -9999 or b.x == -9999:
		return out
	for cell: Vector2i in _astar.get_id_path(a, b):
		out.append(cell_to_world(cell))
	return out


func _nearest_open(cell: Vector2i) -> Vector2i:
	if _astar.is_in_boundsv(cell) and not _astar.is_point_solid(cell):
		return cell
	for radius in range(1, 4):
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				var c := cell + Vector2i(dx, dy)
				if _astar.is_in_boundsv(c) and not _astar.is_point_solid(c):
					return c
	return Vector2i(-9999, -9999)
