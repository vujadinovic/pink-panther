extends Control
## Main menu (NET-1): pick your character on one of two cards, then Local Game, Host or Join.
## Host and Join open a small panel below the buttons (your IP / the host's IP, status, Cancel).
## The port sits under "Advanced". The layout is built in code so the scene file stays tiny.
## Background and cards: scripts/ui/menu/menu_backdrop.gd, scripts/ui/menu/role_card.gd.

const PINK := Color("ff4fa8")
const TRENCH := Color("d8b26e")
const CREAM := Color("f4e9d8")
const DARK := Color("1b1020")
const FONT_SIZE: int = 34
const BUTTON_SIZE := Vector2(330.0, 88.0)

enum Page { HOME, HOST, JOIN }

var _panther_card: RoleCard
var _clouseau_card: RoleCard
var _local_button: Button
var _host_button: Button
var _join_button: Button
var _home_box: Control
var _host_box: Control
var _join_box: Control
var _host_info: Label
var _status_label: Label
var _ip_edit: LineEdit
var _connect_button: Button
var _port_edit: LineEdit
var _advanced_row: Control
var _map_preview: MapPreview
var _map_name: Label
var _map_prev: Button
var _map_next: Button
var _page: Page = Page.HOME


func _ready() -> void:
	_build()
	Net.status_changed.connect(_on_status_changed)
	Net.session_ended.connect(_on_session_ended.unbind(1))
	Net.session_ready.connect(_on_session_ready)
	_select_role(Roles.PANTHER)
	if not MapCatalog.has_map(MapCatalog.selected_id):
		MapCatalog.selected_id = MapCatalog.DEFAULT_ID
	_show_map()
	_show_page(Page.HOME)
	_status_label.text = Net.last_message
	_local_button.grab_focus.call_deferred()


func _build() -> void:
	add_child(MenuBackdrop.new())

	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.offset_top = 14.0
	column.alignment = BoxContainer.ALIGNMENT_BEGIN
	column.add_theme_constant_override("separation", 10)
	add_child(column)

	column.add_child(_label("PINK HEIST", 96, PINK, 22))
	column.add_child(_label("The Pink Panther  vs.  Inspector Clouseau", 36, CREAM, 8))
	column.add_child(_spacer(6.0))

	var cards := HBoxContainer.new()
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("separation", 48)
	column.add_child(cards)
	_panther_card = RoleCard.new()
	_panther_card.setup(Roles.PANTHER, PINK, "Steal the diamond and escape.")
	_panther_card.pressed.connect(_select_role.bind(Roles.PANTHER))
	cards.add_child(_panther_card)
	var vs := _label("VS", 64, CREAM, 14)
	vs.custom_minimum_size = Vector2(110.0, 0.0)
	cards.add_child(vs)
	_clouseau_card = RoleCard.new()
	_clouseau_card.setup(Roles.CLOUSEAU, TRENCH, "Catch the thief before time runs out.")
	_clouseau_card.pressed.connect(_select_role.bind(Roles.CLOUSEAU))
	cards.add_child(_clouseau_card)
	column.add_child(_spacer(4.0))

	# Map picker: < [preview + name] >. Maps come from MapCatalog (new ones appear by themselves).
	var map_row := _row()
	_map_prev = _button("<", _change_map.bind(-1), false)
	_map_prev.custom_minimum_size = Vector2(64.0, 64.0)
	map_row.add_child(_map_prev)
	var map_box := VBoxContainer.new()
	map_box.add_theme_constant_override("separation", 2)
	_map_preview = MapPreview.new()
	_map_preview.custom_minimum_size = Vector2(464.0, 108.0)
	map_box.add_child(_map_preview)
	_map_name = _label("", 26, CREAM, 6)
	map_box.add_child(_map_name)
	map_row.add_child(map_box)
	_map_next = _button(">", _change_map.bind(1), false)
	_map_next.custom_minimum_size = Vector2(64.0, 64.0)
	map_row.add_child(_map_next)
	column.add_child(map_row)
	column.add_child(_spacer(4.0))

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 36)
	column.add_child(buttons)
	_local_button = _button("Local Game", _on_local_pressed, true)
	_host_button = _button("Host", _on_host_pressed, true)
	_join_button = _button("Join", _on_join_pressed, true)
	for b: Button in [_local_button, _host_button, _join_button]:
		buttons.add_child(b)

	var panel_area := VBoxContainer.new()
	panel_area.custom_minimum_size = Vector2(0.0, 100.0)
	panel_area.add_theme_constant_override("separation", 6)
	column.add_child(panel_area)

	# HOME: what the buttons do.
	_home_box = _label("Pick your character. In a network game the other player gets the other one.", 26, CREAM, 6)
	panel_area.add_child(_home_box)

	# HOST: your IP for the other player, and Cancel.
	var host_row := _row()
	_host_info = _label("", 28, CREAM, 6)
	host_row.add_child(_host_info)
	host_row.add_child(_button("Cancel", _on_cancel_pressed, false))
	_host_box = host_row
	panel_area.add_child(host_row)

	# JOIN: the host's IP, Connect, Cancel.
	var join_row := _row()
	join_row.add_child(_label("Host IP:", 30, CREAM, 6))
	_ip_edit = _line_edit(Net.DEFAULT_IP, 320.0)
	_ip_edit.text_submitted.connect(_on_connect_pressed.unbind(1))
	join_row.add_child(_ip_edit)
	_connect_button = _button("Connect", _on_connect_pressed, false)
	join_row.add_child(_connect_button)
	join_row.add_child(_button("Cancel", _on_cancel_pressed, false))
	_join_box = join_row
	panel_area.add_child(join_row)

	_status_label = _label("", 26, Color("ffb3d6"), 6)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel_area.add_child(_status_label)

	# Advanced (port), bottom right above the floor strip.
	var advanced := HBoxContainer.new()
	advanced.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	advanced.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	advanced.grow_vertical = Control.GROW_DIRECTION_BEGIN
	advanced.offset_right = -24.0
	advanced.offset_bottom = -126.0
	advanced.alignment = BoxContainer.ALIGNMENT_END
	advanced.add_theme_constant_override("separation", 10)
	add_child(advanced)
	_advanced_row = HBoxContainer.new()
	_advanced_row.add_theme_constant_override("separation", 10)
	_advanced_row.add_child(_label("Port:", 24, CREAM, 6))
	_port_edit = _line_edit(str(Net.DEFAULT_PORT), 140.0)
	_port_edit.add_theme_font_size_override("font_size", 24)
	_advanced_row.add_child(_port_edit)
	_advanced_row.visible = false
	advanced.add_child(_advanced_row)
	var toggle := Button.new()
	toggle.text = "Advanced"
	toggle.flat = true
	toggle.add_theme_font_size_override("font_size", 24)
	toggle.add_theme_color_override("font_color", Color(CREAM, 0.6))
	toggle.pressed.connect(func() -> void: _advanced_row.visible = not _advanced_row.visible)
	advanced.add_child(toggle)


# --- Actions ------------------------------------------------------------------

func _on_local_pressed() -> void:
	Net.leave(false)
	# Both characters are played on this PC; the chosen one's view (camera, fog, HUD) comes first.
	# One game = a series of rounds (roles swap, a new map every round): MatchSeries.
	MatchSeries.start_local(_selected_role())
	var match_node := (load(Net.MATCH_SCENE) as PackedScene).instantiate() as Match
	match_node.start_view_role = String(_selected_role())
	get_tree().change_scene_to_node(match_node)


func _on_host_pressed() -> void:
	var error: Error = Net.host(_port(), _selected_role())
	if error != OK:
		_show_page(Page.HOME)
		return
	var addresses: PackedStringArray = Net.get_lan_addresses()
	var ip_text: String = ", ".join(addresses) if not addresses.is_empty() else "no network found"
	_host_info.text = "Your IP: %s   (port %d)" % [ip_text, _port()]
	_show_page(Page.HOST)


func _on_join_pressed() -> void:
	_status_label.text = "Type the IP the host sees on their screen."
	_show_page(Page.JOIN)
	_ip_edit.grab_focus()


func _on_connect_pressed() -> void:
	if Net.is_networked():
		return
	Net.join(_ip_edit.text, _port())
	_refresh()


func _on_cancel_pressed() -> void:
	Net.leave()
	_status_label.text = ""
	_show_page(Page.HOME)
	_host_button.grab_focus()


func _on_status_changed(text: String) -> void:
	_status_label.text = text
	_refresh()


func _on_session_ended() -> void:
	_refresh()


## Client: the host decided the roles. Show which character this computer plays.
func _on_session_ready() -> void:
	var role: StringName = Net.get_local_role()
	if role != &"":
		_panther_card.button_pressed = role == Roles.PANTHER
		_clouseau_card.button_pressed = role == Roles.CLOUSEAU
		_status_label.text = "Connected! You play as %s." % Roles.display_name(role)


## Step through the maps (wraps around).
func _change_map(step: int) -> void:
	var maps: Array[Dictionary] = MapCatalog.list_maps()
	var index: int = 0
	for i in maps.size():
		if maps[i]["id"] == MapCatalog.selected_id:
			index = i
	MapCatalog.selected_id = maps[posmod(index + step, maps.size())]["id"]
	_show_map()


func _show_map() -> void:
	var count: int = MapCatalog.list_maps().size()
	_map_preview.show_map(MapCatalog.get_map_path(MapCatalog.selected_id))
	if _page == Page.JOIN:
		_map_name.text = "Map: the host picks it"
	elif count > 1:
		_map_name.text = "Map: %s" % MapCatalog.get_map_name(MapCatalog.selected_id)
	else:
		_map_name.text = "Map: %s  (more maps coming)" % MapCatalog.get_map_name(MapCatalog.selected_id)


func _select_role(role: StringName) -> void:
	_panther_card.button_pressed = role == Roles.PANTHER
	_clouseau_card.button_pressed = role == Roles.CLOUSEAU


func _selected_role() -> StringName:
	return Roles.CLOUSEAU if _clouseau_card.button_pressed else Roles.PANTHER


func _show_page(page: Page) -> void:
	_page = page
	_home_box.visible = page == Page.HOME
	_host_box.visible = page == Page.HOST
	_join_box.visible = page == Page.JOIN
	_refresh()


func _refresh() -> void:
	var busy: bool = Net.is_networked()
	_local_button.disabled = busy
	_host_button.disabled = busy
	_join_button.disabled = busy
	_connect_button.disabled = busy
	_ip_edit.editable = not busy
	_port_edit.editable = not busy
	# The host picks the roles; a joining player gets the other one.
	_panther_card.disabled = busy or _page == Page.JOIN
	_clouseau_card.disabled = busy or _page == Page.JOIN
	var single_map: bool = MapCatalog.list_maps().size() < 2
	_map_prev.disabled = busy or _page == Page.JOIN or single_map
	_map_next.disabled = _map_prev.disabled
	_map_preview.modulate = Color(1, 1, 1, 0.5) if _page == Page.JOIN else Color.WHITE
	_show_map()


func _port() -> int:
	var port: int = _port_edit.text.strip_edges().to_int()
	return port if port > 0 and port < 65536 else Net.DEFAULT_PORT


# --- Widgets ------------------------------------------------------------------

func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	return row


func _spacer(height: float) -> Control:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, height)
	return spacer


func _label(text: String, font_size: int, color: Color, outline: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", DARK)
	label.add_theme_constant_override("outline_size", outline)
	return label


func _line_edit(text: String, width: float) -> LineEdit:
	var edit := LineEdit.new()
	edit.text = text
	edit.custom_minimum_size = Vector2(width, 0.0)
	edit.add_theme_font_size_override("font_size", 30)
	var box := _style(Color("231a33"), Color("8a6aa8"), 3)
	edit.add_theme_stylebox_override("normal", box)
	edit.add_theme_stylebox_override("focus", _style(Color("231a33"), PINK, 3))
	edit.add_theme_stylebox_override("read_only", _style(Color("1a1426"), Color("4a3a5e"), 3))
	return edit


## main = a big pink button; otherwise a smaller dark one (Cancel, Connect).
func _button(text: String, action: Callable, main: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_ALL
	button.custom_minimum_size = BUTTON_SIZE if main else Vector2(180.0, 64.0)
	button.add_theme_font_size_override("font_size", FONT_SIZE if main else 28)
	var bg: Color = PINK if main else Color("3a2b52")
	button.add_theme_stylebox_override("normal", _style(bg, DARK, 4))
	button.add_theme_stylebox_override("hover", _style(bg.lightened(0.15), DARK, 4))
	button.add_theme_stylebox_override("pressed", _style(bg.darkened(0.2), DARK, 4))
	button.add_theme_stylebox_override("focus", _style(Color(0, 0, 0, 0), CREAM, 3))
	button.add_theme_stylebox_override("disabled", _style(Color("3a3046"), Color("2a2236"), 4))
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_focus_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", CREAM)
	button.add_theme_color_override("font_disabled_color", Color(CREAM, 0.35))
	button.add_theme_color_override("font_outline_color", DARK)
	button.add_theme_constant_override("outline_size", 8)
	button.pressed.connect(action)
	# A small lift on hover / focus.
	button.resized.connect(func() -> void: button.pivot_offset = button.size * 0.5)
	button.mouse_entered.connect(_bump.bind(button, 1.06))
	button.mouse_exited.connect(_bump.bind(button, 1.0))
	button.focus_entered.connect(_bump.bind(button, 1.06))
	button.focus_exited.connect(_bump.bind(button, 1.0))
	return button


func _bump(button: Button, target: float) -> void:
	if button.disabled and target > 1.0:
		return
	var tween: Tween = button.create_tween()
	tween.tween_property(button, "scale", Vector2(target, target), 0.1)


func _style(bg: Color, border: Color, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(14)
	box.content_margin_left = 18.0
	box.content_margin_right = 18.0
	box.content_margin_top = 6.0
	box.content_margin_bottom = 6.0
	return box
