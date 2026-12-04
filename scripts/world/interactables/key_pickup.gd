@tool
class_name KeyPickup
extends Node2D
## A colored key on the floor (area A). Walk over it to take it: emits
## Events.key_collected(color). Doors then open with E. Origin = floor point.

@export_enum("red", "blue", "green", "yellow") var color_name: String = "red":
	set(value):
		color_name = value
		queue_redraw()

var _clock: float = 0.0
var _taken: bool = false


func _ready() -> void:
	if not Engine.is_editor_hint():
		($Area as Area2D).body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_clock += delta
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if _taken or not body.is_in_group("player"):
		return
	_taken = true
	visible = false
	Events.key_collected.emit(StringName(color_name))
	queue_free()


func _draw() -> void:
	var color: Color = KeyColors.get_color(StringName(color_name))
	var c := Vector2(0.0, -9.0 + roundf(sin(_clock * 4.0) * 1.5))
	draw_colored_polygon(DrawUtil.ellipse(Vector2.ZERO, Vector2(6.0, 2.5), 12), Color(0, 0, 0, 0.35))
	draw_colored_polygon(DrawUtil.ellipse(c, Vector2(10.0, 8.0), 14), Color(color, 0.22))
	draw_arc(c + Vector2(-3.0, 0.0), 3.0, 0.0, TAU, 12, color, 2.0)
	draw_rect(Rect2(c + Vector2(0.0, -1.0), Vector2(7.0, 2.0)), color)
	draw_rect(Rect2(c + Vector2(4.0, 1.0), Vector2(1.0, 3.0)), color)
	draw_rect(Rect2(c + Vector2(6.0, 1.0), Vector2(1.0, 2.0)), color)
