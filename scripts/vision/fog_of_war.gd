class_name FogOfWar
extends Node2D
## Fog of war of the viewed character (LocalView): darkens everything outside its line of sight and
## hides the opponent when he cannot be seen. Sits at the world origin.
# TODO(NET-2): check fog and opponent visibility with remote characters (docs/MULTIPLAYER_PLAN.md 6.2).

## Where the "all dark" dummy polygon sits when there is no viewer (px, just outside the map).
const NO_VIEWER_POINT := Vector2(-64.0, -64.0)
## Step when a ray walks through a wall to find its far side (px, 1/8 tile).
const WALL_STEP_PX: float = 8.0
## Coarse step while walking through solid walls before refining to WALL_STEP_PX (must stay < 1 tile).
const WALL_COARSE_STEP_PX: float = 24.0
## Points closer than this to a tile edge are not answered from the wall grid (px).
const GRID_EDGE_PX: float = 0.05

## Color outside sight. The map stays faintly readable.
@export var fog_color: Color = Color(0.03, 0.0, 0.06, 0.9)
## Rays of the visibility polygon.
@export var ray_count: int = 160
## A ray that hits a wall goes on through it to its far side; at least this far (px, under one tile).
@export var wall_reveal_px: float = 56.0
## Fog color while the viewer's sight is limited by an effect (Clouseau's blackout): almost black.
@export var dark_fog_color: Color = Color(0.0, 0.0, 0.02, 0.985)
## How far the darkness reaches around the sight polygon (px). Covers the whole map, also while
## the camera pans after a view switch.
@export var fog_reach: float = 8000.0
## False shows everything (also with: godot -- nofog).
@export var enabled: bool = true
## Lift the fog when the match is over.
@export var reveal_all_when_ended: bool = true

var _forced_off: bool = false
var _ray_dirs := PackedVector2Array()
var _points := PackedVector2Array()
var _ray_query: PhysicsRayQueryParameters2D
var _point_query: PhysicsPointQueryParameters2D
var _last_origin := Vector2(INF, INF)
var _last_radius: float = -1.0
var _last_doors_sig: int = -1
var _dirty_frames: int = 1
var _has_dark_polygon: bool = false
## Wall lookup grid (one byte per tile: 0 floor, 1 wall, 2 near a door = ask the physics). It only
## answers where the answer is certain, so the polygon is the same as with physics queries alone.
## False = always ask the physics (tests compare both).
var use_cell_grid: bool = true
var _grid_walls: WallsLayer = null
var _grid_origin := Vector2.ZERO
var _grid_w: int = 0
var _grid_h: int = 0
var _grid := PackedByteArray()

@onready var _mask: Polygon2D = $Mask


func _ready() -> void:
	_forced_off = "nofog" in OS.get_cmdline_user_args()
	z_index = 100
	_mask.color = fog_color
	_mask.invert_enabled = true
	_mask.invert_border = fog_reach
	_mask.polygon = _dark_polygon()
	_has_dark_polygon = true
	_ray_query = PhysicsRayQueryParameters2D.new()
	_ray_query.collision_mask = Vision.WORLD_MASK
	_point_query = PhysicsPointQueryParameters2D.new()
	_point_query.collision_mask = Vision.WORLD_MASK
	_rebuild_ray_dirs()


func _physics_process(_delta: float) -> void:
	var viewer: Character = LocalView.get_view_character()
	var off: bool = _forced_off or not enabled
	_mask.visible = not (off or (reveal_all_when_ended and MatchState.phase == MatchTypes.Phase.ENDED))
	if viewer == null:
		if not _has_dark_polygon:
			_mask.polygon = _dark_polygon()
			_has_dark_polygon = true
			_last_origin = Vector2(INF, INF)
		return
	if _mask.visible:
		_mask.color = dark_fog_color if viewer.is_sight_limited() else fog_color
		var origin: Vector2 = viewer.global_position
		var radius: float = viewer.get_sight_radius()
		var doors_sig: int = _doors_signature()
		if doors_sig != _last_doors_sig:
			_last_doors_sig = doors_sig
			# Door collision bodies toggle with set_deferred, so refresh this frame and the next.
			_dirty_frames = maxi(_dirty_frames, 2)
		var needs_update: bool = _dirty_frames > 0 \
			or _ray_dirs.size() != ray_count \
			or _has_dark_polygon \
			or origin.distance_squared_to(_last_origin) > 0.25 \
			or not is_equal_approx(radius, _last_radius)
		if needs_update:
			_mask.polygon = _visibility_polygon(viewer)
			_last_origin = origin
			_last_radius = radius
			_has_dark_polygon = false
			_dirty_frames = maxi(_dirty_frames - 1, 0)
	for node: Node in get_tree().get_nodes_in_group("characters"):
		var other := node as Character
		if other != null:
			other.visible = off or other == viewer or Vision.can_see(viewer, other)


func _rebuild_ray_dirs() -> void:
	_ray_dirs.resize(ray_count)
	_points.resize(ray_count)
	var step: float = TAU / float(maxi(ray_count, 1))
	for i in ray_count:
		_ray_dirs[i] = Vector2.from_angle(step * float(i))


func _doors_signature() -> int:
	var match_node := MatchState.get_match() as Match
	if match_node == null:
		return 0
	var doors_root: Node = match_node.get_map().get_node_or_null("World/Doors")
	if doors_root == null:
		return 0
	var sig: int = 0
	for child: Node in doors_root.get_children():
		var door := child as Door
		if door != null:
			sig = (sig << 1) | (1 if door.is_open else 0)
	return sig


func _visibility_polygon(viewer: Character) -> PackedVector2Array:
	if _ray_dirs.size() != ray_count:
		_rebuild_ray_dirs()
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var origin: Vector2 = viewer.global_position
	var radius: float = viewer.get_sight_radius()
	_ensure_grid()
	_ray_query.from = origin
	for i in ray_count:
		var dir: Vector2 = _ray_dirs[i]
		_ray_query.to = origin + dir * radius
		var hit: Dictionary = space.intersect_ray(_ray_query)
		var distance: float = radius
		if not hit.is_empty():
			distance = _wall_exit_distance(space, origin, dir, origin.distance_to(hit["position"]), radius)
		# Never zero: coinciding points would break the polygon.
		_points[i] = origin + dir * maxf(distance, 1.0)
	return _points


## A ray hit a wall (or closed door) at `hit_distance`: walk on through it and return where it
## comes out on the other side, so the whole wall shows and what is behind it stays dark.
## At least `wall_reveal_px` past the hit, at most `radius`.
func _wall_exit_distance(space: PhysicsDirectSpaceState2D, origin: Vector2, dir: Vector2, hit_distance: float, radius: float) -> float:
	var min_reveal: float = hit_distance + wall_reveal_px
	var distance: float = hit_distance + WALL_COARSE_STEP_PX
	while distance < radius:
		if not _is_solid(space, origin + dir * distance):
			break
		distance += WALL_COARSE_STEP_PX
	# Refine the exit edge to WALL_STEP_PX precision only if it lies past min_reveal.
	if distance > min_reveal and distance < radius:
		var back: float = distance - WALL_STEP_PX
		var stop: float = maxf(distance - WALL_COARSE_STEP_PX, min_reveal)
		while back > stop:
			if _is_solid(space, origin + dir * back):
				break
			distance = back
			back -= WALL_STEP_PX
	return minf(maxf(distance, min_reveal), radius)


## A tiny triangle: the inverted mask is dark everywhere.
func _dark_polygon() -> PackedVector2Array:
	return PackedVector2Array([NO_VIEWER_POINT, NO_VIEWER_POINT + Vector2(0.1, 0.0), NO_VIEWER_POINT + Vector2(0.0, 0.1)])


## True if a wall or closed door covers `pos` (same answer as a physics point query).
func _is_solid(space: PhysicsDirectSpaceState2D, pos: Vector2) -> bool:
	if _grid_w > 0:
		var local: Vector2 = pos - _grid_origin
		var cell_x: int = floori(local.x / Map.TILE)
		var cell_y: int = floori(local.y / Map.TILE)
		if cell_x >= 0 and cell_x < _grid_w and cell_y >= 0 and cell_y < _grid_h:
			var in_x: float = local.x - float(cell_x * Map.TILE)
			var in_y: float = local.y - float(cell_y * Map.TILE)
			# Close to a tile edge the physics decides (a point exactly on the edge).
			if in_x > GRID_EDGE_PX and in_x < Map.TILE - GRID_EDGE_PX and in_y > GRID_EDGE_PX and in_y < Map.TILE - GRID_EDGE_PX:
				var state: int = _grid[cell_y * _grid_w + cell_x]
				if state != 2:
					return state == 1
	_point_query.position = pos
	return not space.intersect_point(_point_query, 1).is_empty()


## Builds the wall grid of the current map (again if the map changed).
func _ensure_grid() -> void:
	var match_node := MatchState.get_match() as Match
	if match_node == null or not use_cell_grid:
		_grid_w = 0
		_grid_walls = null
		return
	var map: Map = match_node.get_map()
	var walls: WallsLayer = map.get_walls() if map != null else null
	if walls == _grid_walls:
		return
	_grid_walls = walls
	_grid_w = 0
	if walls == null:
		return
	var xform: Transform2D = walls.global_transform
	if not (is_equal_approx(xform.x.x, 1.0) and is_equal_approx(xform.y.y, 1.0) and is_zero_approx(xform.x.y) and is_zero_approx(xform.y.x)):
		return
	var used: Rect2i = walls.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0 or walls.tile_set == null or walls.tile_set.tile_size != Vector2i(Map.TILE, Map.TILE):
		return
	_grid_origin = xform.origin + Vector2(used.position * Map.TILE)
	var width: int = used.size.x
	var height: int = used.size.y
	var grid := PackedByteArray()
	grid.resize(width * height)
	for cell: Vector2i in walls.get_used_cells():
		if walls.get_cell_source_id(cell) == -1:
			continue
		var tile: TileData = walls.get_cell_tile_data(cell)
		if tile == null or tile.get_collision_polygons_count(0) != 1:
			return
		var rel: Vector2i = cell - used.position
		grid[rel.y * width + rel.x] = 1
	# Cells touched by a door (open or closed): the physics decides there.
	var doors_root: Node = map.get_node_or_null("World/Doors")
	if doors_root != null:
		for child: Node in doors_root.get_children():
			var door := child as Door
			if door == null:
				continue
			var rect: Rect2 = Rect2(door.global_position + door.get_rect().position, door.get_rect().size).grow(2.0)
			var from_cell := Vector2i(((rect.position - _grid_origin) / float(Map.TILE)).floor())
			var to_cell := Vector2i(((rect.end - _grid_origin) / float(Map.TILE)).floor())
			for cy in range(maxi(from_cell.y, 0), mini(to_cell.y, height - 1) + 1):
				for cx in range(maxi(from_cell.x, 0), mini(to_cell.x, width - 1) + 1):
					grid[cy * width + cx] = 2
	_grid = grid
	_grid_w = width
	_grid_h = height
