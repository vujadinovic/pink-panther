class_name RoleCard
extends Button
## Main menu card for one character: a big idle sprite, the name and one line about the goal.
## A toggle button, so mouse, arrow keys and Enter all work. The selected card glows; the other
## one is dimmed.

const CARD_SIZE := Vector2(440.0, 380.0)
const DARK := Color("1b1020")

var role: StringName = &""
var accent := Color.WHITE

var _visual: Node2D
var _name_label: Label
var _goal_label: Label
var _scale_tween: Tween


## role: Roles.PANTHER / Roles.CLOUSEAU. goal: one short line under the name.
func setup(card_role: StringName, accent_color: Color, goal: String) -> void:
	role = card_role
	accent = accent_color
	toggle_mode = true
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = CARD_SIZE
	pivot_offset = CARD_SIZE * 0.5
	_apply_styles()

	if role == Roles.PANTHER:
		_visual = PantherVisual.new()
	else:
		_visual = ClouseauVisual.new()
	_visual.set("sprite_scale", 3.3)
	_visual.position = Vector2(CARD_SIZE.x * 0.5, 252.0)
	add_child(_visual)

	_name_label = _make_label(Roles.display_name(role).to_upper(), 34, accent)
	_name_label.position = Vector2(0.0, 262.0)
	add_child(_name_label)
	_goal_label = _make_label(goal, 24, Color("e9dcc8"))
	_goal_label.position = Vector2(0.0, 314.0)
	add_child(_goal_label)

	toggled.connect(_on_toggled)
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))
	focus_entered.connect(_on_hover.bind(true))
	focus_exited.connect(_on_hover.bind(false))
	_on_toggled(button_pressed)


func _process(_delta: float) -> void:
	if _visual == null:
		return
	# The selected character turns to face you; the other one looks away a little.
	_visual.set("look_dir", Vector2.DOWN if button_pressed else (Vector2(1.0, 1.0) if role == Roles.PANTHER else Vector2(-1.0, 1.0)))


func _on_toggled(on: bool) -> void:
	modulate = Color.WHITE if on else Color(0.55, 0.55, 0.62)
	_animate_scale()


func _on_hover(_inside: bool) -> void:
	_animate_scale()


func _animate_scale() -> void:
	var target: float = 1.0
	if button_pressed:
		target = 1.06
	elif is_hovered() or has_focus():
		target = 1.02
	if _scale_tween != null:
		_scale_tween.kill()
	_scale_tween = create_tween()
	_scale_tween.tween_property(self, "scale", Vector2(target, target), 0.12)


func _apply_styles() -> void:
	var normal := _box(Color("231a33"), accent.darkened(0.45), 4)
	var hover := _box(Color("2b2040"), accent.darkened(0.2), 4)
	var selected := _box(Color("2e1f3f"), accent, 8)
	selected.shadow_color = Color(accent, 0.45)
	selected.shadow_size = 24
	add_theme_stylebox_override("normal", normal)
	add_theme_stylebox_override("hover", hover)
	add_theme_stylebox_override("pressed", selected)
	add_theme_stylebox_override("hover_pressed", selected)
	add_theme_stylebox_override("disabled", normal)
	add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), Color("fff3f8"), 3))


func _box(bg: Color, border: Color, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(18)
	return box


func _make_label(caption: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(CARD_SIZE.x, 0.0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", DARK)
	label.add_theme_constant_override("outline_size", 8)
	return label
