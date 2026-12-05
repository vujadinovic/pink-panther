class_name D1Diamond
extends Control
## Menu design 1: the pixel-art diamond above the VS box. It bobs gently and glints.

const PIXEL: float = 9.0
## # outline, W white, a light blue, b mid blue, . empty.
const ROWS: Array[String] = [
	"...#######...",
	"..#WaabaaW#..",
	".#WWaabaaWW#.",
	"#############",
	"#bbaWWbWWabb#",
	".#baaWbWaab#.",
	"..#baabaab#..",
	"...#babab#...",
	"....#aba#....",
	".....#b#.....",
	"......#......",
]

var _clock: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(ROWS[0].length(), ROWS.size()) * PIXEL


func _process(delta: float) -> void:
	_clock += delta
	queue_redraw()


func _draw() -> void:
	var bob: float = roundf(sin(_clock * 2.0) * 1.5) * 3.0
	var origin := Vector2((size.x - ROWS[0].length() * PIXEL) * 0.5, (size.y - ROWS.size() * PIXEL) * 0.5 + bob)
	var colors: Dictionary = {
		"#": D1Style.INK, "W": D1Style.DIAMOND_LIGHT, "a": D1Style.DIAMOND_MID, "b": D1Style.DIAMOND_DARK,
	}
	for y in ROWS.size():
		var row: String = ROWS[y]
		for x in row.length():
			var ch: String = row[x]
			if colors.has(ch):
				draw_rect(Rect2(origin + Vector2(x, y) * PIXEL, Vector2(PIXEL, PIXEL)), colors[ch] as Color)
	# A glint that blinks on now and then (top left of the crown).
	if fmod(_clock, 3.0) < 0.35:
		var glint: Vector2 = origin + Vector2(3.0, 1.0) * PIXEL
		draw_rect(Rect2(glint, Vector2(PIXEL, PIXEL)), Color.WHITE)
		draw_rect(Rect2(glint + Vector2(-PIXEL, -PIXEL), Vector2(PIXEL, PIXEL) * 0.5), Color.WHITE)
