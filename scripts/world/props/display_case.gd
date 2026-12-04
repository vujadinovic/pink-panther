@tool
class_name DisplayCase
extends StaticBody2D
## Low museum display case (owned by area C): small solid cover. It is on the
## world layer, so it blocks movement and casts a shadow in a camera cone.
## Origin = middle of the FRONT (bottom) edge of the floor footprint.

## Footprint on the floor (px). 128 x 64 = 2 x 1 tiles.
@export var footprint: Vector2 = Vector2(128.0, 64.0):
	set(value):
		footprint = value
		_update_shape()
		queue_redraw()
## Height of the base (visual only; keep it low).
@export_range(8.0, 64.0, 1.0, "suffix:px") var height: float = 28.0:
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
	var outline: Color = wood_color.darkened(0.6)
	var top := Rect2(left, -footprint.y - height, footprint.x, footprint.y)
	# Outline around the whole case.
	draw_rect(Rect2(left - 3.0, top.position.y - 3.0, footprint.x + 6.0, footprint.y + height + 3.0), outline)
	# Front face: wood with a lit top edge, a dark base and a little plaque.
	draw_rect(Rect2(left, -height, footprint.x, height), wood_color)
	draw_rect(Rect2(left, -height, footprint.x, 3.0), wood_color.lightened(0.2))
	draw_rect(Rect2(left, -8.0, footprint.x, 8.0), wood_color.darkened(0.4))
	draw_rect(Rect2(-12.0, -height + 8.0, 24.0, 8.0), Color("c9a54a"))
	# Top: the footprint, raised by the height, with a glass lid.
	draw_rect(top, wood_color.darkened(0.2))
	var glass: Rect2 = top.grow(-8.0)
	draw_rect(glass, Color(glass_color, 0.55))
	# Something precious inside (under the glass), then the reflections on top.
	var item: Vector2 = glass.get_center()
	draw_colored_polygon(DrawUtil.ellipse(item + Vector2(0.0, 4.0), Vector2(12.0, 5.0), 12), Color(0, 0, 0, 0.25))
	draw_colored_polygon(DrawUtil.ellipse(item, Vector2(12.0, 10.0), 14), Color("e0b84a"))
	draw_colored_polygon(DrawUtil.ellipse(item + Vector2(-4.0, -3.0), Vector2(4.0, 3.0), 10), Color("fff1b0"))
	draw_rect(Rect2(glass.position + Vector2(6.0, 6.0), Vector2(glass.size.x * 0.35, 3.0)), Color(1, 1, 1, 0.7))
	draw_rect(Rect2(glass.position + Vector2(6.0, 12.0), Vector2(glass.size.x * 0.18, 2.0)), Color(1, 1, 1, 0.45))
