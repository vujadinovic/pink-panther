class_name D2Steps
extends Control
## Menu design 2: the three steps on the left (1 choose your side, 2 choose the map, 3 start the
## game). Steps before the current one are filled plum, the current one is a white dot with a
## plum ring, the next ones a plum ring. All text is deep plum on the pink room (readable).

const ROW: float = 84.0
const DOT: float = 54.0
const TEXTS: Array[String] = ["CHOOSE YOUR SIDE", "CHOOSE THE MAP", "START THE GAME"]

## 0, 1 or 2: the step the player is on (follows the mouse / focus).
var current: int = 2:
	set(value):
		current = clampi(value, 0, TEXTS.size() - 1)
		_update()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(560.0, ROW * TEXTS.size())
	for i in TEXTS.size():
		var label := D2Style.label(TEXTS[i], D2Style.BLACK, 30, D2Style.PLUM, 1)
		D2Style.place(label, Vector2(DOT + 24.0, i * ROW + (ROW - 38.0) * 0.5))
		add_child(label)
	_update()


func _update() -> void:
	# All labels stay deep plum (white on this pink would be too weak); the dot shows the step.
	queue_redraw()


func _draw() -> void:
	var font: Font = D2Style.BLACK
	for i in TEXTS.size():
		var center := Vector2(DOT * 0.5, i * ROW + ROW * 0.5)
		var number: String = str(i + 1)
		var text_color: Color
		if i < current:
			draw_circle(center, DOT * 0.5, D2Style.PLUM)
			text_color = Color.WHITE
		elif i == current:
			draw_circle(center, DOT * 0.5, Color.WHITE)
			draw_arc(center, DOT * 0.5 - 2.0, 0.0, TAU, 40, D2Style.PLUM, 4.0, true)
			text_color = D2Style.PLUM
		else:
			draw_arc(center, DOT * 0.5 - 2.0, 0.0, TAU, 40, D2Style.PLUM, 4.0, true)
			text_color = D2Style.PLUM
		var text_size: Vector2 = font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
		draw_string(font, center + Vector2(-text_size.x * 0.5, 10.0), number, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, text_color)
