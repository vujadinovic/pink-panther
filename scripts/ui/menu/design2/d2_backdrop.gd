class_name D2Backdrop
extends Control
## Menu design 2 background: a dark office at night, a pink lamp top left, a warm glow bottom
## right, shadows of window blinds, a vignette and a few pink paw prints bottom left.

const BASE_TOP := Color("1d1220")
const BASE_BOTTOM := Color("120c16")

var _base: GradientTexture2D
var _pink_glow: GradientTexture2D
var _warm_glow: GradientTexture2D
var _vignette: GradientTexture2D


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gradient := Gradient.new()
	gradient.set_color(0, BASE_TOP)
	gradient.set_color(1, BASE_BOTTOM)
	_base = GradientTexture2D.new()
	_base.gradient = gradient
	_base.fill_from = Vector2(0.5, 0.0)
	_base.fill_to = Vector2(0.5, 1.0)
	_pink_glow = D2Style.radial(Color(D2Style.PINK, 0.22), Color(D2Style.PINK, 0.0))
	_warm_glow = D2Style.radial(Color(D2Style.TRENCH, 0.12), Color(D2Style.TRENCH, 0.0))
	_vignette = D2Style.radial(Color(0, 0, 0, 0), Color(0, 0, 0, 0.6), 0.55)
	_vignette.fill_to = Vector2(1.0, 1.0)
	resized.connect(queue_redraw)


func _draw() -> void:
	var area := Rect2(Vector2.ZERO, size)
	draw_texture_rect(_base, area, false)
	_draw_glow(_pink_glow, Vector2(0.22, 0.30), Vector2(1260.0, 980.0))
	_draw_glow(_warm_glow, Vector2(0.80, 0.75), Vector2(1120.0, 840.0))
	_draw_blinds()
	draw_texture_rect(_vignette, area, false)
	_draw_paws()


func _draw_glow(texture: Texture2D, center_uv: Vector2, glow_size: Vector2) -> void:
	var center: Vector2 = size * center_uv
	draw_texture_rect(texture, Rect2(center - glow_size, glow_size * 2.0), false)


## Diagonal light stripes (46 px light, 46 px gap).
func _draw_blinds() -> void:
	var reach: float = size.length()
	draw_set_transform(size * 0.5, deg_to_rad(-62.0), Vector2.ONE)
	var x: float = -reach
	while x < reach:
		draw_rect(Rect2(x, -reach, 46.0, reach * 2.0), Color(1, 1, 1, 0.035))
		x += 92.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_paws() -> void:
	var color := Color(D2Style.PINK, 0.55)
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
