@tool
class_name ExtraLifePickup
extends Node2D
## Extra life on the floor (area A). Walk over it: emits Events.extra_life_collected,
## and GameState takes one detection away (never below 0).
## With only_when_needed, it stays on the floor while the player has 0 detections,
## so it is never wasted. Origin = floor point.

const OUTLINE_COLOR := Color("4a1430")

## Leave the pickup on the floor while there is no detection to remove.
@export var only_when_needed: bool = true
@export var heart_color: Color = Color("ff5c8a"):
	set(value):
		heart_color = value
		queue_redraw()

var _clock: float = 0.0
var _taken: bool = false

@onready var _area: Area2D = $Area


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_area.body_entered.connect(_on_body_entered)
	Events.detections_changed.connect(_on_detections_changed)


func _process(delta: float) -> void:
	_clock += delta
	queue_redraw()


## True when walking over it now would take it.
func is_available() -> bool:
	return not _taken and (not only_when_needed or GameState.detections > 0)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_try_take()


## Someone already standing on it when a detection comes in takes it then.
func _on_detections_changed(_detections: int) -> void:
	for body: Node2D in _area.get_overlapping_bodies():
		if body.is_in_group("player"):
			_try_take.call_deferred()
			return


func _try_take() -> void:
	if not is_available() or GameState.is_game_over:
		return
	_taken = true
	visible = false
	Events.extra_life_collected.emit()
	queue_free()


func _draw() -> void:
	var bob: float = roundf(sin(_clock * 3.5) * 6.0)
	var c := Vector2(0.0, -40.0 + bob)
	var dim: bool = not Engine.is_editor_hint() and not is_available()
	var color: Color = heart_color.darkened(0.35) if dim else heart_color
	draw_colored_polygon(DrawUtil.ellipse(Vector2.ZERO, Vector2(20.0, 8.0), 14), Color(0, 0, 0, 0.35))
	draw_colored_polygon(DrawUtil.ellipse(c, Vector2(36.0, 32.0), 20), Color(color, 0.18))
	_heart(c, 18.0, OUTLINE_COLOR)
	_heart(c, 15.0, color)
	# Shade on the right lobe, highlight on the left.
	draw_colored_polygon(DrawUtil.ellipse(c + Vector2(7.0, -2.0), Vector2(5.0, 6.0), 12), color.darkened(0.2))
	draw_colored_polygon(DrawUtil.ellipse(c + Vector2(-8.0, -5.0), Vector2(4.0, 3.0), 10), color.lightened(0.45))
	# A "+1" mark.
	draw_rect(Rect2(c + Vector2(-5.0, 1.0), Vector2(10.0, 3.0)), Color.WHITE)
	draw_rect(Rect2(c + Vector2(-1.5, -2.5), Vector2(3.0, 10.0)), Color.WHITE)


## A heart of `size` px half-width, centered on c.
func _heart(c: Vector2, size: float, color: Color) -> void:
	for side: float in [-1.0, 1.0]:
		draw_circle(c + Vector2(side * size * 0.5, -size * 0.25), size * 0.55, color)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-size * 1.05, -size * 0.1), c + Vector2(size * 1.05, -size * 0.1), c + Vector2(0.0, size * 1.05),
	]), color)
