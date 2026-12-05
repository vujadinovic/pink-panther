@tool
class_name Diamond
extends Node2D
## The diamond on its pedestal. Origin = base of the pedestal.
## The Panther takes it by walking onto it; MatchState judges.

const OUTLINE_COLOR := Color("1b1020")
const PEDESTAL_TOP := Color("b9b6c4")
const PEDESTAL_FACE := Color("7e7b8c")

## Effect id (and seconds) while the Panther reaches for the diamond: he cannot move.
const GRAB_EFFECT: StringName = &"diamond_grab"
const GRAB_TIME: float = 0.5

## How far the gem bobs up and down (px).
@export var bob_height: float = 4.0
@export var gem_color: Color = Color("7fe8ff"):
	set(value):
		gem_color = value
		queue_redraw()

var _clock: float = 0.0

@onready var _pickup_area: Area2D = $PickupArea


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	# Gem-shaped arrow toward the diamond for both players until it is taken.
	var arrow := DiamondArrow.new()
	arrow.name = "DiamondArrow"
	add_child(arrow)
	MatchState.diamond_holder_changed.connect(_on_holder_changed)


## The Panther took it: the pickup animation on every peer, and the authority holds him still for a moment
## (a `rooted` effect) so it looks like he really reaches for it.
func _on_holder_changed(holder: StringName) -> void:
	if holder != Roles.PANTHER:
		return
	var match_node := MatchState.get_match() as Match
	if match_node != null and is_inside_tree():
		DiamondPickupFx.play(match_node)
	if MatchState.is_authority:
		MatchState.request_effect(Roles.PANTHER, GRAB_EFFECT, GRAB_TIME, {MatchTypes.PARAM_ROOTED: true})


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or not MatchState.is_playing() or MatchState.diamond_holder != &"":
		return
	for body: Node2D in _pickup_area.get_overlapping_bodies():
		if body.is_in_group(Roles.PANTHER):
			MatchState.report_diamond_touched(Roles.PANTHER)
			return


func _process(delta: float) -> void:
	_clock += delta
	queue_redraw()


## The area the Panther walks onto.
func get_pickup_area() -> Area2D:
	return _pickup_area


func _draw() -> void:
	# Pedestal: 64 wide, 40 tall, top + front face.
	draw_rect(Rect2(-32.0, -40.0, 64.0, 40.0), PEDESTAL_FACE)
	draw_rect(Rect2(-32.0, -40.0, 64.0, 16.0), PEDESTAL_TOP)
	draw_rect(Rect2(-26.0, -20.0, 8.0, 16.0), PEDESTAL_FACE.lightened(0.2))
	draw_rect(Rect2(-32.0, -40.0, 64.0, 40.0), OUTLINE_COLOR, false, 3.0)
	if Engine.is_editor_hint() or MatchState.diamond_holder == &"":
		_draw_gem(Vector2(0.0, -58.0 + sin(_clock * 3.0) * bob_height))


func _draw_gem(center: Vector2) -> void:
	var points := PackedVector2Array([
		center + Vector2(-8.0, -12.0), center + Vector2(8.0, -12.0), center + Vector2(14.0, -3.0),
		center + Vector2(0.0, 12.0), center + Vector2(-14.0, -3.0),
	])
	draw_colored_polygon(points, gem_color)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-8.0, -12.0), center + Vector2(0.0, -3.0), center + Vector2(-14.0, -3.0),
	]), gem_color.lightened(0.5))
	var outline: PackedVector2Array = points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, OUTLINE_COLOR, 3.0)
	# Sparkle.
	var glint: float = maxf(sin(_clock * 5.0), 0.0) * 6.0
	if glint > 0.5:
		var at: Vector2 = center + Vector2(12.0, -13.0)
		draw_line(at + Vector2(-glint, 0.0), at + Vector2(glint, 0.0), Color.WHITE, 2.0)
		draw_line(at + Vector2(0.0, -glint), at + Vector2(0.0, glint), Color.WHITE, 2.0)
