@tool
class_name DisplayCase
extends StaticBody2D
## Low museum display case (owned by area C): small solid cover. It is on the
## world layer, so it blocks movement and casts a shadow in a camera cone.
## Origin = middle of the FRONT (bottom) edge of the floor footprint.

## Footprint on the floor (px).
@export var footprint: Vector2 = Vector2(32.0, 16.0):
	set(value):
		footprint = value
		_update_shape()
		queue_redraw()
## Height of the base (visual only; keep it low).
@export_range(2.0, 16.0, 1.0, "suffix:px") var height: float = 7.0:
	set(value):
		height = value
		queue_redraw()
@export var wood_color: Color = Color("6d4c63"):
	set(value):
		wood_color = value
		queue_redraw()
@export var glass_color: Color = Color("9fd6e0"):
	set(value):
		glass_color = value
		queue_redraw()

@onready var _shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_shape.shape = RectangleShape2D.new()
	_update_shape()


func _update_shape() -> void:
	if not is_node_ready() or Engine.is_editor_hint():
		return
	var rect := _shape.shape as RectangleShape2D
	if rect != null:
		rect.size = footprint
		_shape.position = Vector2(0.0, -footprint.y * 0.5)


func _draw() -> void:
	var left: float = -footprint.x * 0.5
	# Front face.
	draw_rect(Rect2(left, -height, footprint.x, height), wood_color)
	draw_rect(Rect2(left, -2.0, footprint.x, 2.0), wood_color.darkened(0.4))
	# Top: the footprint, raised by the height, with a glass lid.
	var top := Rect2(left, -footprint.y - height, footprint.x, footprint.y)
	draw_rect(top, wood_color.darkened(0.2))
	draw_rect(top.grow(-2.0), Color(glass_color, 0.55))
	draw_rect(Rect2(top.position + Vector2(3.0, 3.0), Vector2(footprint.x * 0.35, 1.0)), Color(1, 1, 1, 0.7))
	# Something precious inside.
	var item: Vector2 = top.get_center()
	draw_colored_polygon(DrawUtil.ellipse(item, Vector2(3.0, 2.5), 8), Color("e0b84a"))
