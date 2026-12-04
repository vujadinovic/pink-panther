class_name TempChaseInspector
extends Inspector
## TEMPORARY CHASE FOR THE LEVEL PROTOTYPES. Delete this (and temp_chase_inspector.tscn)
## when area C's inspector AI exists.
##
## It reuses the inspector stub (looks, catch area -> Events.player_caught,
## current_speed()) and only replaces the movement: walk to the player along a
## tile grid path, or straight at them when nothing is in the way.
## It always knows where the player is.

const WORLD_MASK: int = 1
## The inspector's body circle is this far above his feet.
const BODY_OFFSET := Vector2(0.0, -12.0)
const BODY_RADIUS: float = 20.0
## A waypoint closer than this counts as reached (px).
const WAYPOINT_REACHED: float = 12.0
## Seconds between path updates.
const REPATH_TIME: float = 0.15

## He stands still this long after appearing (time to see him and react).
@export_range(0.0, 3.0, 0.05, "suffix:s") var start_delay: float = 0.4

var _grid: AStarGrid2D
var _floor: TileMapLayer
var _path := PackedVector2Array()
var _delay_left: float = 0.0
var _repath_left: float = 0.0
## Counts down to a grid rebuild after a door opens. Negative = nothing to do.
var _rebuild_left: float = -1.0


## Build the walk grid. Call after adding the inspector to the level, and after
## the door he comes through has opened (it needs a physics frame to clear).
func setup(floor_layer: TileMapLayer) -> void:
	_floor = floor_layer
	_delay_left = start_delay
	activate()
	_build_grid()
	Events.door_opened.connect(_on_door_opened)


func _on_door_opened(_color: StringName) -> void:
	_rebuild_left = 0.1


func _build_grid() -> void:
	var floor_layer: TileMapLayer = _floor
	_grid = AStarGrid2D.new()
	_grid.region = floor_layer.get_used_rect()
	_grid.cell_size = Vector2(floor_layer.tile_set.tile_size)
	_grid.offset = floor_layer.global_position + _grid.cell_size * 0.5
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	var region: Rect2i = _grid.region
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			var cell := Vector2i(x, y)
			var center: Vector2 = floor_layer.to_global(floor_layer.map_to_local(cell))
			var blocked: bool = floor_layer.get_cell_source_id(cell) == -1 or not _is_free(center)
			_grid.set_point_solid(cell, blocked)


func _physics_process(delta: float) -> void:
	velocity = Vector2.ZERO
	if _rebuild_left >= 0.0:
		_rebuild_left -= delta
		if _rebuild_left < 0.0:
			_build_grid()
			_path.clear()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if _grid == null or player == null or GameState.is_game_over:
		return
	if _delay_left > 0.0:
		_delay_left -= delta
		return
	var body: Vector2 = global_position + BODY_OFFSET
	var goal: Vector2 = player.global_position + BODY_OFFSET
	var waypoint: Vector2 = goal
	if not _is_path_clear(body, goal):
		_repath_left -= delta
		if _repath_left <= 0.0 or _path.is_empty():
			_repath(body, goal)
		while _path.size() > 1 and body.distance_to(_path[0]) < WAYPOINT_REACHED:
			_path.remove_at(0)
		if not _path.is_empty():
			waypoint = _path[0]
	else:
		_path.clear()
	velocity = body.direction_to(waypoint) * current_speed()
	move_and_slide()


func _repath(from: Vector2, to: Vector2) -> void:
	_repath_left = REPATH_TIME
	var start: Vector2i = _nearest_open_cell(from)
	var end: Vector2i = _nearest_open_cell(to)
	_path = _grid.get_point_path(start, end, true)
	# The first point is the cell we are standing in: don't walk back to it.
	if _path.size() > 1:
		_path.remove_at(0)


func _nearest_open_cell(point: Vector2) -> Vector2i:
	var cell: Vector2i = _floor.local_to_map(_floor.to_local(point))
	if _is_open(cell):
		return cell
	for offset: Vector2i in _grid_neighbours():
		if _is_open(cell + offset):
			return cell + offset
	return cell.clamp(_grid.region.position, _grid.region.end - Vector2i.ONE)


func _grid_neighbours() -> Array[Vector2i]:
	return [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN,
		Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]


func _is_open(cell: Vector2i) -> bool:
	return _grid.region.has_point(cell) and not _grid.is_point_solid(cell)


func _body_query(at: Vector2) -> PhysicsShapeQueryParameters2D:
	var circle := CircleShape2D.new()
	circle.radius = BODY_RADIUS
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = circle
	query.transform = Transform2D(0.0, at)
	query.collision_mask = WORLD_MASK
	return query


func _is_free(at: Vector2) -> bool:
	return get_world_2d().direct_space_state.intersect_shape(_body_query(at), 1).is_empty()


## True if the body can slide in a straight line from one point to the other.
func _is_path_clear(from: Vector2, to: Vector2) -> bool:
	var query: PhysicsShapeQueryParameters2D = _body_query(from)
	query.motion = to - from
	return get_world_2d().direct_space_state.cast_motion(query)[0] >= 1.0
