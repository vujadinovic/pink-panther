class_name D3Menu
extends Control
## Main menu, design 3 ("Pink Caper", docs/design/ui-style-guide.md and ui-concept.md). The menu is
## one scene with five screens (D3Screen), shown one at a time with a slide + fade:
##   HOME     PLAY ON THIS PC / HOST / JOIN / SETTINGS / QUIT
##   SETUP    the character (who starts as whom) and the map; START (local) or OPEN LOBBY (host)
##   JOIN     the host's IP; CONNECT
##   LOBBY    host: your IP, waiting for the rival; client: connecting / connected
##   SETTINGS name, volume, full screen, reduce motion, port
## This script owns every call to the network / session layer (copied unchanged from design 1:
## Net.host / join / leave, MatchSeries.start_local, the paywall, the A/B clicks); the screens only
## call the actions below and listen to the signals. Esc = back (or the screen's own handle_back).

signal status_changed(text: String)
## Client: the host's roles arrived (Net.session_ready).
signal session_ready
## The network session ended: Net.END_LEFT / END_PEER_LEFT / END_HOST_LEFT / END_FAILED.
signal session_ended(reason: StringName)
signal connection_failed
signal role_changed(role: StringName)
signal map_changed
## The donation dialog closed (unlocked = the map was paid for).
signal paywall_closed(unlocked: bool)

const HOME: StringName = &"home"
const SETUP: StringName = &"setup"
const JOIN: StringName = &"join"
const LOBBY: StringName = &"lobby"
const SETTINGS: StringName = &"settings"

## The last Net.last_message shown as a notice (it is not cleared by Net, so show it once).
static var _shown_notice: String = ""

var _screens: Dictionary = {}
var _current: D3Screen
var _current_id: StringName = &""
var _history: Array[StringName] = []
var _screen_layer: Control
var _role: StringName = Roles.PANTHER
var _paywall: PaywallDialog
var _payments: PaymentClient


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiTheme.apply(self)
	# The UI's own textures are smooth; the character sprites set NEAREST on themselves.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	UiSettings.apply()
	UiTransition.ensure()
	add_child(D3Backdrop.new())
	_screen_layer = Control.new()
	_screen_layer.name = "Screens"
	_screen_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_screen_layer)
	_add_screen(HOME, D3HomeScreen.new())
	_add_screen(SETUP, D3SetupScreen.new())
	_add_screen(JOIN, D3JoinScreen.new())
	_add_screen(LOBBY, D3LobbyScreen.new())
	_add_screen(SETTINGS, D3SettingsScreen.new())

	Net.status_changed.connect(_on_status_changed)
	Net.session_ended.connect(_on_session_ended)
	Net.session_ready.connect(_on_session_ready)
	Net.connection_failed.connect(_on_connection_failed)
	if not MapCatalog.has_map(MapCatalog.selected_id):
		MapCatalog.selected_id = MapCatalog.DEFAULT_ID

	var data: Dictionary = {}
	if Net.last_message != "" and Net.last_message != _shown_notice:
		_shown_notice = Net.last_message
		data["notice"] = Net.last_message
	go_to(HOME, data, false)

	# A map paid for while the game was closed gets unlocked now (silent if the server is down).
	_payments = PaymentClient.new()
	add_child(_payments)
	_payments.unlocks_refreshed.connect(func(_maps: Variant) -> void: map_changed.emit())
	_payments.refresh_unlocks()


func _unhandled_input(event: InputEvent) -> void:
	if _paywall != null or _current == null:
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		if not _current.handle_back():
			back()


# --- Screens ------------------------------------------------------------------------------

func _add_screen(id: StringName, screen: D3Screen) -> void:
	screen.name = String(id).capitalize().replace(" ", "") + "Screen"
	screen.menu = self
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.visible = false
	_screen_layer.add_child(screen)
	screen.build()
	_screens[id] = screen


## Show a screen. push = remember the current one for back().
func go_to(id: StringName, data: Dictionary = {}, push: bool = true) -> void:
	var next := _screens.get(id) as D3Screen
	if next == null:
		return
	var previous: D3Screen = _current
	if previous != null and previous != next:
		if push:
			_history.append(_current_id)
		previous.on_exit()
		_slide_out(previous)
	_current = next
	_current_id = id
	next.on_enter(data)
	if next != previous:
		_slide_in(next)
	UiSfx.mute_hover()
	_focus_first.call_deferred()


## One screen back (Esc, BACK). From HOME nothing happens.
func back() -> void:
	if _history.is_empty():
		return
	UiSfx.play(&"back")
	var id: StringName = _history.pop_back()
	go_to(id, {}, false)


## Back to HOME, forgetting the history (after a session ends, for example).
func go_home(data: Dictionary = {}) -> void:
	_history.clear()
	go_to(HOME, data, false)


func get_current_screen_id() -> StringName:
	return _current_id


func get_screen(id: StringName) -> D3Screen:
	return _screens.get(id) as D3Screen


func _focus_first() -> void:
	if _current == null:
		return
	var target: Control = _current.get_first_focus()
	if target != null and target.is_visible_in_tree():
		target.grab_focus()


func _slide_in(screen: D3Screen) -> void:
	screen.visible = true
	var tw := UiMotion.tween(screen, &"screen")
	if UiMotion.reduced():
		screen.position.x = 0.0
		screen.modulate.a = 1.0
		return
	screen.position.x = UiPalette.SCREEN_SLIDE
	screen.modulate.a = 0.0
	tw.set_parallel(true)
	tw.tween_property(screen, "position:x", 0.0, UiPalette.T_SCREEN_IN) \
		.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	tw.tween_property(screen, "modulate:a", 1.0, UiPalette.T_SCREEN_IN) \
		.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)


func _slide_out(screen: D3Screen) -> void:
	var tw := UiMotion.tween(screen, &"screen")
	if UiMotion.reduced():
		screen.visible = false
		return
	tw.set_parallel(true)
	tw.tween_property(screen, "position:x", -UiPalette.SCREEN_SLIDE, UiPalette.T_SCREEN_OUT) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(screen, "modulate:a", 0.0, UiPalette.T_SCREEN_OUT) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func() -> void:
		if screen != _current:
			screen.visible = false
		screen.position.x = 0.0)


# --- Choices (character, map) ----------------------------------------------------------------

## The character this player starts as (local: the player on WASD; network: the host).
func get_selected_role() -> StringName:
	return _role


func set_selected_role(role: StringName) -> void:
	if role == _role or not Roles.ALL.has(role):
		return
	_role = role
	role_changed.emit(role)


## Step through the maps (wraps around).
func step_map(step: int) -> void:
	var maps: Array[Dictionary] = MapCatalog.list_maps()
	if maps.size() < 2:
		return
	var index: int = 0
	for i in maps.size():
		if maps[i]["id"] == MapCatalog.selected_id:
			index = i
	MapCatalog.selected_id = maps[posmod(index + step, maps.size())]["id"]
	map_changed.emit()


func get_map_id() -> String:
	return MapCatalog.selected_id


func get_map_name() -> String:
	return MapCatalog.get_map_name(MapCatalog.selected_id)


func get_map_path() -> String:
	return MapCatalog.get_map_path(MapCatalog.selected_id)


func get_map_count() -> int:
	return MapCatalog.list_maps().size()


func is_map_locked() -> bool:
	return MapCatalog.is_locked(MapCatalog.selected_id)


# --- Actions (the network / session calls; logic from design 1, unchanged) -----------------

## Both players on this computer: a series of rounds starts at once (the chosen character's view first).
func start_local() -> void:
	if is_map_locked():
		open_paywall()
		return
	ABTest.log_event(&"menu_click", {"button": "local"})  # A/B test (scripts/ab/)
	Net.leave(false)
	MatchSeries.start_local(_role)
	var match_node := (load(Net.MATCH_SCENE) as PackedScene).instantiate() as Match
	match_node.start_view_role = String(_role)
	get_tree().change_scene_to_node(match_node)


## The A/B test (tests/ab/ab_test.gd) presses Local Game through this name.
func _on_local_pressed() -> void:
	start_local()


## Host a LAN game as the selected character on the selected map, then show the LOBBY.
## False (and nothing changes) when the map is locked (the paywall opens) or hosting failed.
func start_host() -> bool:
	if is_map_locked():
		open_paywall()
		return false
	ABTest.log_event(&"menu_click", {"button": "host"})  # A/B test (scripts/ab/)
	var error: Error = Net.host(UiSettings.get_port(), _role)
	if error != OK:
		return false
	go_to(LOBBY, {"mode": &"host"})
	return true


## HOME -> JOIN (logged like design 1's Join button).
func open_join() -> void:
	ABTest.log_event(&"menu_click", {"button": "join"})  # A/B test (scripts/ab/)
	go_to(JOIN)


## Connect to a host, then show the LOBBY. `ip` is cleaned first (clean_ip). False when the address
## is not valid or the connection could not start (the reason comes through status_changed).
func start_join(ip: String) -> bool:
	ABTest.log_event(&"menu_click", {"button": "connect"})  # A/B test (scripts/ab/)
	if Net.is_networked():
		return false
	var address: String = clean_ip(ip)
	if not is_valid_ip(address):
		return false
	UiSettings.set_last_ip(address)
	var error: Error = Net.join(address, UiSettings.get_port())
	if error != OK:
		return false
	go_to(LOBBY, {"mode": &"join", "ip": address})
	return true


## Leave the session (host waiting, client connecting). The LOBBY calls it on CANCEL.
func cancel_session() -> void:
	ABTest.log_event(&"menu_click", {"button": "cancel"})  # A/B test (scripts/ab/)
	Net.leave()


func quit_game() -> void:
	Net.leave()
	get_tree().quit()


# --- Session state (read-only, for the screens) ---------------------------------------------

func is_session_active() -> bool:
	return Net.is_networked()


func is_host() -> bool:
	return Net.is_host()


## The role this computer plays in a network session (&"" before the host decided).
func get_local_role() -> StringName:
	return Net.get_local_role()


func get_lan_addresses() -> PackedStringArray:
	return Net.get_lan_addresses()


func get_port() -> int:
	return UiSettings.get_port()


func get_rival_name() -> String:
	return PlayerProfile.get_rival_name()


## Seconds Net waits for a connection before it gives up.
func get_connect_timeout() -> float:
	return Net.CONNECT_TIMEOUT


# --- IP helpers ------------------------------------------------------------------------------

## Strip spaces, a pasted "http://", and a ":port" at the end.
static func clean_ip(text: String) -> String:
	var ip: String = text.strip_edges().replace(" ", "")
	for prefix: String in ["http://", "https://", "enet://"]:
		if ip.begins_with(prefix):
			ip = ip.substr(prefix.length())
	if ip.count(":") == 1:
		ip = ip.get_slice(":", 0)
	return ip.trim_suffix("/")


## Four numbers 0-255 (192.168.1.20), or "localhost".
static func is_valid_ip(text: String) -> bool:
	if text == "localhost":
		return true
	var parts: PackedStringArray = text.split(".")
	if parts.size() != 4:
		return false
	for part: String in parts:
		if part.is_empty() or part.length() > 3 or not part.is_valid_int() or int(part) < 0 or int(part) > 255:
			return false
	return true


# --- Paid maps -------------------------------------------------------------------------------

func open_paywall() -> void:
	if _paywall != null:
		return
	ABTest.log_event(&"menu_click", {"button": "unlock"})  # A/B test (scripts/ab/)
	_paywall = PaywallDialog.new()
	add_child(_paywall)
	_paywall.closed.connect(_on_paywall_closed)
	_paywall.open(MapCatalog.selected_id)


func is_paywall_open() -> bool:
	return _paywall != null


func _on_paywall_closed(unlocked: bool) -> void:
	_paywall = null
	map_changed.emit()
	paywall_closed.emit(unlocked)
	_focus_first.call_deferred()


# --- Net signals -----------------------------------------------------------------------------

func _on_status_changed(text: String) -> void:
	status_changed.emit(text)


func _on_session_ended(reason: StringName) -> void:
	session_ended.emit(reason)


func _on_session_ready() -> void:
	session_ready.emit()


func _on_connection_failed() -> void:
	connection_failed.emit()
