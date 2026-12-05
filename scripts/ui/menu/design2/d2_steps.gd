class_name D2Steps
extends Control
## Menu design 2: the three steps on the left (1 choose your side, 2 choose the scene, 3 start the
## chase). Steps before the current one are filled pink, the current one glows.

const ROW: float = 84.0
const DOT: float = 54.0
const TEXTS: Array[String] = ["CHOOSE YOUR SIDE", "CHOOSE THE SCENE", "START THE CHASE"]

## 0, 1 or 2: the step the player is on (follows the mouse / focus).
var current: int = 2:
	set(value):
		current = clampi(value, 0, TEXTS.size() - 1)
		_update()

var _labels: Array[Label] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(560.0, ROW * TEXTS.size())
	for i in TEXTS.size():
		var label := D2Style.label(TEXTS[i], D2Style.MONO, 26, D2Style.CREAM, 3)
		D2Style.place(label, Vector2(DOT + 22.0, i * ROW + (ROW - 30.0) * 0.5))
		add_child(label)
		_labels.append(label)
	_update()


func _update() -> void:
	for i in _labels.size():
		var color: Color = Color(D2Style.CREAM, 0.45)
		if i < current:
			color = D2Style.CREAM
		elif i == current:
			color = D2Style.PINK_SOFT
		_labels[i].add_theme_color_override("font_color", color)
	queue_redraw()


func _draw() -> void:
	var font: Font = D2Style.BLACK
	for i in TEXTS.size():
		var center := Vector2(DOT * 0.5, i * ROW + ROW * 0.5)
		var number: String = str(i + 1)
		var text_color: Color
		if i < current:
			draw_circle(center, DOT * 0.5, D2Style.PINK)
			text_color = D2Style.NIGHT
		elif i == current:
			draw_circle(center, DOT * 0.5 + 8.0, Color(D2Style.PINK, 0.12))
			draw_arc(center, DOT * 0.5 - 1.5, 0.0, TAU, 40, D2Style.PINK, 3.0, true)
			text_color = D2Style.PINK
		else:
			draw_arc(center, DOT * 0.5 - 1.5, 0.0, TAU, 40, Color(D2Style.CREAM, 0.35), 3.0, true)
			text_color = Color(D2Style.CREAM, 0.45)
		var text_size: Vector2 = font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, 24)
		draw_string(font, center + Vector2(-text_size.x * 0.5, 9.0), number, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, text_color)
