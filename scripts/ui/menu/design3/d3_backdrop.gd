class_name D3Backdrop
extends Control
## Design 3 menu background: the blush wall, a faint floor-plan grid (the museum's blueprint) and two
## slow searchlights sweeping across it (the heist). Idle motion only: one sweep takes ~9 s; with
## reduce motion the lights stand still. Colors from UiPalette.

const GRID: float = 64.0  ## one tile
const LIGHT_PERIOD: float = 9.0
const LIGHT_LENGTH: float = 1500.0
const LIGHT_HALF_ANGLE: float = 0.16

var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)


func _process(delta: float) -> void:
	if UiSettings.get_reduce_motion():
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiPalette.BG)
	var line := Color(UiPalette.PAPER_2, 0.9)
	var x: float = fmod(size.x * 0.5, GRID)
	while x < size.x:
		draw_line(Vector2(x, 0.0), Vector2(x, size.y), line, 2.0)
		x += GRID
	var y: float = fmod(size.y * 0.5, GRID)
	while y < size.y:
		draw_line(Vector2(0.0, y), Vector2(size.x, y), line, 2.0)
		y += GRID
	# Two searchlights from the bottom corners, out of phase.
	var phase: float = _time / LIGHT_PERIOD * TAU
	_light(Vector2(-60.0, size.y + 60.0), -1.05 + 0.32 * sin(phase))
	_light(Vector2(size.x + 60.0, size.y + 60.0), -2.09 + 0.32 * sin(phase + 2.2))


func _light(origin: Vector2, angle: float) -> void:
	var a := origin + Vector2.from_angle(angle - LIGHT_HALF_ANGLE) * LIGHT_LENGTH
	var b := origin + Vector2.from_angle(angle + LIGHT_HALF_ANGLE) * LIGHT_LENGTH
	var glow := Color(UiPalette.PAPER, 0.55)
	var edge := Color(UiPalette.PAPER, 0.0)
	draw_polygon(PackedVector2Array([origin, a, b]), PackedColorArray([glow, edge, edge]))
