class_name SecurityCamera
extends Node2D
## A camera on the wall that sweeps a cone. If the Panther stands in the cone (and no wall is between),
## he is revealed to Clouseau through the fog for a few seconds. Only the authority judges it.
## Origin = the camera's base on the floor. The sweep angle comes from MatchState.match_time, so all
## peers show the same direction.

const BODY_COLOR := Color("4a4f63")
const OUTLINE_COLOR := Color("1b1020")
const WORLD_MASK: int = 1

## Middle direction of the sweep: 0 = right, 90 = down, -90 = up, 180 = left.
@export var facing_degrees: float = 90.0
## How far the camera swings to each side of `facing_degrees`.
@export var sweep_degrees: float = 40.0
## Seconds for one full left-right-left sweep.
@export var sweep_period: float = 7.0
## Half of the cone's opening angle.
@export var cone_half_angle: float = 18.0
## How far it sees (px). 576 = 9 tiles.
@export var cone_range: float = 576.0
## Shifts the sweep so two cameras do not look the same way at the same time.
@export var phase_offset: float = 0.0
## Seconds the Panther stays revealed after being seen.
@export var reveal_time: float = 3.0
## Seconds Clouseau sees an arrow pointing toward the Panther after a camera saw him (CameraTrackArrow).
@export var track_time: float = 5.0

var _angle: float = 0.0
var _seeing: bool = false


func _ready() -> void:
	CameraTrackArrow.ensure_in(get_tree().get_first_node_in_group(&"match"))


func _physics_process(_delta: float) -> void:
	var t: float = (MatchState.match_time + phase_offset) / sweep_period * TAU
	_angle = facing_degrees + sin(t) * sweep_degrees
	var seeing: bool = false
	if MatchState.is_authority and MatchState.is_playing():
		var panther: Character = Character.find(get_tree(), Roles.PANTHER)
		if panther != null:
			seeing = _can_see(panther.global_position)
			if seeing:
				MatchState.request_effect(Roles.PANTHER, &"camera_reveal", reveal_time, {MatchTypes.PARAM_REVEALED: true})
				MatchState.request_effect(Roles.PANTHER, CameraTrackArrow.TRACK_EFFECT, track_time)
	if seeing != _seeing:
		_seeing = seeing
	queue_redraw()


func _can_see(target: Vector2) -> bool:
	var to_target: Vector2 = target - global_position
	if to_target.length() > cone_range or to_target.length() < 8.0:
		return false
	var diff: float = absf(angle_difference(deg_to_rad(_angle), to_target.angle()))
	if diff > deg_to_rad(cone_half_angle):
		return false
	# A wall or a closed door between camera and target blocks the view (ray along the floor line).
	var query := PhysicsRayQueryParameters2D.create(global_position + to_target.normalized() * 12.0, target, WORLD_MASK)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _draw() -> void:
	var dir: Vector2 = Vector2.RIGHT.rotated(deg_to_rad(_angle))
	var half: float = deg_to_rad(cone_half_angle)
	var color: Color = Color(1.0, 0.25, 0.3, 0.30) if _seeing else Color(1.0, 0.9, 0.4, 0.14)
	var points := PackedVector2Array([Vector2.ZERO])
	for i in 9:
		points.append(dir.rotated(lerpf(-half, half, i / 8.0)) * cone_range)
	draw_colored_polygon(points, color)
	# The camera itself: a small box with a lens pointing along the beam.
	draw_rect(Rect2(-10.0, -30.0, 20.0, 18.0), BODY_COLOR)
	draw_rect(Rect2(-10.0, -30.0, 20.0, 18.0), OUTLINE_COLOR, false, 2.0)
	draw_line(Vector2(0.0, -21.0), Vector2(0.0, -21.0) + dir * 16.0, Color("ff4a5a") if _seeing else Color("ffd84a"), 4.0)
