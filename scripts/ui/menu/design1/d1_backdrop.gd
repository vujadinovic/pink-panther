class_name D1Backdrop
extends Control
## Menu design 1 background: a light pink museum wall crossed by glowing laser beams, and a pink
## checker floor along the bottom. The beams flicker a little.

## Top of the floor (px from the top of the 1080 px screen).
const FLOOR_TOP: float = 958.0
## Checker square (px).
const CHECKER: float = 42.0
## Beams as from, to pairs on the 1920 x 1080 screen (they run behind the cards and buttons).
const BEAMS: PackedVector2Array = [
	Vector2(0.0, 478.0), Vector2(1920.0, 163.0),
	Vector2(0.0, 388.0), Vector2(1920.0, 620.0),
	Vector2(0.0, 782.0), Vector2(1920.0, 650.0),
]

var _clock: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_clock += delta
	queue_redraw()


func _draw() -> void:
	var w: float = size.x
	draw_rect(Rect2(Vector2.ZERO, size), D1Style.BG)
	for i in range(0, BEAMS.size(), 2):
		var from: Vector2 = BEAMS[i]
		var to: Vector2 = BEAMS[i + 1]
		var glow: float = 0.85 + 0.15 * sin(_clock * (2.3 + i * 0.35) + i * 0.95)
		# Soft, so they never fight with the text in front of them.
		draw_line(from, to, Color(D1Style.PINK, 0.05 * glow), 22.0)
		draw_line(from, to, Color(D1Style.PINK, 0.1 * glow), 10.0)
		draw_line(from, to, Color(D1Style.PINK, 0.45 * glow), 3.0)
	# Floor: a dark edge, then the pink checker.
	var rows: int = ceili((size.y - FLOOR_TOP) / CHECKER)
	for row in rows:
		for col in ceili(w / CHECKER):
			var c: Color = Color("f9d3e2") if (row + col) % 2 == 0 else Color("fce6ef")
			draw_rect(Rect2(col * CHECKER, FLOOR_TOP + row * CHECKER, CHECKER, CHECKER), c)
	draw_rect(Rect2(0.0, FLOOR_TOP - 6.0, w, 6.0), D1Style.INK)
