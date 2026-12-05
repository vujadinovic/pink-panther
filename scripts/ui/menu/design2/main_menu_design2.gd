extends Control
## Main menu, design 2 ("Case File", mockup docs/dizajn2.png). Same functions as
## scripts/net/session/main_menu.gd: pick your character on one of two photos, pick the map, then
## Single Player (= Local Game), Host PvP or Join PvP. Host and Join show their details in the
## notes on the left (your IP / the host's IP, Connect, Cancel, status). The port sits under
## "Advanced" (bottom right of the folder). Only the look is new; every Net call is the same.
## Laid out in code on the 1920x1080 design canvas (the project's internal resolution).

enum Page { HOME, HOST, JOIN }

const FOLDER_AT := Vector2(760.0, 58.0)
const CARDS_Y: float = 86.0
const MAP_Y: float = 516.0
const BUTTONS_Y: float = 761.0
const UNLOCK_Y: float = 701.0
const UNLOCK_SIZE := Vector2(290.0, 50.0)
const BUTTON_HEIGHT: float = 130.0
const NOTES_AT := Vector2(110.0, 752.0)
const NOTES_WIDTH: float = 540.0

var _panther_card: D2RoleCard
var _clouseau_card: D2RoleCard
var _local_button: D2ActionButton
var _host_button: D2ActionButton
var _join_button: D2ActionButton
var _map: D2MapBlueprint
var _steps: D2Steps
var _notes: VBoxContainer
var _notes_bar: ColorRect
var _home_box: Control
var _host_box: Control
var _join_box: Control
var _host_info: Label
var _status_label: Label
var _ip_edit: LineEdit
var _connect_button: Button
var _port_edit: LineEdit
var _name_edit: LineEdit
var _advanced_row: Control
var _page: Page = Page.HOME
## Paid maps (MapCatalog.PAID_MAPS): the button under the map, the open donation dialog (null = none)
## and the client that asks the server what this computer has already unlocked.
var _unlock_button: Button
var _paywall: PaywallDialog
var _payments: PaymentClient


func _ready() -> void:
	_build()
	Net.status_changed.connect(_on_status_changed)
	Net.session_ended.connect(_on_session_ended.unbind(1))
	Net.session_ready.connect(_on_session_ready)
	_select_role(Roles.PANTHER)
	if not MapCatalog.has_map(MapCatalog.selected_id):
		MapCatalog.selected_id = MapCatalog.DEFAULT_ID
	_show_page(Page.HOME)
	_status_label.text = Net.last_message
	_status_label.visible = _status_label.text != ""
	_local_button.grab_focus.call_deferred()
	# A map paid for while the game was closed gets unlocked now (silent if the server is down).
	_payments = PaymentClient.new()
	add_child(_payments)
	_payments.unlocks_refreshed.connect(_refresh.unbind(1))
	_payments.refresh_unlocks()


func _build() -> void:
	add_child(D2Backdrop.new())
	_build_left()
	_build_folder()


# --- Left: title, steps, notes -------------------------------------------------

func _build_left() -> void:
	var case_no := D2Style.label("CASE FILE · THE PINK DIAMOND", D2Style.MONO, 22, Color(D2Style.PINK_SOFT, 0.85), 6)
	D2Style.place(case_no, Vector2(110.0, 66.0))
	add_child(case_no)

	var pink := _title_label("PINK", D2Style.PINK, Color("4a1233"))
	D2Style.place(pink, Vector2(104.0, 86.0))
	add_child(pink)
	var heist := _title_label("HEIST", D2Style.CREAM, Color("3a2b1a"))
	D2Style.place(heist, Vector2(104.0, 201.0))
	add_child(heist)

	var tagline := D2Style.label("One thief. One inspector. One diamond.", D2Style.SERIF_ITALIC, 30, Color(D2Style.CREAM, 0.8))
	D2Style.place(tagline, Vector2(110.0, 360.0))
	add_child(tagline)

	_steps = D2Steps.new()
	D2Style.place(_steps, Vector2(110.0, 470.0))
	add_child(_steps)

	_notes_bar = ColorRect.new()
	_notes_bar.color = D2Style.PINK
	_notes_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	D2Style.place(_notes_bar, NOTES_AT, Vector2(4.0, 60.0))
	add_child(_notes_bar)
	_notes = VBoxContainer.new()
	_notes.add_theme_constant_override("separation", 12)
	D2Style.place(_notes, NOTES_AT + Vector2(22.0, 0.0), Vector2(NOTES_WIDTH, 0.0))
	_notes.resized.connect(func() -> void: _notes_bar.size.y = _notes.size.y)
	add_child(_notes)

	# HOME: what the choice means.
	_home_box = _notes_label("In a PvP game the other player gets the other character.", D2Style.MONO, 21,
			Color(D2Style.CREAM, 0.6))
	_notes.add_child(_home_box)

	# HOST: your IP for the other player, and Cancel.
	var host_box := VBoxContainer.new()
	host_box.add_theme_constant_override("separation", 8)
	host_box.add_child(_notes_label("GIVE THE OTHER PLAYER YOUR IP:", D2Style.MONO_BOLD, 19, Color(D2Style.CREAM, 0.6)))
	_host_info = _notes_label("", D2Style.MONO_BOLD, 28, D2Style.CREAM)
	host_box.add_child(_host_info)
	host_box.add_child(_left_aligned(_small_button("CANCEL", _on_cancel_pressed)))
	_host_box = host_box
	_notes.add_child(host_box)

	# JOIN: the host's IP, Connect, Cancel.
	var join_box := VBoxContainer.new()
	join_box.add_theme_constant_override("separation", 8)
	join_box.add_child(_notes_label("HOST IP:", D2Style.MONO_BOLD, 19, Color(D2Style.CREAM, 0.6)))
	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 10)
	_ip_edit = _line_edit(Net.DEFAULT_IP, 236.0, 24)
	_ip_edit.text_submitted.connect(_on_connect_pressed.unbind(1))
	join_row.add_child(_ip_edit)
	_connect_button = _small_button("CONNECT", _on_connect_pressed)
	join_row.add_child(_connect_button)
	join_row.add_child(_small_button("CANCEL", _on_cancel_pressed))
	join_box.add_child(join_row)
	_join_box = join_box
	_notes.add_child(join_box)

	_status_label = _notes_label("", D2Style.MONO, 21, D2Style.PINK_SOFT)
	_notes.add_child(_status_label)


func _title_label(text: String, color: Color, shadow: Color) -> Label:
	var label := D2Style.label(text, D2Style.BLACK, 128, color, -2)
	label.add_theme_color_override("font_shadow_color", shadow)
	label.add_theme_constant_override("shadow_offset_x", 6)
	label.add_theme_constant_override("shadow_offset_y", 6)
	return label


func _notes_label(text: String, font: Font, font_size: int, color: Color) -> Label:
	var label := D2Style.label(text, font, font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(NOTES_WIDTH, 0.0)
	label.add_theme_constant_override("line_spacing", 6)
	return label


# --- Right: the case file --------------------------------------------------------

func _build_folder() -> void:
	var folder := D2Folder.new()
	D2Style.place(folder, FOLDER_AT)
	add_child(folder)
	folder.rotation_degrees = 0.6
	var who_header: Label = folder.add_header("01 · WHO ARE YOU?", 40.0)
	folder.add_header("02 · SCENE OF THE CRIME", 470.0)
	folder.add_header("03 · HOW DO YOU PLAY?", 715.0)

	_build_name_field(folder, who_header)

	_panther_card = D2RoleCard.new()
	_panther_card.setup(Roles.PANTHER, "THE THIEF", "PINK PANTHER", "Steal the diamond and escape.")
	_panther_card.position = Vector2(76.0, CARDS_Y)
	_panther_card.rotation_degrees = -2.2
	_panther_card.pressed.connect(_select_role.bind(Roles.PANTHER))
	folder.add_child(_panther_card)
	_clouseau_card = D2RoleCard.new()
	_clouseau_card.setup(Roles.CLOUSEAU, "THE INSPECTOR", "INSP. CLOUSEAU", "Catch the thief before time runs out.")
	_clouseau_card.position = Vector2(D2Folder.FOLDER_SIZE.x - D2Folder.MARGIN - 20.0 - D2RoleCard.CARD_SIZE.x, CARDS_Y)
	_clouseau_card.rotation_degrees = 1.8
	_clouseau_card.pressed.connect(_select_role.bind(Roles.CLOUSEAU))
	folder.add_child(_clouseau_card)
	folder.add_child(_versus_badge(Vector2(D2Folder.FOLDER_SIZE.x * 0.5, CARDS_Y + 181.0)))

	_map = D2MapBlueprint.new()
	_map.position = Vector2(D2Folder.MARGIN, MAP_Y)
	folder.add_child(_map)
	_map.step_requested.connect(_change_map)
	# Under the blueprint, over the end of the next header's line; shown only for a locked paid map.
	_unlock_button = _small_button("DONATE TO UNLOCK", _on_unlock_pressed)
	_unlock_button.add_theme_font_size_override("font_size", 18)
	D2Style.place(_unlock_button, Vector2(D2Folder.FOLDER_SIZE.x - D2Folder.MARGIN - UNLOCK_SIZE.x, UNLOCK_Y), UNLOCK_SIZE)
	folder.add_child(_unlock_button)

	# Buttons: Single Player a bit wider (it is the main one).
	var inner: float = D2Folder.FOLDER_SIZE.x - D2Folder.MARGIN * 2.0
	var gap: float = 22.0
	var unit: float = (inner - gap * 2.0) / 3.25
	_local_button = _action_button("SINGLE PLAYER", "both on this PC", D2ActionButton.Icon.MONITOR, true, Color.WHITE)
	_host_button = _action_button("HOST PVP", "open a LAN game", D2ActionButton.Icon.WIFI, false, D2Style.PINK)
	_join_button = _action_button("JOIN PVP", "type the host IP", D2ActionButton.Icon.ENTER, false, D2Style.TRENCH)
	var x: float = D2Folder.MARGIN
	for b: D2ActionButton in [_local_button, _host_button, _join_button]:
		var width: float = unit * (1.25 if b == _local_button else 1.0)
		D2Style.place(b, Vector2(x, BUTTONS_Y), Vector2(width, BUTTON_HEIGHT))
		folder.add_child(b)
		x += width + gap
	_local_button.pressed.connect(_on_local_pressed)
	_host_button.pressed.connect(_on_host_pressed)
	_join_button.pressed.connect(_on_join_pressed)

	# Advanced (port), bottom right of the folder.
	var bottom_y: float = D2Folder.FOLDER_SIZE.y - 50.0
	_advanced_row = HBoxContainer.new()
	_advanced_row.add_theme_constant_override("separation", 10)
	_advanced_row.add_child(D2Style.label("PORT", D2Style.MONO_BOLD, 18, D2Style.PAPER_BROWN, 2))
	_port_edit = _line_edit(str(Net.DEFAULT_PORT), 120.0, 18)
	_port_edit.add_theme_color_override("font_color", D2Style.INK)
	_port_edit.add_theme_stylebox_override("normal", _edit_box(Color("fffaf0"), D2Style.PAPER_BROWN))
	_port_edit.add_theme_stylebox_override("focus", _edit_box(Color("fffaf0"), D2Style.PINK))
	_advanced_row.add_child(_port_edit)
	_advanced_row.visible = false
	D2Style.place(_advanced_row, Vector2(640.0, bottom_y - 2.0))
	folder.add_child(_advanced_row)
	var toggle := Button.new()
	toggle.text = "ADVANCED ▾"
	toggle.flat = true
	toggle.focus_mode = Control.FOCUS_ALL
	toggle.add_theme_font_override("font", D2Style.spaced(D2Style.MONO, 2))
	toggle.add_theme_font_size_override("font_size", 18)
	for key: String in ["font_color", "font_focus_color", "font_pressed_color"]:
		toggle.add_theme_color_override(key, D2Style.PAPER_BROWN)
	toggle.add_theme_color_override("font_hover_color", D2Style.PINK_INK)
	toggle.pressed.connect(func() -> void:
		_advanced_row.visible = not _advanced_row.visible
		toggle.text = "ADVANCED ▴" if _advanced_row.visible else "ADVANCED ▾")
	D2Style.place(toggle, Vector2(D2Folder.FOLDER_SIZE.x - D2Folder.MARGIN - 160.0, bottom_y), Vector2(160.0, 36.0))
	folder.add_child(toggle)

	# The steps on the left follow where the player is.
	for card: Control in [_panther_card, _clouseau_card]:
		_follow_step(card, 0)
	for arrow: Control in [_map.prev_button, _map.next_button]:
		_follow_step(arrow, 1)
	for b: Control in [_local_button, _host_button, _join_button]:
		_follow_step(b, 2)


func _follow_step(control: Control, step: int) -> void:
	control.mouse_entered.connect(func() -> void: _steps.current = step)
	control.focus_entered.connect(func() -> void: _steps.current = step)


func _versus_badge(center: Vector2) -> Control:
	var badge := Control.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	D2Style.place(badge, center - Vector2(43.0, 43.0), Vector2(86.0, 86.0))
	badge.pivot_offset = Vector2(43.0, 43.0)
	badge.rotation_degrees = -6.0
	badge.draw.connect(func() -> void:
		badge.draw_circle(Vector2(43.0, 49.0), 43.0, Color(0, 0, 0, 0.3))
		badge.draw_circle(Vector2(43.0, 43.0), 43.0, D2Style.INK)
		var text_size: Vector2 = D2Style.BLACK.get_string_size("VS", HORIZONTAL_ALIGNMENT_LEFT, -1, 32)
		badge.draw_string(D2Style.BLACK, Vector2(43.0 - text_size.x * 0.5, 55.0), "VS",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 32, D2Style.PAPER))
	return badge


# --- Actions (the same as scripts/net/session/main_menu.gd) ----------------------

func _on_local_pressed() -> void:
	if MapCatalog.is_locked(MapCatalog.selected_id):
		_open_paywall()
		return
	ABTest.log_event(&"menu_click", {"button": "local"})  # A/B test (scripts/ab/)
	Net.leave(false)
	# Both characters are played on this PC; the chosen one's view (camera, fog, HUD) comes first.
	# One game = a series of rounds (roles swap, a new map every round): MatchSeries.
	MatchSeries.start_local(_selected_role())
	var match_node := (load(Net.MATCH_SCENE) as PackedScene).instantiate() as Match
	match_node.start_view_role = String(_selected_role())
	get_tree().change_scene_to_node(match_node)


func _on_host_pressed() -> void:
	if MapCatalog.is_locked(MapCatalog.selected_id):
		_open_paywall()
		return
	ABTest.log_event(&"menu_click", {"button": "host"})  # A/B test (scripts/ab/)
	var error: Error = Net.host(_port(), _selected_role())
	if error != OK:
		_show_page(Page.HOME)
		return
	var addresses: PackedStringArray = Net.get_lan_addresses()
	var ip_text: String = ", ".join(addresses) if not addresses.is_empty() else "no network found"
	_host_info.text = "%s   (port %d)" % [ip_text, _port()]
	_show_page(Page.HOST)


func _on_join_pressed() -> void:
	ABTest.log_event(&"menu_click", {"button": "join"})  # A/B test (scripts/ab/)
	_status_label.text = "Type the IP the host sees on their screen."
	_show_page(Page.JOIN)
	_ip_edit.grab_focus()


func _on_connect_pressed() -> void:
	ABTest.log_event(&"menu_click", {"button": "connect"})  # A/B test (scripts/ab/)
	if Net.is_networked():
		return
	Net.join(_ip_edit.text, _port())
	_refresh()


func _on_cancel_pressed() -> void:
	ABTest.log_event(&"menu_click", {"button": "cancel"})  # A/B test (scripts/ab/)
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
		_refresh()


# --- Paid maps ----------------------------------------------------------------

func _on_unlock_pressed() -> void:
	ABTest.log_event(&"menu_click", {"button": "unlock"})  # A/B test (scripts/ab/)
	_open_paywall()


func _open_paywall() -> void:
	if _paywall != null:
		return
	_paywall = PaywallDialog.new()
	add_child(_paywall)
	_paywall.closed.connect(_on_paywall_closed.unbind(1))
	_paywall.open(MapCatalog.selected_id)


func _on_paywall_closed() -> void:
	_paywall = null
	_refresh()
	if _unlock_button.visible:
		_unlock_button.grab_focus.call_deferred()
	else:
		_local_button.grab_focus.call_deferred()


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
	var maps: Array[Dictionary] = MapCatalog.list_maps()
	var index: int = 0
	for i in maps.size():
		if maps[i]["id"] == MapCatalog.selected_id:
			index = i
	var locked: bool = _page != Page.JOIN and MapCatalog.is_locked(MapCatalog.selected_id)
	var display_name: String = MapCatalog.get_map_name(MapCatalog.selected_id)
	if locked:
		display_name += "  (locked)"
	_map.show_map(MapCatalog.get_map_path(MapCatalog.selected_id), display_name, index, maps.size())
	_map.set_join_mode(_page == Page.JOIN)
	_map.set_locked(locked)
	_unlock_button.visible = locked and _page == Page.HOME and not Net.is_networked()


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
	_map.prev_button.disabled = busy or _page == Page.JOIN or single_map
	_map.next_button.disabled = _map.prev_button.disabled
	_status_label.visible = _status_label.text != ""
	_show_map()


func _port() -> int:
	var port: int = _port_edit.text.strip_edges().to_int()
	return port if port > 0 and port < 65536 else Net.DEFAULT_PORT


# --- Widgets ------------------------------------------------------------------------

func _action_button(title: String, sub: String, icon_kind: D2ActionButton.Icon, primary: bool, icon_color: Color) -> D2ActionButton:
	var button := D2ActionButton.new()
	button.setup(title, sub, icon_kind, primary, icon_color)
	return button


func _small_button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	D2Style.style_small_button(button, Color("2a1d28"), D2Style.CREAM, Color(D2Style.PINK, 0.6), 20)
	button.custom_minimum_size = Vector2(0.0, 52.0)
	button.pressed.connect(action)
	return button


func _left_aligned(control: Control) -> Control:
	var row := HBoxContainer.new()
	row.add_child(control)
	return row


## "NAME": the player's name (PlayerProfile), written on the line of the first header like a form: the header's dashed
## line ends where the field starts and the field is centered on that line. Saved while typing and sent to the other
## player in a network game. It stops short of the paper clip.
func _build_name_field(folder: D2Folder, header: Label) -> void:
	const ROW_WIDTH: float = 400.0
	const ROW_HEIGHT: float = 38.0
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_END
	var tag: Label = D2Style.label("NAME", D2Style.MONO_BOLD, 18, D2Style.PAPER_BROWN, 2)
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(tag)
	_name_edit = _line_edit(PlayerProfile.get_player_name(), 280.0, 22)
	_name_edit.custom_minimum_size.y = ROW_HEIGHT
	_name_edit.max_length = PlayerProfile.MAX_LENGTH
	_name_edit.placeholder_text = PlayerProfile.DEFAULT_NAME
	_name_edit.add_theme_color_override("font_color", D2Style.INK)
	_name_edit.add_theme_color_override("font_placeholder_color", Color(D2Style.PAPER_BROWN, 0.6))
	for state: String in ["normal", "focus"]:
		var box: StyleBoxFlat = _edit_box(Color("fffaf0"), D2Style.PAPER_BROWN if state == "normal" else D2Style.PINK)
		box.content_margin_top = 2.0
		box.content_margin_bottom = 2.0
		_name_edit.add_theme_stylebox_override(state, box)
	_name_edit.text_changed.connect(PlayerProfile.set_player_name)
	row.add_child(_name_edit)
	var left: float = 866.0 - ROW_WIDTH  # ends before the paper clip (it starts at x = 894)
	D2Style.place(row, Vector2(left, 0.0), Vector2(ROW_WIDTH, ROW_HEIGHT))
	folder.add_child(row)
	folder.center_on_header_line(row, header)
	folder.end_header_line_at(header, left - 14.0)


func _line_edit(text: String, width: float, font_size: int) -> LineEdit:
	var edit := LineEdit.new()
	edit.text = text
	edit.custom_minimum_size = Vector2(width, 0.0)
	edit.add_theme_font_override("font", D2Style.MONO_BOLD)
	edit.add_theme_font_size_override("font_size", font_size)
	edit.add_theme_color_override("font_color", D2Style.CREAM)
	edit.add_theme_color_override("caret_color", D2Style.PINK)
	edit.add_theme_stylebox_override("normal", _edit_box(Color("2a1d28"), Color(D2Style.PINK, 0.45)))
	edit.add_theme_stylebox_override("focus", _edit_box(Color("2a1d28"), D2Style.PINK))
	edit.add_theme_stylebox_override("read_only", _edit_box(Color("1d141c"), Color(D2Style.CREAM, 0.15)))
	return edit


func _edit_box(bg: Color, border: Color) -> StyleBoxFlat:
	var box := D2Style.box(bg, 6, border, 3)
	box.content_margin_left = 12.0
	box.content_margin_right = 12.0
	box.content_margin_top = 6.0
	box.content_margin_bottom = 6.0
	return box
