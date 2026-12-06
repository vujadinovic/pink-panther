class_name D1RoleCard
extends Button
## Menu design 1: a character card like a museum exhibit label. The sprite stands in a dashed
## frame on the left; tag, name and goal on the right. A toggle button (mouse, arrows, Enter).
## Selected: dark border and a pink hard shadow. Not selected: grey border, faded.

const CARD_SIZE := Vector2(540.0, 236.0)
const FRAME_RECT := Rect2(24.0, 30.0, 150.0, 176.0)
const TEXT_X: float = 196.0

var role: StringName = &""

var _visual: Node2D
var _frame: Control
var _content: Control
var _styles: Dictionary = {}


## tag: "EXHIBIT A · P1". title: the name on the card. goal: one short line.
func setup(card_role: StringName, tag: String, title: String, goal: String) -> void:
	role = card_role
	toggle_mode = true
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = CARD_SIZE
	_styles = {
		"off": D1Style.box(D1Style.WHITE, D1Style.GREY_TEXT, 4.0),
		"off_hover": D1Style.box(D1Style.WHITE, D1Style.INK, 4.0),
		"on": D1Style.box(D1Style.WHITE, D1Style.INK, 5.0, D1Style.PINK),
	}
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	_content = Control.new()
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_content)

	_frame = Control.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.position = FRAME_RECT.position
	_frame.size = FRAME_RECT.size
	_frame.draw.connect(_draw_frame)
	_content.add_child(_frame)
	if role == Roles.PANTHER:
		_visual = PantherVisual.new()
	else:
		_visual = ClouseauVisual.new()
	_visual.set("sprite_scale", 2.2)
	_visual.set("look_dir", Vector2.DOWN)
	_visual.position = Vector2(FRAME_RECT.size.x * 0.5, FRAME_RECT.size.y - 12.0)
	_frame.add_child(_visual)

	var tag_label := D1Style.label(tag, &"caps", 22, D1Style.PINK_DEEP, 1)
	tag_label.position = Vector2(TEXT_X, 24.0)
	_content.add_child(tag_label)
	var title_label := D1Style.label(title, &"bold", 42, D1Style.INK)
	title_label.add_theme_constant_override("line_spacing", -14)
	title_label.position = Vector2(TEXT_X, 52.0)
	title_label.size = Vector2(CARD_SIZE.x - TEXT_X - 18.0, 0.0)
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(title_label)
	var goal_label := D1Style.label(goal, &"bold", 26, D1Style.INK)
	goal_label.add_theme_constant_override("line_spacing", -2)
	goal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goal_label.size = Vector2(CARD_SIZE.x - TEXT_X - 22.0, 0.0)
	# The goal sits under the name, which takes one or two lines.
	title_label.resized.connect(func() -> void:
		goal_label.position = Vector2(TEXT_X, title_label.position.y + title_label.size.y + 4.0))
	_content.add_child(goal_label)

	toggled.connect(_on_toggled.unbind(1))
	mouse_entered.connect(refresh_look)
	mouse_exited.connect(refresh_look)
	focus_entered.connect(refresh_look)
	focus_exited.connect(refresh_look)
	refresh_look()


## Call after button_pressed or disabled changed from outside.
func refresh_look() -> void:
	if _styles.is_empty():
		return
	var hot: bool = not disabled and (is_hovered() or has_focus())
	var off: StyleBox = _styles["off_hover" if hot else "off"]
	add_theme_stylebox_override("normal", off)
	add_theme_stylebox_override("hover", off)
	add_theme_stylebox_override("pressed", _styles["on"])
	add_theme_stylebox_override("hover_pressed", _styles["on"])
	# A disabled card (Join page, client) still shows which side it is.
	add_theme_stylebox_override("disabled", _styles["on"] if button_pressed else _styles["off"])
	# The other card stays readable: only its border and sprite are quieter.
	_content.modulate = Color.WHITE
	_visual.modulate = Color.WHITE if button_pressed else Color(0.85, 0.8, 0.85)
	_frame.queue_redraw()


func _on_toggled() -> void:
	refresh_look()


## The dashed sprite frame, pink when selected, grey otherwise.
func _draw_frame() -> void:
	var on: bool = button_pressed
	var fill: Color = Color("fde6ef") if on else Color("f6eef2")
	var line: Color = D1Style.PINK_SOFT if on else D1Style.GREY_LINE
	var s: Vector2 = _frame.size
	_frame.draw_rect(Rect2(Vector2.ZERO, s), fill)
	var dash: float = 8.0
	var gap: float = 6.0
	var width: float = 3.0
	var x: float = 0.0
	while x < s.x:
		var len_x: float = minf(dash, s.x - x)
		_frame.draw_rect(Rect2(x, 0.0, len_x, width), line)
		_frame.draw_rect(Rect2(x, s.y - width, len_x, width), line)
		x += dash + gap
	var y: float = 0.0
	while y < s.y:
		var len_y: float = minf(dash, s.y - y)
		_frame.draw_rect(Rect2(0.0, y, width, len_y), line)
		_frame.draw_rect(Rect2(s.x - width, y, width, len_y), line)
		y += dash + gap
