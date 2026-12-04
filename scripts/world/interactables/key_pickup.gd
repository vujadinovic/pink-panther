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
	PickupBurst.spawn(self, KeyColors.get_color(StringName(color_name)), "KEY")
	queue_free()


func _draw() -> void:
	var color: Color = KeyColors.get_color(StringName(color_name))
	var outline: Color = color.darkened(0.6)
	var c := Vector2(0.0, -36.0 + roundf(sin(_clock * 4.0) * 6.0))
	draw_colored_polygon(DrawUtil.ellipse(Vector2.ZERO, Vector2(24.0, 10.0), 14), Color(0, 0, 0, 0.35))
	draw_colored_polygon(DrawUtil.ellipse(c, Vector2(40.0, 32.0), 18), Color(color, 0.22))
	# Bow (ring), shaft and two teeth: outline first, then color, then a highlight.
	var bow: Vector2 = c + Vector2(-12.0, 0.0)
	draw_arc(bow, 12.0, 0.0, TAU, 20, outline, 11.0)
	draw_arc(bow, 12.0, 0.0, TAU, 20, color, 7.0)
	draw_rect(Rect2(c + Vector2(-2.0, -6.0), Vector2(32.0, 12.0)), outline)
	draw_rect(Rect2(c + Vector2(16.0, 2.0), Vector2(6.0, 16.0)), outline)
	draw_rect(Rect2(c + Vector2(24.0, 2.0), Vector2(6.0, 12.0)), outline)
	draw_rect(Rect2(c + Vector2(0.0, -4.0), Vector2(28.0, 8.0)), color)
	draw_rect(Rect2(c + Vector2(18.0, 4.0), Vector2(2.0, 12.0)), color)
	draw_rect(Rect2(c + Vector2(26.0, 4.0), Vector2(2.0, 8.0)), color)
	draw_rect(Rect2(c + Vector2(0.0, -4.0), Vector2(28.0, 2.0)), color.lightened(0.45))
	draw_arc(bow, 12.0, PI * 1.05, PI * 1.6, 8, color.lightened(0.45), 3.0)
