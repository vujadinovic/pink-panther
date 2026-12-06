class_name D2Backdrop
extends Control
## Menu design 2 background: a bright pink room (a soft top-to-bottom gradient), wide pale
## diagonal stripes and a trail of white paw prints along the bottom left. Kept quiet on purpose,
## so the text in front of it stays easy to read.

const TOP := Color("ff7fbf")
const BOTTOM := Color("ff4fa8")

var _base: GradientTexture2D


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gradient := Gradient.new()
	gradient.set_color(0, TOP)
	gradient.set_color(1, BOTTOM)
	_base = GradientTexture2D.new()
	_base.gradient = gradient
	_base.fill_from = Vector2(0.5, 0.0)
	_base.fill_to = Vector2(0.5, 1.0)
	resized.connect(queue_redraw)


func _draw() -> void:
	draw_texture_rect(_base, Rect2(Vector2.ZERO, size), false)
	_draw_stripes()
	_draw_paws()


## Wide diagonal stripes (90 px light, 90 px gap), barely there.
func _draw_stripes() -> void:
	var reach: float = size.length()
	draw_set_transform(size * 0.5, deg_to_rad(-62.0), Vector2.ONE)
	var x: float = -reach
	while x < reach:
		draw_rect(Rect2(x, -reach, 90.0, reach * 2.0), Color(1, 1, 1, 0.06))
		x += 180.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_paws() -> void:
	var color := Color(1, 1, 1, 0.55)
	var start := Vector2(57.0, size.y - 52.0)
	for i in 4:
		var at: Vector2 = start + Vector2(90.0 * i, -30.0 if i % 2 == 1 else 0.0)
		_draw_paw(at, color)


## One paw print, about 34 px wide, centered on at.
func _draw_paw(at: Vector2, color: Color) -> void:
	var k: float = 34.0 / 24.0
	draw_set_transform(at + Vector2(0.0, 3.0 * k), 0.0, Vector2(1.0, 4.2 / 5.0))
	draw_circle(Vector2.ZERO, 5.0 * k, color)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for toe: Vector2 in [Vector2(-6, -3), Vector2(-2, -6), Vector2(2, -6), Vector2(6, -3)]:
		draw_circle(at + toe * k, 2.0 * k, color)
