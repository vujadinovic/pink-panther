class_name PaintHint
extends Node2D
## Little paint readout above the player's head (area A): shows the paint drops
## for a moment whenever the amount changes, and "NO PAINT" when F or Q had none.
## Child of the player. Not a HUD: the real HUD is area D's.

const FONT_SIZE: int = 28

## How long the readout stays after a change (s).
@export var show_time: float = 1.4
@export var paint_color: Color = Color("ff6fb5")
@export var empty_color: Color = Color("4b3f5c")
## Drops drawn at most (more paint shows "x N").
@export var max_drops: int = 6

var _show_left: float = 0.0
var _no_paint_left: float = 0.0


func _ready() -> void:
	z_index = 30
	Events.paint_changed.connect(_on_paint_changed)


func _process(delta: float) -> void:
	_show_left = maxf(_show_left - delta, 0.0)
	_no_paint_left = maxf(_no_paint_left - delta, 0.0)
	queue_redraw()


func show_no_paint() -> void:
	_no_paint_left = show_time
	_show_left = 0.0


func _on_paint_changed(_amount: int) -> void:
	_show_left = show_time


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	if _no_paint_left > 0.0:
		var warn_alpha: float = minf(_no_paint_left / 0.3, 1.0)
		var since: float = show_time - _no_paint_left
		var shake: float = sin(since * 60.0) * 4.0 if since < 0.4 else 0.0
		var at := Vector2(-80.0 + shake, 0.0)
		draw_string_outline(font, at, "NO PAINT", HORIZONTAL_ALIGNMENT_CENTER, 160.0, FONT_SIZE, 8, Color(0, 0, 0, warn_alpha))
		draw_string(font, at, "NO PAINT", HORIZONTAL_ALIGNMENT_CENTER, 160.0, FONT_SIZE, Color(1.0, 0.45, 0.5, warn_alpha))
		return
	if _show_left <= 0.0:
		return
	var alpha: float = minf(_show_left / 0.3, 1.0)
	var paint: int = GameState.paint
	var drops: int = mini(paint, max_drops)
	var width: float = maxf(drops, 1) * 18.0
	for i in maxi(drops, 1):
		var center := Vector2(-width * 0.5 + 9.0 + i * 18.0, -8.0)
		var color: Color = paint_color if paint > 0 else empty_color
		_drop(center, Color(color, alpha), Color(0.1, 0.04, 0.08, alpha))
	if paint > max_drops:
		var at := Vector2(width * 0.5 + 4.0, 2.0)
		draw_string_outline(font, at, "x%d" % paint, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 24, 6, Color(0, 0, 0, alpha))
		draw_string(font, at, "x%d" % paint, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 24, Color(paint_color.lightened(0.3), alpha))


## A paint drop: round bottom, pointed top.
func _drop(center: Vector2, color: Color, outline: Color) -> void:
	var points := PackedVector2Array([center + Vector2(0.0, -12.0)])
	for i in 9:
		# From upper right, round the bottom, to upper left.
		var angle: float = deg_to_rad(-30.0 + 240.0 * float(i) / 8.0)
		points.append(center + Vector2(cos(angle), sin(angle)) * 7.0 + Vector2(0.0, 2.0))
	var rim := PackedVector2Array(points)
	rim.append(points[0])
	draw_polyline(rim, outline, 3.0)
	draw_colored_polygon(points, color)
	draw_circle(center + Vector2(-2.0, 0.0), 2.0, Color(1, 1, 1, color.a * 0.7))
