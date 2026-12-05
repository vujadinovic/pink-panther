class_name DiamondArrow
extends Node2D
## A gem-shaped arrow around the viewed character that points toward the diamond, so new players
## know where to go. Shown to both roles from the countdown until the diamond leaves its pedestal.
## The Diamond adds one as its child (top_level, so it moves in world space on its own).

const OUTLINE_COLOR := Color("1b1020")

## Distance from the character's body center to the arrow (px).
@export var orbit_radius: float = 96.0
## Height of the character's body center above his feet (px).
@export var body_height: float = 40.0
## Gem center height above the pedestal origin (same as Diamond draws it).
@export var gem_height: float = 58.0
## Hide the arrow when the diamond is closer than this (px); it is on screen by then.
@export var hide_distance: float = 220.0
## Size multiplier of the gem shape.
@export var gem_scale: float = 1.4

var _diamond: Diamond


func _ready() -> void:
	top_level = true
	z_as_relative = false
	z_index = 110 # above the fog (100)
	visible = false
	_diamond = get_parent() as Diamond


func _process(_delta: float) -> void:
	var viewer: Character = LocalView.get_view_character()
	var phase_ok: bool = MatchState.phase == MatchTypes.Phase.COUNTDOWN or MatchState.is_playing()
	var shown: bool = _diamond != null and viewer != null and phase_ok and MatchState.diamond_holder == &""
	if not shown:
		visible = false
		return
	var center: Vector2 = viewer.global_position + Vector2(0.0, -body_height)
	var to_gem: Vector2 = _diamond.global_position + Vector2(0.0, -gem_height) - center
	if to_gem.length() < hide_distance:
		visible = false
		return
	visible = true
	var dir: Vector2 = to_gem.normalized()
	var pulse: float = sin(Time.get_ticks_msec() / 1000.0 * TAU * 1.5) * 5.0
	global_position = center + dir * (orbit_radius + pulse)
	rotation = dir.angle()
	queue_redraw()


func _draw() -> void:
	# The Diamond's gem turned so its sharp point faces +x (the pointing direction).
	var color: Color = _diamond.gem_color if _diamond != null else Color("7fe8ff")
	var s: float = gem_scale
	var points := PackedVector2Array([
		Vector2(-12.0, -8.0) * s, Vector2(-12.0, 8.0) * s, Vector2(-3.0, 14.0) * s,
		Vector2(12.0, 0.0) * s, Vector2(-3.0, -14.0) * s,
	])
	draw_colored_polygon(points, color)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-12.0, -8.0) * s, Vector2(-3.0, 0.0) * s, Vector2(-3.0, -14.0) * s,
	]), color.lightened(0.5))
	var outline := points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, OUTLINE_COLOR, 3.0)
