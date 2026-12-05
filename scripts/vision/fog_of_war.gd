class_name FogOfWar
extends Node2D
## Fog of war of the viewed character (LocalView): darkens everything outside its line of sight and
## hides the opponent when he cannot be seen. Sits at the world origin.
# TODO(NET-2): check fog and opponent visibility with remote characters (docs/MULTIPLAYER_PLAN.md 6.2).

## Where the "all dark" dummy polygon sits when there is no viewer (px, just outside the map).
const NO_VIEWER_POINT := Vector2(-64.0, -64.0)
## Step when a ray walks through a wall to find its far side (px, 1/8 tile).
const WALL_STEP_PX: float = 8.0

## Color outside sight. The map stays faintly readable.
@export var fog_color: Color = Color(0.03, 0.0, 0.06, 0.9)
## Rays of the visibility polygon.
@export var ray_count: int = 240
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

@onready var _mask: Polygon2D = $Mask


func _ready() -> void:
	_forced_off = "nofog" in OS.get_cmdline_user_args()
	z_index = 100
	_mask.color = fog_color
	_mask.invert_enabled = true
	_mask.invert_border = fog_reach
	_mask.polygon = _dark_polygon()


func _physics_process(_delta: float) -> void:
	var viewer: Character = LocalView.get_view_character()
	var off: bool = _forced_off or not enabled
	_mask.visible = not (off or (reveal_all_when_ended and MatchState.phase == MatchTypes.Phase.ENDED))
	if viewer == null:
		_mask.polygon = _dark_polygon()
		return
	if _mask.visible:
		_mask.color = dark_fog_color if viewer.is_sight_limited() else fog_color
		_mask.polygon = _visibility_polygon(viewer)
	for node: Node in get_tree().get_nodes_in_group("characters"):
		var other := node as Character
		if other != null:
			other.visible = off or other == viewer or Vision.can_see(viewer, other)


func _visibility_polygon(viewer: Character) -> PackedVector2Array:
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var origin: Vector2 = viewer.global_position
	var radius: float = viewer.get_sight_radius()
	var points := PackedVector2Array()
	points.resize(ray_count)
	for i in ray_count:
		var dir := Vector2.from_angle(TAU * float(i) / float(ray_count))
		var query := PhysicsRayQueryParameters2D.create(origin, origin + dir * radius, Vision.WORLD_MASK)
		var hit: Dictionary = space.intersect_ray(query)
		var distance: float = radius
		if not hit.is_empty():
			distance = _wall_exit_distance(space, origin, dir, origin.distance_to(hit["position"]), radius)
		# Never zero: coinciding points would break the polygon.
		points[i] = origin + dir * maxf(distance, 1.0)
	return points


## A ray hit a wall (or closed door) at `hit_distance`: walk on through it and return where it
## comes out on the other side, so the whole wall shows and what is behind it stays dark.
## At least `wall_reveal_px` past the hit, at most `radius`.
func _wall_exit_distance(space: PhysicsDirectSpaceState2D, origin: Vector2, dir: Vector2, hit_distance: float, radius: float) -> float:
	var query := PhysicsPointQueryParameters2D.new()
	query.collision_mask = Vision.WORLD_MASK
	var distance: float = hit_distance + WALL_STEP_PX
	while distance < radius:
		query.position = origin + dir * distance
		if space.intersect_point(query, 1).is_empty():
			break
		distance += WALL_STEP_PX
	return minf(maxf(distance, hit_distance + wall_reveal_px), radius)


## A tiny triangle: the inverted mask is dark everywhere.
func _dark_polygon() -> PackedVector2Array:
	return PackedVector2Array([NO_VIEWER_POINT, NO_VIEWER_POINT + Vector2(0.1, 0.0), NO_VIEWER_POINT + Vector2(0.0, 0.1)])
