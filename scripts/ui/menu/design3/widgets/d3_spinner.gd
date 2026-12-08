extends Control
## Design 3 widget: a small tumbling gem that says "working on it" (the lobby's "Connecting…"). It
## turns around its vertical axis; with reduce motion it stands still. Colors from UiPalette only.
## No class_name: preload this script.

const SIZE: float = 72.0
## Seconds for one full turn.
const PERIOD: float = 1.2

var _time: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(SIZE, SIZE)


func _process(delta: float) -> void:
	if UiMotion.reduced():
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	var center: Vector2 = size * 0.5
	var half: float = SIZE * 0.5 - float(UiPalette.XS)
	var turn: float = 1.0 if UiMotion.reduced() else absf(cos(_time / PERIOD * PI))
	var w: float = maxf(half * turn, 4.0)
	var top := center + Vector2(0.0, -half)
	var bottom := center + Vector2(0.0, half)
	var left := center + Vector2(-w, -half * 0.25)
	var right := center + Vector2(w, -half * 0.25)
	var gem := PackedVector2Array([top, right, bottom, left])
	draw_colored_polygon(gem, UiPalette.GEM)
	draw_colored_polygon(PackedVector2Array([top, right, center + Vector2(0.0, -half * 0.25)]), UiPalette.GEM_LIGHT)
	draw_colored_polygon(PackedVector2Array([center + Vector2(0.0, -half * 0.25), right, bottom]), UiPalette.GEM_DARK)
	var outline := gem.duplicate()
	outline.append(top)
	draw_polyline(outline, UiPalette.INK, 4.0, true)
