class_name D3JoinScreen
extends D3Screen
## Design 3 menu: the JOIN screen. The host's IP in one big field, prefilled with the last one. The
## format is checked while typing, quietly (a grey hint, never red); CONNECT is off until the address
## is complete. Enter in the field = CONNECT. Keyboard: the field has the focus; Down reaches the
## buttons; Esc = BACK.

const D3Notice := preload("res://scripts/ui/menu/design3/widgets/d3_notice.gd")

const HINT: String = "Four numbers, like 192.168.1.20"

var _field: LineEdit
var _hint: Control
var _error: Control
var _back: Button
var _connect: Button
var _last_status: String = ""


func build() -> void:
	var margin := make_margin()
	var column := VBoxContainer.new()
	column.theme_type_variation = UiTheme.SECTION_BOX
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(column)

	var header := VBoxContainer.new()
	header.theme_type_variation = UiTheme.TIGHT_BOX
	column.add_child(header)
	var title := UiTheme.label("JOIN A LAN GAME", UiTheme.TITLE_LABEL)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_child(title)
	var caption := UiTheme.label("Type the IP the host sees on their screen.", UiTheme.MUTED_LABEL)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_child(caption)

	var card := PanelContainer.new()
	card.theme_type_variation = UiTheme.CARD_PANEL
	card.custom_minimum_size.x = 900.0
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(card)
	var inner := VBoxContainer.new()
	inner.theme_type_variation = UiTheme.TIGHT_BOX
	card.add_child(inner)
	_field = LineEdit.new()
	_field.theme_type_variation = UiTheme.BIG_LINE_EDIT
	_field.placeholder_text = "192.168.1.20"
	_field.max_length = 64
	_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_field.keep_editing_on_text_submit = true
	_field.text_changed.connect(_on_text_changed)
	_field.text_submitted.connect(func(_text: String) -> void: _connect_now())
	inner.add_child(_field)
	_hint = D3Notice.new()
	inner.add_child(_hint)
	_error = D3Notice.new()
	inner.add_child(_error)
	var help := UiTheme.label("Both computers must be on the same Wi-Fi.", UiTheme.MUTED_LABEL)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inner.add_child(help)

	# CONNECT under the card's center, BACK quietly under it (a side-by-side row looked off-center).
	var buttons := VBoxContainer.new()
	buttons.theme_type_variation = UiTheme.TIGHT_BOX
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(buttons)
	_connect = UiTheme.button("CONNECT", UiTheme.PRIMARY_BUTTON)
	_connect.custom_minimum_size.x = 480.0
	_connect.pressed.connect(_connect_now)
	buttons.add_child(_connect)
	_back = UiTheme.button("BACK", UiTheme.GHOST_BUTTON, &"back")
	_back.pressed.connect(func() -> void: menu.back())
	buttons.add_child(_back)

	_field.focus_neighbor_bottom = _connect.get_path()
	_connect.focus_neighbor_bottom = _back.get_path()
	_back.focus_neighbor_top = _connect.get_path()
	_connect.focus_neighbor_top = _field.get_path()
	menu.status_changed.connect(func(text: String) -> void: _last_status = text)


func on_enter(_data: Dictionary) -> void:
	var last: String = UiSettings.get_last_ip()
	if last != "":
		_field.text = last
	_field.caret_column = _field.text.length()
	_error.call("clear")
	_validate()
	UiMotion.stagger([_field, _hint, _connect])


func get_first_focus() -> Control:
	return _field


# --- Internals -----------------------------------------------------------------------------------

func _on_text_changed(_text: String) -> void:
	_error.call("clear")
	_validate()


## The grey hint turns into a green "Looks right" when the address is complete.
func _validate() -> void:
	var address: String = D3Menu.clean_ip(_field.text)
	var valid: bool = D3Menu.is_valid_ip(address)
	_connect.disabled = not valid
	if valid:
		_hint.call("show_success", "Looks right")
	else:
		_hint.call("show_hint", HINT)


func _connect_now() -> void:
	var address: String = D3Menu.clean_ip(_field.text)
	if not D3Menu.is_valid_ip(address):
		return
	_error.call("clear")
	_last_status = ""
	if menu.start_join(address):
		return
	_error.call("show_error", _last_status if _last_status != "" else "Could not start the connection.")
