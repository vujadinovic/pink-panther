extends Control
## Design 3 widget: one line of feedback under a field or above the buttons (an error, a success, a
## hint). The label sits in a plain Control (not a container) so UiMotion.shake can move it. Hidden
## until a show_*() call. No class_name: preload this script.

## Room for one line of text (canvas px).
const LINE_HEIGHT: float = 48.0

var _label: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0.0, LINE_HEIGHT)
	visible = false
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_label)


## A red line with a cross (the symbol, not only the color) and the error sound + a shake.
func show_error(text: String, shake: bool = true) -> void:
	_show("✕ " + text, UiTheme.ERROR_LABEL)
	if shake:
		UiSfx.play(&"error")
		UiMotion.shake(_label)


## A green line with a check mark.
func show_success(text: String) -> void:
	_show("✓ " + text, UiTheme.SUCCESS_LABEL)


## A quiet grey line (never red: it is shown while the player is still typing).
func show_hint(text: String) -> void:
	_show(text, UiTheme.CAPTION_LABEL)


func clear() -> void:
	visible = false


func get_text() -> String:
	return _label.text


func _show(text: String, variation: StringName) -> void:
	_label.theme_type_variation = variation
	_label.text = text
	visible = true
