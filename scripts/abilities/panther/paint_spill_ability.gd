class_name PaintSpillAbility
extends Ability
## Panther, slot 2 (key O): spills pink paint on the floor in a triangle that widens from the
## Panther's feet in the direction he faces. Clouseau slips on it and falls (stunned).
## The puddle is a world object (paint_puddle.tscn); the authority judges who steps in it.

const PUDDLE_SCENE: String = "res://scenes/abilities/panther/paint_puddle.tscn"
## Rays across the triangle when clipping it against walls and closed doors.
const CLIP_RAYS: int = 32
## Physics layer 1 (`world`): walls and closed doors.
const WORLD_MASK: int = 1
## Effect id put on Clouseau while he lies in the paint.
const SLIP_EFFECT: StringName = &"paint_slip"
## How far the falling Clouseau tilts (radians, about 80 degrees).
const FALL_TILT: float = 1.4
## Seconds the fall / get-up tilt takes.
const FALL_TURN_TIME: float = 0.12

## Length of the triangle as a part of the Panther's sight radius (0.5 = half the fog = 4 tiles now).
@export_range(0.1, 1.0) var range_fraction: float = 0.5
## Width of the triangle at its far end, in tiles (3 tiles = 192 px).
@export var end_width_tiles: float = 3.0
## Width of the triangle at the Panther's feet, in tiles (0.5 tile = 32 px).
@export var start_width_tiles: float = 0.5
## Seconds the paint stays on the floor.
@export var puddle_lifetime: float = 8.0
## Seconds Clouseau lies on the floor (cannot move, roll or use abilities).
@export var stun_time: float = 1.5

var _clouseau_visual: Node2D = null
var _stars_time: float = 0.0
## The stars over the fallen Clouseau. top_level so they do not follow the Panther.
var _stars: Node2D = null


func _init() -> void:
	ability_id = &"paint_spill"
	display_name = "Paint Spill"
	description = "Spills paint in a triangle in front of you. Clouseau slips on it and falls for 1.5 s."
	cooldown = 7.5
	hud_color = Color("ff4fa8")


func _ready() -> void:
	_stars = Node2D.new()
	_stars.name = "SlipStars"
	_stars.top_level = true
	_stars.z_index = 50
	_stars.draw.connect(_draw_stars)
	add_child(_stars)
	MatchState.effect_started.connect(_on_effect_started)
	MatchState.effect_ended.connect(_on_effect_ended)


func _exit_tree() -> void:
	_set_clouseau_tilt(0.0)


func _process(delta: float) -> void:
	_stars_time += delta
	var clouseau: Character = Character.find(get_tree(), Roles.CLOUSEAU)
	var fallen: bool = clouseau != null and MatchState.has_effect(Roles.CLOUSEAU, SLIP_EFFECT)
	_stars.visible = fallen and clouseau.is_visible_in_tree()
	if _stars.visible:
		_stars.global_position = clouseau.global_position
		_stars.queue_redraw()


func _activate() -> void:
	var dir: Vector2 = character.get_move_input().normalized()
	if dir == Vector2.ZERO:
		dir = character.facing.normalized()
	var points: PackedVector2Array = _build_triangle(character.global_position, dir)
	spawn_world_object(PUDDLE_SCENE, character.global_position, {
		"points": points,
		"lifetime": puddle_lifetime,
		"stun_time": stun_time,
		"effect_id": SLIP_EFFECT,
		"color": hud_color,
		"dir": dir,
	})


## The shape in coordinates relative to `origin`, cut short where walls or closed doors are.
## A triangle from the feet whose far end is an arc of the circle of radius `length` around the
## feet (a slice of a circle), so every point of the end is exactly `length` away.
func _build_triangle(origin: Vector2, dir: Vector2) -> PackedVector2Array:
	var length: float = character.get_vision_radius() * range_fraction
	var side: Vector2 = dir.orthogonal()
	var half_start: float = start_width_tiles * Character.TILE * 0.5
	var half_end: float = minf(end_width_tiles * Character.TILE * 0.5, length)
	# Half the angle of the arc: its two ends are `end_width_tiles` apart.
	var half_angle: float = asin(half_end / length)
	var space: PhysicsDirectSpaceState2D = character.get_world_2d().direct_space_state
	var far_edge := PackedVector2Array()
	# The near corners are clipped too: with his feet 4 px from a wall beside him a corner (16 px to the side)
	# lies inside the wall, and a ray that starts inside a wall does not hit it (the paint leaked into the wall).
	var near_a: Vector2 = _clip_near(space, origin, side * -half_start)
	var near_b: Vector2 = _clip_near(space, origin, side * half_start)
	for i in CLIP_RAYS + 1:
		var t: float = float(i) / float(CLIP_RAYS)
		var near_point: Vector2 = near_a.lerp(near_b, t)
		# orthogonal() is dir turned by -90 degrees, so the -side corner is at +half_angle.
		var far_point: Vector2 = dir.rotated(lerpf(half_angle, -half_angle, t)) * length
		var query := PhysicsRayQueryParameters2D.create(origin + near_point, origin + far_point, WORLD_MASK)
		var hit: Dictionary = space.intersect_ray(query)
		far_edge.append((hit["position"] as Vector2) - origin if not hit.is_empty() else far_point)
	# Near -side corner, the far edge from -side to +side, near +side corner: a simple polygon.
	var points := PackedVector2Array()
	points.append(near_a)
	points.append_array(far_edge)
	points.append(near_b)
	return points


## A near corner (relative to `origin`), pulled back toward the feet if a wall is in between.
func _clip_near(space: PhysicsDirectSpaceState2D, origin: Vector2, corner: Vector2) -> Vector2:
	var query := PhysicsRayQueryParameters2D.create(origin, origin + corner, WORLD_MASK)
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return corner
	return ((hit["position"] as Vector2) - origin) * 0.9


func _on_effect_started(target_role: StringName, effect_id: StringName, _duration: float, _params: Dictionary) -> void:
	if target_role != Roles.CLOUSEAU or effect_id != SLIP_EFFECT:
		return
	var clouseau: Character = Character.find(get_tree(), Roles.CLOUSEAU)
	if clouseau == null:
		return
	_clouseau_visual = clouseau.get_visual()
	_clouseau_visual.call("flash")
	# Fall toward the side he faces (left or right), like slipping forward.
	_set_clouseau_tilt(FALL_TILT if clouseau.facing.x >= 0.0 else -FALL_TILT)


func _on_effect_ended(target_role: StringName, effect_id: StringName) -> void:
	if target_role == Roles.CLOUSEAU and effect_id == SLIP_EFFECT:
		_set_clouseau_tilt(0.0)


## Visual only, on every peer: tilts Clouseau's sprite so he lies on the floor. Not synced:
## every peer gets the effect from MatchState and tilts on its own.
func _set_clouseau_tilt(angle: float) -> void:
	if _clouseau_visual == null or not is_instance_valid(_clouseau_visual):
		return
	if not _clouseau_visual.is_inside_tree():
		_clouseau_visual.rotation = angle
		return
	var tween: Tween = _clouseau_visual.create_tween()
	tween.tween_property(_clouseau_visual, "rotation", angle, FALL_TURN_TIME)


func _draw_stars() -> void:
	var center := Vector2(0.0, -56.0)
	for i in 3:
		var angle: float = _stars_time * 4.0 + TAU * float(i) / 3.0
		var pos: Vector2 = center + Vector2(cos(angle) * 30.0, sin(angle) * 9.0)
		_draw_star(pos, 9.0, Color("ffe14d"))


func _draw_star(pos: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 10:
		var r: float = radius if i % 2 == 0 else radius * 0.45
		var angle: float = -PI / 2.0 + TAU * float(i) / 10.0
		points.append(pos + Vector2(cos(angle), sin(angle)) * r)
	_stars.draw_colored_polygon(points, color)
	var outline := points.duplicate()
	outline.append(points[0])
	_stars.draw_polyline(outline, Color("3a2a10"), 2.0)
