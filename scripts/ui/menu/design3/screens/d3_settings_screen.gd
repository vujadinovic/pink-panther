class_name D3SettingsScreen
extends D3Screen
## Design 3 menu: the SETTINGS screen. One sheet with rows (label left, control right): NAME, VOLUME,
## FULL SCREEN, REDUCE MOTION, and under ADVANCED the PORT. Every change is saved at once
## (PlayerProfile for the name, UiSettings for the rest); DONE goes back. Esc = back.

const SHEET_WIDTH: float = 960.0
const LABEL_WIDTH: float = 280.0
const VALUE_WIDTH: float = 110.0
const TOGGLE_WIDTH: float = 200.0
const VOLUME_STEP: float = 5.0
const PORT_CAPTION: String = "Both computers must use the same port. Default 7777."
const PORT_LOCKED_CAPTION: String = "Leave the game to change the port."
const PORT_ERROR_CAPTION: String = "Use a number from 1 to 65535."

var _title: Label
var _name_edit: LineEdit
var _volume: HSlider
var _volume_value: Label
var _fullscreen: CheckButton
var _reduce_motion: CheckButton
var _port_widgets: Array[Control] = []
var _port_edit: LineEdit
var _port_caption: Label
var _advanced: Button
var _advanced_open: bool = false
var _done: Button


func build() -> void:
	var margin := make_margin()
	var column := VBoxContainer.new()
	column.theme_type_variation = UiTheme.SECTION_BOX
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(column)

	_title = UiTheme.label("SETTINGS", UiTheme.TITLE_LABEL)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)

	var sheet := PanelContainer.new()
	sheet.theme_type_variation = UiTheme.SHEET_PANEL
	sheet.custom_minimum_size.x = SHEET_WIDTH
	sheet.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(sheet)
	var body := VBoxContainer.new()
	body.theme_type_variation = UiTheme.SECTION_BOX
	sheet.add_child(body)

	var grid := GridContainer.new()
	grid.columns = 2
	body.add_child(grid)

	# NAME
	_name_edit = LineEdit.new()
	_name_edit.max_length = PlayerProfile.MAX_LENGTH
	_name_edit.placeholder_text = "Type your name"  # an empty name plays as PlayerProfile.DEFAULT_NAME
	_name_edit.text_changed.connect(_on_name_changed)
	_name_edit.text_submitted.connect(func(_text: String) -> void: _volume.grab_focus())
	_add_row(grid, "NAME", _name_edit, "Your rival sees this name.")

	# VOLUME
	var volume_row := HBoxContainer.new()
	_volume = HSlider.new()
	_volume.min_value = 0.0
	_volume.max_value = 100.0
	_volume.step = VOLUME_STEP
	_volume.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_volume.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_volume.custom_minimum_size.y = UiPalette.TARGET_MIN
	_volume.value_changed.connect(_on_volume_changed)
	volume_row.add_child(_volume)
	_volume_value = UiTheme.label("", UiTheme.SUBHEADING_LABEL)
	_volume_value.custom_minimum_size.x = VALUE_WIDTH
	_volume_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	volume_row.add_child(_volume_value)
	_add_row(grid, "VOLUME", volume_row)

	# FULL SCREEN
	_fullscreen = _make_toggle()
	_fullscreen.toggled.connect(_on_fullscreen_toggled)
	_add_row(grid, "FULL SCREEN", _fullscreen)

	# REDUCE MOTION
	_reduce_motion = _make_toggle()
	_reduce_motion.toggled.connect(_on_reduce_motion_toggled)
	_add_row(grid, "REDUCE MOTION", _reduce_motion, "Fewer animations in the menus.")

	# PORT (under ADVANCED)
	_port_edit = LineEdit.new()
	_port_edit.max_length = 5
	_port_edit.placeholder_text = str(UiSettings.DEFAULT_PORT)
	_port_edit.text_changed.connect(_on_port_changed)
	_port_edit.focus_exited.connect(_on_port_focus_exited)
	_port_edit.text_submitted.connect(func(_text: String) -> void: _port_edit.release_focus())
	_port_caption = _add_row(grid, "PORT", _port_edit, PORT_CAPTION)

	# The bottom of the sheet: ADVANCED on the left, DONE (the pink one) on the right.
	var bottom := HBoxContainer.new()
	body.add_child(bottom)
	_advanced = UiTheme.button("ADVANCED", UiTheme.GHOST_BUTTON)
	_advanced.pressed.connect(_toggle_advanced)
	bottom.add_child(_advanced)
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(spacer)
	_done = UiTheme.button("DONE", UiTheme.PRIMARY_BUTTON)
	_done.custom_minimum_size.x = 280.0
	_done.pressed.connect(func() -> void: menu.back())
	bottom.add_child(_done)

	_set_advanced(false)


func on_enter(_data: Dictionary) -> void:
	_name_edit.text = PlayerProfile.get_player_name()
	var percent: float = roundf(UiSettings.get_volume() * 100.0 / VOLUME_STEP) * VOLUME_STEP
	_volume.set_value_no_signal(percent)
	_show_volume(percent)
	_fullscreen.set_pressed_no_signal(UiSettings.get_fullscreen())
	_show_toggle(_fullscreen)
	_reduce_motion.set_pressed_no_signal(UiSettings.get_reduce_motion())
	_show_toggle(_reduce_motion)
	_port_edit.text = str(UiSettings.get_port())
	var locked: bool = menu.is_session_active()
	_port_edit.editable = not locked
	_show_port_caption(PORT_LOCKED_CAPTION if locked else PORT_CAPTION, false)
	_set_advanced(false)


func get_first_focus() -> Control:
	return _name_edit


# --- Rows ------------------------------------------------------------------------------------

## A label on the left, the control on the right, an optional caption under the control. The row's
## cells are added to `grid`; returns the caption label (or null).
func _add_row(grid: GridContainer, text: String, control: Control, caption: String = "") -> Label:
	var label := UiTheme.label(text, UiTheme.SUBHEADING_LABEL)
	label.custom_minimum_size = Vector2(LABEL_WIDTH, UiPalette.TARGET_MIN)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	grid.add_child(label)
	var cell := VBoxContainer.new()
	cell.theme_type_variation = UiTheme.TIGHT_BOX
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.custom_minimum_size.y = maxf(control.custom_minimum_size.y, UiPalette.TARGET_MIN)
	cell.add_child(control)
	var caption_label: Label = null
	if caption != "":
		caption_label = UiTheme.label(caption, UiTheme.CAPTION_LABEL)
		caption_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cell.add_child(caption_label)
	grid.add_child(cell)
	if control == _port_edit:
		_port_widgets = [label, cell]
	return caption_label


func _make_toggle() -> CheckButton:
	var toggle := CheckButton.new()
	toggle.focus_mode = Control.FOCUS_ALL
	toggle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	toggle.custom_minimum_size.x = TOGGLE_WIDTH
	UiMotion.wire_button(toggle)
	return toggle


## "ON" / "OFF" as a word, so the state never depends on color alone.
func _show_toggle(toggle: CheckButton) -> void:
	toggle.text = "ON" if toggle.button_pressed else "OFF"


func _show_volume(percent: float) -> void:
	_volume_value.text = "%d%%" % int(percent)


func _show_port_caption(text: String, is_error: bool) -> void:
	_port_caption.text = text
	_port_caption.theme_type_variation = UiTheme.ERROR_LABEL if is_error else UiTheme.CAPTION_LABEL


# --- Changes ---------------------------------------------------------------------------------

func _on_name_changed(text: String) -> void:
	PlayerProfile.set_player_name(text)


func _on_volume_changed(percent: float) -> void:
	UiSettings.set_volume(percent / 100.0)
	_show_volume(percent)
	UiSfx.play(&"hover")


func _on_fullscreen_toggled(on: bool) -> void:
	UiSettings.set_fullscreen(on)
	_show_toggle(_fullscreen)


func _on_reduce_motion_toggled(on: bool) -> void:
	UiSettings.set_reduce_motion(on)
	_show_toggle(_reduce_motion)


## Numbers only; a valid port (1..65535) is saved while typing, anything else shows a hint.
func _on_port_changed(text: String) -> void:
	var digits: String = ""
	for i in text.length():
		var ch: String = text.substr(i, 1)
		if ch >= "0" and ch <= "9":
			digits += ch
	if digits != text:
		var caret: int = _port_edit.caret_column
		_port_edit.text = digits
		_port_edit.caret_column = mini(caret, digits.length())
	var port: int = int(digits) if digits != "" else 0
	if port >= 1 and port <= 65535:
		UiSettings.set_port(port)
		_show_port_caption(PORT_CAPTION, false)
	else:
		_show_port_caption(PORT_ERROR_CAPTION, true)
		if digits != "":
			UiSfx.play(&"error")


## Leaving the field with a bad number puts the saved port back.
func _on_port_focus_exited() -> void:
	var port: int = int(_port_edit.text) if _port_edit.text.is_valid_int() else 0
	if port < 1 or port > 65535:
		_port_edit.text = str(UiSettings.get_port())
		_show_port_caption(PORT_LOCKED_CAPTION if menu.is_session_active() else PORT_CAPTION, false)


func _toggle_advanced() -> void:
	_set_advanced(not _advanced_open)


func _set_advanced(open: bool) -> void:
	_advanced_open = open
	for widget: Control in _port_widgets:
		widget.visible = open
	_advanced.text = "HIDE ADVANCED" if open else "ADVANCED"
	_set_focus_chain()


## Up / down walk NAME, VOLUME, FULL SCREEN, REDUCE MOTION, (PORT), ADVANCED, DONE, and wrap around.
func _set_focus_chain() -> void:
	var chain: Array[Control] = [_name_edit, _volume, _fullscreen, _reduce_motion]
	if _advanced_open:
		chain.append(_port_edit)
	chain.append(_advanced)
	chain.append(_done)
	for i in chain.size():
		var current: Control = chain[i]
		var above: Control = chain[posmod(i - 1, chain.size())]
		var below: Control = chain[posmod(i + 1, chain.size())]
		current.focus_neighbor_top = current.get_path_to(above)
		current.focus_neighbor_bottom = current.get_path_to(below)
		current.focus_next = current.get_path_to(below)
		current.focus_previous = current.get_path_to(above)
	_advanced.focus_neighbor_right = _advanced.get_path_to(_done)
	_done.focus_neighbor_left = _done.get_path_to(_advanced)
	# Toggles and fields have nothing beside them: left / right stay put.
	for c: Control in [_name_edit, _fullscreen, _reduce_motion, _port_edit]:
		c.focus_neighbor_left = c.get_path_to(c)
		c.focus_neighbor_right = c.get_path_to(c)
