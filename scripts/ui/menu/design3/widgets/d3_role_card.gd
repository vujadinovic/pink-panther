extends Button
## Design 3 widget: a character card (the pick on the SETUP screen). A toggle Button with the CardButton
## variation (selected = pink outline + pink shadow). Inside: the character's sprite, the name, the goal
## and a chip ("P1 · WASD", "YOU"). Mouse, Enter, Space select it; Left / Right move the focus between
## the two cards. Only the screen decides what selecting does. No class_name: preload this script.

const SPRITE_SCALE: float = 3.5
## The sprite stage (canvas px); the sprite's origin is its feet.
const STAGE_HEIGHT: float = 220.0
const FEET_MARGIN: float = 10.0
## Room for two lines of the goal text.
const GOAL_HEIGHT: float = 72.0

var role: StringName = &""

var _stage: Control
var _visual: Node2D
var _chip: Label


## goal: one short line. The chip text comes later through set_chip().
func setup(card_role: StringName, title: String, goal: String) -> void:
	role = card_role
	theme_type_variation = UiTheme.CARD_BUTTON
	toggle_mode = true
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(0.0, 400.0)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	UiMotion.wire_button(self)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", UiPalette.M)
	margin.add_theme_constant_override("margin_right", UiPalette.M)
	margin.add_theme_constant_override("margin_top", UiPalette.M)
	margin.add_theme_constant_override("margin_bottom", UiPalette.M)
	add_child(margin)
	var column := VBoxContainer.new()
	column.theme_type_variation = UiTheme.TIGHT_BOX
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(column)

	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.custom_minimum_size = Vector2(0.0, STAGE_HEIGHT)
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage.resized.connect(_place_sprite)
	column.add_child(_stage)
	if role == Roles.PANTHER:
		_visual = PantherVisual.new()
	else:
		_visual = ClouseauVisual.new()
	_visual.set("sprite_scale", SPRITE_SCALE)
	_visual.set("look_dir", Vector2.DOWN)
	_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_stage.add_child(_visual)

	var name_label := UiTheme.label(title, UiTheme.HEADING_LABEL)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.add_theme_color_override("font_color", UiPalette.role_text_color(role))
	column.add_child(name_label)
	var goal_label := UiTheme.label(goal, UiTheme.MUTED_LABEL)
	goal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	goal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goal_label.custom_minimum_size.y = GOAL_HEIGHT  # two lines on every card, so the names line up
	column.add_child(goal_label)

	var chip_row := HBoxContainer.new()
	chip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(chip_row)
	_chip = UiTheme.label("", UiTheme.KEY_CAP_LABEL)
	_chip.visible = false
	chip_row.add_child(_chip)
	_place_sprite.call_deferred()


## The small key-cap chip at the bottom of the card ("" hides it).
func set_chip(chip_text: String) -> void:
	_chip.text = chip_text
	_chip.visible = chip_text != ""


## Select without sending `pressed` (the menu's role changed).
func set_selected(on: bool) -> void:
	set_pressed_no_signal(on)


func _place_sprite() -> void:
	if _visual != null and _stage != null:
		_visual.position = Vector2(_stage.size.x * 0.5, _stage.size.y - FEET_MARGIN)
