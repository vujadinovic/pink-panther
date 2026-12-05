class_name CameraTrackArrow
extends Node2D
## An arrow around Clouseau that points toward the Panther while the effect `TRACK_EFFECT` is on him
## (a security camera saw him). Only the Clouseau view shows it. It follows the Panther's live position,
## so it works on every peer from the synced positions. SecurityCamera adds one to the Match.

const TRACK_EFFECT: StringName = &"camera_track"
const GROUP: StringName = &"camera_track_arrow"
const FILL_COLOR := Color("ff5fb4")
const OUTLINE_COLOR := Color("1b1020")

## Distance from Clouseau's body center to the arrow (px). 88 = about 1.4 tiles.
@export var orbit_radius: float = 88.0
## Height of Clouseau's body center above his feet (px).
@export var body_height: float = 40.0
## Arrow length (px).
@export var arrow_length: float = 34.0
## Seconds of fade-out at the end of the effect.
@export var fade_time: float = 0.6


## Adds the single arrow to the match if it is not there yet (safe to call from every camera).
static func ensure_in(match_node: Node) -> void:
	if match_node == null or match_node.get_tree().get_first_node_in_group(GROUP) != null:
		return
	var arrow := CameraTrackArrow.new()
	arrow.name = "CameraTrackArrow"
	match_node.add_child.call_deferred(arrow)


func _ready() -> void:
	add_to_group(GROUP)
	z_index = 110 # above the fog (100)
	visible = false


func _process(_delta: float) -> void:
	var clouseau: Character = Character.find(get_tree(), Roles.CLOUSEAU)
	var panther: Character = Character.find(get_tree(), Roles.PANTHER)
	var shown: bool = clouseau != null and panther != null \
		and LocalView.view_role == Roles.CLOUSEAU \
		and MatchState.is_playing() \
		and MatchState.has_effect(Roles.PANTHER, TRACK_EFFECT)
	visible = shown
	if not shown:
		return
	var center: Vector2 = clouseau.global_position + Vector2(0.0, -body_height)
	var to_panther: Vector2 = panther.global_position + Vector2(0.0, -body_height) - center
	if to_panther.length() < 1.0:
		visible = false
		return
	var dir: Vector2 = to_panther.normalized()
	# Small pulse outward so the eye catches it.
	var pulse: float = sin(Time.get_ticks_msec() / 1000.0 * TAU * 2.0) * 5.0
	global_position = center + dir * (orbit_radius + pulse)
	rotation = dir.angle()
	var time_left: float = MatchState.get_effect_time_left(Roles.PANTHER, TRACK_EFFECT)
	modulate.a = clampf(time_left / fade_time, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	# Points along +x; the tip is at x = arrow_length / 2.
	var l: float = arrow_length
	var points := PackedVector2Array([
		Vector2(l * 0.5, 0.0),
		Vector2(-l * 0.1, -l * 0.45),
		Vector2(-l * 0.1, -l * 0.18),
		Vector2(-l * 0.5, -l * 0.18),
		Vector2(-l * 0.5, l * 0.18),
		Vector2(-l * 0.1, l * 0.18),
		Vector2(-l * 0.1, l * 0.45),
	])
	draw_colored_polygon(points, FILL_COLOR)
	var outline := points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, OUTLINE_COLOR, 3.0)
