extends Control
## Main menu (NET-1): local game, Host, Join. Shows this computer's LAN IP and the connection status.
## The layout is built in code so the scene file stays tiny.

const FONT_SIZE: int = 36
const TITLE_SIZE: int = 72
const FIELD_WIDTH: float = 420.0

var _map_option: OptionButton
var _role_option: OptionButton
var _port_edit: LineEdit
var _ip_edit: LineEdit
var _status_label: Label
var _cancel_button: Button
var _host_button: Button
var _join_button: Button


func _ready() -> void:
	_build()
	Net.status_changed.connect(_on_status_changed)
	Net.session_ended.connect(_on_session_ended.unbind(1))
	_status_label.text = Net.last_message if Net.last_message != "" else "Not connected."
	_refresh_buttons()


func _build() -> void:
	var background := ColorRect.new()
	background.color = Color("1b1020")
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -560.0
	box.offset_right = 560.0
	box.offset_top = -460.0
	box.offset_bottom = 460.0
	box.add_theme_constant_override("separation", 20)
	add_child(box)

	var title := _label("PINK HEIST MP", TITLE_SIZE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var map_row := _row(box, "Map:")
	_map_option = OptionButton.new()
	_map_option.add_theme_font_size_override("font_size", FONT_SIZE)
	_map_option.custom_minimum_size = Vector2(FIELD_WIDTH + 300.0, 0.0)
	for map_id: StringName in MapCatalog.get_ids():
		_map_option.add_item(MapCatalog.get_display_name(map_id))
		_map_option.set_item_metadata(_map_option.item_count - 1, map_id)
		if map_id == MapCatalog.selected_id:
			_map_option.select(_map_option.item_count - 1)
	_map_option.item_selected.connect(_on_map_selected)
	map_row.add_child(_map_option)
	box.add_child(_label("The host picks the map; a joining player gets the host's map.", 26))

	box.add_child(_button("Local game (1 PC)", _on_local_pressed))
	box.add_child(HSeparator.new())

	var role_row := _row(box, "Host plays:")
	_role_option = OptionButton.new()
	_role_option.add_theme_font_size_override("font_size", FONT_SIZE)
	_role_option.add_item(Roles.display_name(Roles.PANTHER))
	_role_option.add_item(Roles.display_name(Roles.CLOUSEAU))
	_role_option.custom_minimum_size = Vector2(FIELD_WIDTH, 0.0)
	role_row.add_child(_role_option)

	var port_row := _row(box, "Port:")
	_port_edit = _line_edit(str(Net.DEFAULT_PORT))
	port_row.add_child(_port_edit)

	_host_button = _button("Host (this PC is the server)", _on_host_pressed)
	box.add_child(_host_button)
	var addresses: PackedStringArray = Net.get_lan_addresses()
	var ip_text: String = ", ".join(addresses) if not addresses.is_empty() else "no network found"
	box.add_child(_label("This PC's IP (tell it to the other player): " + ip_text, 28))
	box.add_child(HSeparator.new())

	var ip_row := _row(box, "Host IP:")
	_ip_edit = _line_edit(Net.DEFAULT_IP)
	ip_row.add_child(_ip_edit)
	_join_button = _button("Join", _on_join_pressed)
	box.add_child(_join_button)

	_cancel_button = _button("Cancel", _on_cancel_pressed)
	box.add_child(_cancel_button)

	_status_label = _label("", 30)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.custom_minimum_size = Vector2(1100.0, 0.0)
	box.add_child(_status_label)


func _on_map_selected(index: int) -> void:
	MapCatalog.select(_map_option.get_item_metadata(index))


func _on_local_pressed() -> void:
	Net.leave(false)
	get_tree().change_scene_to_file(Net.MATCH_SCENE)


func _on_host_pressed() -> void:
	var role: StringName = Roles.PANTHER if _role_option.selected == 0 else Roles.CLOUSEAU
	Net.host(_port(), role)
	_refresh_buttons()


func _on_join_pressed() -> void:
	Net.join(_ip_edit.text, _port())
	_refresh_buttons()


func _on_cancel_pressed() -> void:
	Net.leave()
	_status_label.text = "Not connected."
	_refresh_buttons()


func _on_status_changed(text: String) -> void:
	_status_label.text = text
	_refresh_buttons()


func _on_session_ended() -> void:
	_refresh_buttons()


func _refresh_buttons() -> void:
	var busy: bool = Net.is_networked()
	_host_button.disabled = busy
	_join_button.disabled = busy
	_cancel_button.visible = busy


func _port() -> int:
	var port: int = _port_edit.text.strip_edges().to_int()
	return port if port > 0 and port < 65536 else Net.DEFAULT_PORT


func _row(parent: Container, caption: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var label := _label(caption, FONT_SIZE)
	label.custom_minimum_size = Vector2(260.0, 0.0)
	row.add_child(label)
	parent.add_child(row)
	return row


func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	return label


func _line_edit(text: String) -> LineEdit:
	var edit := LineEdit.new()
	edit.text = text
	edit.custom_minimum_size = Vector2(FIELD_WIDTH, 0.0)
	edit.add_theme_font_size_override("font_size", FONT_SIZE)
	return edit


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, 72.0)
	button.add_theme_font_size_override("font_size", FONT_SIZE)
	button.pressed.connect(action)
	return button
