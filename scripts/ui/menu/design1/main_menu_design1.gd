extends Control
## Main menu, design 1 ("museum exhibit", mockup docs/dizajn1.png). Same functions as
## scripts/net/session/main_menu.gd: pick your character on one of two cards, pick the map, then
## Local Game, Host or Join. Host and Join open a row under the buttons (your IP / the host's IP,
## status, Cancel). The port sits under "Advanced" (top right). Only the look is new: the action
## and state functions below are copied unchanged from main_menu.gd.
## Built in code so the scene file stays tiny. Pieces: scripts/ui/menu/design1/.

const BUTTON_SIZE := Vector2(340.0, 84.0)
const SMALL_BUTTON_SIZE := Vector2(196.0, 62.0)
const CARD_Y: float = 308.0
const UNLOCK_BUTTON_SIZE := Vector2(360.0, 56.0)

enum Page { HOME, HOST, JOIN }

var _panther_card: D1RoleCard
var _clouseau_card: D1RoleCard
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
var _name_edit: LineEdit
var _name_panel: PanelContainer
## The mouse-over area (menu coordinates) that shows the hidden name field.
var _name_corner: Rect2
var _advanced_row: Control
var _map_preview: D1MapPreview
var _map_name: Label
var _map_prev: Button
var _map_next: Button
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
	_show_map()
	_show_page(Page.HOME)
	_status_label.text = Net.last_message
	_local_button.grab_focus.call_deferred()
	# A map paid for while the game was closed gets unlocked now (silent if the server is down).
	_payments = PaymentClient.new()
	add_child(_payments)
	_payments.unlocks_refreshed.connect(_refresh.unbind(1))
	_payments.refresh_unlocks()


func _build() -> void:
	add_child(D1Backdrop.new())

	# Top corners: the museum sign and Advanced (port).
	var museum_sign := D1Style.label("MUSEUM OF FINE GEMS · NIGHT WING", &"caps", 26, D1Style.INK, 1)
	museum_sign.position = Vector2(60.0, 34.0)
	add_child(museum_sign)
	_build_advanced()
	_build_name_corner()

	# Title and subtitle.
	var title := D1Style.label("PINK HEIST", &"title", 128, D1Style.PINK, 0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_shadow_color", D1Style.INK)
	title.add_theme_constant_override("shadow_offset_x", 9)
	title.add_theme_constant_override("shadow_offset_y", 9)
	_place(title, Vector2(0.0, 40.0), Vector2(size_full().x, 0.0))
	var subtitle := _row(10)
	subtitle.add_child(D1Style.label("THE PINK PANTHER", &"bold", 34, D1Style.INK, 2))
	subtitle.add_child(D1Style.label("×", &"bold", 34, D1Style.PINK_DEEP))
	subtitle.add_child(D1Style.label("THE INSPECTOR", &"bold", 34, D1Style.INK, 2))
	_place(subtitle, Vector2(0.0, 214.0), Vector2(size_full().x, 0.0))

	# Cards, with the diamond on its pedestal and the VS box between them.
	_panther_card = D1RoleCard.new()
	_panther_card.setup(Roles.PANTHER, "EXHIBIT A · P1", "Pink Panther", "Steal the diamond and escape.")
	_panther_card.pressed.connect(_select_role.bind(Roles.PANTHER))
	_place(_panther_card, Vector2(866.0 - D1RoleCard.CARD_SIZE.x, CARD_Y), D1RoleCard.CARD_SIZE)
	_clouseau_card = D1RoleCard.new()
	_clouseau_card.setup(Roles.CLOUSEAU, "EXHIBIT B · P2", "The Inspector", "Catch the thief before time runs out.")
	_clouseau_card.pressed.connect(_select_role.bind(Roles.CLOUSEAU))
	_place(_clouseau_card, Vector2(1054.0, CARD_Y), D1RoleCard.CARD_SIZE)
	var diamond := D1Diamond.new()
	_place(diamond, Vector2(960.0 - 70.0, 286.0), Vector2(140.0, 110.0))
	var bar := ColorRect.new()
	bar.color = D1Style.INK
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(bar, Vector2(960.0 - 90.0, 402.0), Vector2(180.0, 20.0))
	var vs_box := Panel.new()
	vs_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vs_box.add_theme_stylebox_override("panel", D1Style.box(D1Style.WHITE, D1Style.INK, 5.0))
	_place(vs_box, Vector2(960.0 - 74.0, 418.0), Vector2(148.0, CARD_Y + D1RoleCard.CARD_SIZE.y - 418.0))
	var vs := D1Style.label("VS", &"title", 44, D1Style.PINK, 0)
	vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vs.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vs_box.add_child(vs)

	# Map picker: [<] preview  MAP / name  [>]. Maps come from MapCatalog.
	var map_panel := PanelContainer.new()
	var panel_box: D1Box = D1Style.box(D1Style.WHITE, D1Style.INK, 5.0, D1Style.INK)
	panel_box.content_margin_left = 14.0
	panel_box.content_margin_right = 14.0
	panel_box.content_margin_top = 14.0
	panel_box.content_margin_bottom = 14.0
	map_panel.add_theme_stylebox_override("panel", panel_box)
	map_panel.custom_minimum_size = Vector2(780.0, 0.0)
	var map_row := HBoxContainer.new()
	map_row.add_theme_constant_override("separation", 20)
	map_panel.add_child(map_row)
	_map_prev = _arrow_button(-1)
	map_row.add_child(_map_prev)
	_map_preview = D1MapPreview.new()
	_map_preview.custom_minimum_size = Vector2(220.0, 64.0)
	map_row.add_child(_map_preview)
	var map_text := VBoxContainer.new()
	map_text.alignment = BoxContainer.ALIGNMENT_CENTER
	map_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_text.add_theme_constant_override("separation", 2)
	map_text.add_child(D1Style.label("MAP", &"caps", 24, D1Style.INK, 1))
	_map_name = D1Style.label("", &"title", 30, D1Style.PINK_DEEP, 1)
	map_text.add_child(_map_name)
	map_row.add_child(map_text)
	_map_next = _arrow_button(1)
	map_row.add_child(_map_next)
	var map_line := _row(0)
	map_line.add_child(map_panel)
	_place(map_line, Vector2(0.0, 568.0), Vector2(size_full().x, 0.0))
	# Shown under the picker only for a locked paid map.
	var unlock_line := _row(0)
	unlock_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unlock_button = D1Style.button("DONATE TO UNLOCK", UNLOCK_BUTTON_SIZE, 24)
	_unlock_button.pressed.connect(_on_unlock_pressed)
	unlock_line.add_child(_unlock_button)
	_place(unlock_line, Vector2(0.0, 678.0), Vector2(size_full().x, 0.0))

	# The three main buttons.
	var buttons := _row(36)
	_local_button = _button("LOCAL GAME", _on_local_pressed, true)
	_host_button = _button("HOST", _on_host_pressed, true)
	_join_button = _button("JOIN", _on_join_pressed, true)
	for b: Button in [_local_button, _host_button, _join_button]:
		buttons.add_child(b)
	_place(buttons, Vector2(0.0, 756.0), Vector2(size_full().x, 0.0))

	# Under the buttons: the hint (HOME), the host row, the join row, and the status line.
	var panel_area := VBoxContainer.new()
	panel_area.add_theme_constant_override("separation", 4)
	_place(panel_area, Vector2(0.0, 852.0), Vector2(size_full().x, 0.0))
	_home_box = D1Style.label("Pick your character. In a network game the other player gets the other one.",
		&"bold", 26, D1Style.INK)
	(_home_box as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel_area.add_child(_home_box)

	var host_row := _row(20)
	_host_info = D1Style.label("", &"bold", 28, D1Style.INK)
	host_row.add_child(_host_info)
	host_row.add_child(_button("CANCEL", _on_cancel_pressed, false))
	_host_box = host_row
	panel_area.add_child(host_row)

	var join_row := _row(16)
	join_row.add_child(D1Style.label("HOST IP:", &"caps", 24, D1Style.INK, 1))
	_ip_edit = _line_edit(Net.DEFAULT_IP, 300.0)
	_ip_edit.text_submitted.connect(_on_connect_pressed.unbind(1))
	join_row.add_child(_ip_edit)
	_connect_button = _button("CONNECT", _on_connect_pressed, false)
	join_row.add_child(_connect_button)
	join_row.add_child(_button("CANCEL", _on_cancel_pressed, false))
	_join_box = join_row
	panel_area.add_child(join_row)

	_status_label = D1Style.label("", &"bold", 26, D1Style.MAROON)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel_area.add_child(_status_label)


## "YOUR NAME": the player's name (PlayerProfile), saved while typing and sent to the other player in a network game.
## It is hidden in the bottom left corner: it fades in when the mouse goes over the corner (or while it has focus).
func _build_name_corner() -> void:
	_name_corner = Rect2(0.0, 920.0, 480.0, 160.0)
	_name_panel = PanelContainer.new()
	var box: D1Box = D1Style.box(D1Style.WHITE, D1Style.INK, 5.0, D1Style.INK)
	box.content_margin_left = 14.0
	box.content_margin_right = 14.0
	box.content_margin_top = 10.0
	box.content_margin_bottom = 14.0
	_name_panel.add_theme_stylebox_override("panel", box)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	_name_panel.add_child(column)
	column.add_child(D1Style.label("YOUR NAME", &"caps", 24, D1Style.INK, 1))
	_name_edit = _line_edit(PlayerProfile.get_player_name(), 300.0)
	_name_edit.custom_minimum_size.y = 48.0
	_name_edit.max_length = PlayerProfile.MAX_LENGTH
	_name_edit.placeholder_text = PlayerProfile.DEFAULT_NAME
	_name_edit.text_changed.connect(PlayerProfile.set_player_name)
	_name_edit.text_submitted.connect(func(_text: String) -> void: _name_edit.release_focus())
	column.add_child(_name_edit)
	_name_panel.position = Vector2(40.0, 950.0)
	_name_panel.modulate.a = 0.0
	_name_panel.visible = false
	add_child(_name_panel)


func _process(delta: float) -> void:
	if _name_panel == null:
		return
	var hot: bool = _name_corner.has_point(get_local_mouse_position()) or _name_edit.has_focus()
	var alpha: float = move_toward(_name_panel.modulate.a, 1.0 if hot else 0.0, delta * 6.0)
	_name_panel.modulate.a = alpha
	_name_panel.visible = alpha > 0.01


func _input(event: InputEvent) -> void:
	# A click anywhere else lets go of the field, so it can fade out again.
	var click := event as InputEventMouseButton
	if click != null and click.pressed and _name_edit != null and _name_edit.has_focus() \
			and not _name_edit.get_global_rect().has_point(click.global_position):
		_name_edit.release_focus()


## Top right: "ADVANCED" opens the port field under it.
func _build_advanced() -> void:
	var corner := VBoxContainer.new()
	corner.alignment = BoxContainer.ALIGNMENT_BEGIN
	corner.add_theme_constant_override("separation", 8)
	corner.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	corner.offset_right = -60.0
	corner.offset_top = 28.0
	add_child(corner)
	var toggle := Button.new()
	toggle.text = "ADVANCED"
	toggle.flat = true
	toggle.focus_mode = Control.FOCUS_ALL
	toggle.size_flags_horizontal = Control.SIZE_SHRINK_END
	toggle.add_theme_font_override("font", D1Style.font(&"caps", 1))
	toggle.add_theme_font_size_override("font_size", 26)
	for state: String in ["font_color", "font_focus_color"]:
		toggle.add_theme_color_override(state, D1Style.INK)
	for state: String in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		toggle.add_theme_color_override(state, D1Style.PINK)
	toggle.add_theme_stylebox_override("focus", D1Style.box(Color(0, 0, 0, 0), D1Style.PINK_SOFT, 2.0))
	toggle.pressed.connect(func() -> void: _advanced_row.visible = not _advanced_row.visible)
	corner.add_child(toggle)
	_advanced_row = HBoxContainer.new()
	_advanced_row.add_theme_constant_override("separation", 10)
	_advanced_row.alignment = BoxContainer.ALIGNMENT_END
	_advanced_row.add_child(D1Style.label("PORT:", &"caps", 24, D1Style.INK, 1))
	_port_edit = _line_edit(str(Net.DEFAULT_PORT), 140.0)
	_advanced_row.add_child(_port_edit)
	_advanced_row.visible = false
	corner.add_child(_advanced_row)


# --- Actions (unchanged from main_menu.gd) ---------------------------------------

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
	_host_info.text = "Your IP: %s   (port %d)" % [ip_text, _port()]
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
		_refresh_cards()
		_status_label.text = "Connected! You play as %s." % Roles.display_name(role)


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
	var count: int = MapCatalog.list_maps().size()
	var locked: bool = _page != Page.JOIN and MapCatalog.is_locked(MapCatalog.selected_id)
	_map_preview.show_map(MapCatalog.get_map_path(MapCatalog.selected_id))
	_map_preview.set_locked(locked)
	_unlock_button.visible = locked and _page == Page.HOME and not Net.is_networked()
	if _page == Page.JOIN:
		_map_name.text = "HOST PICKS IT"
	elif locked:
		_map_name.text = "%s  (LOCKED)" % MapCatalog.get_map_name(MapCatalog.selected_id).to_upper()
	elif count > 1:
		_map_name.text = MapCatalog.get_map_name(MapCatalog.selected_id).to_upper()
	else:
		_map_name.text = "%s (MORE SOON)" % MapCatalog.get_map_name(MapCatalog.selected_id).to_upper()


func _select_role(role: StringName) -> void:
	_panther_card.button_pressed = role == Roles.PANTHER
	_clouseau_card.button_pressed = role == Roles.CLOUSEAU
	_refresh_cards()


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
	_refresh_cards()
	_show_map()


func _refresh_cards() -> void:
	_panther_card.refresh_look()
	_clouseau_card.refresh_look()


func _port() -> int:
	var port: int = _port_edit.text.strip_edges().to_int()
	return port if port > 0 and port < 65536 else Net.DEFAULT_PORT


# --- Widgets ------------------------------------------------------------------

func size_full() -> Vector2:
	return Vector2(1920.0, 1080.0)


func _place(node: Control, pos: Vector2, node_size: Vector2) -> void:
	node.position = pos
	node.size = node_size
	add_child(node)


func _row(separation: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", separation)
	return row


func _line_edit(text: String, width: float) -> LineEdit:
	var edit := LineEdit.new()
	edit.text = text
	edit.custom_minimum_size = Vector2(width, 56.0)
	edit.add_theme_font_override("font", D1Style.font(&"bold"))
	edit.add_theme_font_size_override("font_size", 28)
	edit.add_theme_color_override("font_color", D1Style.INK)
	edit.add_theme_color_override("font_uneditable_color", D1Style.GREY_TEXT)
	edit.add_theme_color_override("caret_color", D1Style.PINK)
	edit.add_theme_color_override("selection_color", Color(D1Style.PINK, 0.35))
	edit.add_theme_stylebox_override("normal", D1Style.box(D1Style.WHITE, D1Style.INK, 4.0))
	edit.add_theme_stylebox_override("focus", D1Style.box(Color(0, 0, 0, 0), D1Style.PINK, 4.0))
	edit.add_theme_stylebox_override("read_only", D1Style.box(Color("f6eef2"), D1Style.GREY_LINE, 4.0))
	return edit


## main = a big button (Local Game, Host, Join); otherwise a smaller one (Cancel, Connect).
func _button(text: String, action: Callable, main: bool) -> Button:
	var button: Button = D1Style.button(text, BUTTON_SIZE if main else SMALL_BUTTON_SIZE, 34 if main else 26)
	button.pressed.connect(action)
	return button


## A dark square with a white triangle; step -1 = previous map, 1 = next.
func _arrow_button(step: int) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_ALL
	button.custom_minimum_size = Vector2(64.0, 64.0)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_stylebox_override("normal", D1Style.box(D1Style.INK, D1Style.INK, 0.0))
	button.add_theme_stylebox_override("hover", D1Style.box(D1Style.PINK, D1Style.INK, 0.0))
	button.add_theme_stylebox_override("pressed", D1Style.box(D1Style.PINK.darkened(0.15), D1Style.INK, 0.0))
	button.add_theme_stylebox_override("focus", D1Style.box(Color(0, 0, 0, 0), D1Style.PINK, 4.0))
	button.add_theme_stylebox_override("disabled", D1Style.box(D1Style.GREY_LINE, D1Style.GREY_LINE, 0.0))
	button.draw.connect(func() -> void:
		var c: Vector2 = button.size * 0.5
		var s: float = 9.0 * float(step)
		button.draw_colored_polygon(PackedVector2Array([
			c + Vector2(s, 0.0), c + Vector2(-s, -10.0), c + Vector2(-s, 10.0)]), D1Style.WHITE))
	button.pressed.connect(_change_map.bind(step))
	return button
