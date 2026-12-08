extends Node
## Menu design 3 ("Pink Caper") test. Run: godot --headless res://tests/net1/menu_design3_test.tscn
## Checks the screen flow and the actions of D3Menu without depending on how each screen is drawn:
## every screen opens with a visible keyboard focus inside it, Esc / back() go one screen up, the role
## and map choices, the IP helpers, a bad IP never starts a connection, Join -> Lobby -> Cancel, and
## that the theme reaches the menu. Ends with "MENU DESIGN3 TEST: PASS" (exit 0) or "... FAIL".

const SCENE: String = "res://scenes/net/main_menu_design3.tscn"

var _failures: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _run() -> void:
	PaymentStore.persist = false
	PaymentStore.reset_memory()
	PlayerProfile.persist = false
	UiSettings.persist = false
	UiSettings.reset_memory()
	var start_map: String = MapCatalog.selected_id
	_check(ABConfig.EXPERIMENTS[ABConfig.MENU_EXPERIMENT]["variants"][&"design3"]["scene"] == SCENE,
		"design3 is not an A/B arm with this scene")

	var menu := (load(SCENE) as PackedScene).instantiate() as D3Menu
	add_child(menu)
	await _frames(3)
	_check(menu.theme == UiTheme.get_theme(), "the menu root has no shared theme")
	_check(menu.get_current_screen_id() == D3Menu.HOME, "the menu does not open on HOME")
	_check(menu.has_method("_on_local_pressed"), "the A/B test hook _on_local_pressed is missing")

	# Every screen: it shows, only it is visible, and the keyboard focus is inside it.
	for id: StringName in [D3Menu.HOME, D3Menu.SETUP, D3Menu.JOIN, D3Menu.SETTINGS]:
		menu.go_to(id, {"mode": &"local"} if id == D3Menu.SETUP else {})
		await _frames(30)
		var screen: D3Screen = menu.get_screen(id)
		_check(screen.visible, "%s is not visible" % id)
		var focus: Control = get_viewport().gui_get_focus_owner()
		_check(focus != null and screen.is_ancestor_of(focus), "%s has no keyboard focus inside it (%s)" % [id, focus])
		for other: StringName in [D3Menu.HOME, D3Menu.SETUP, D3Menu.JOIN, D3Menu.LOBBY, D3Menu.SETTINGS]:
			if other != id:
				_check(not menu.get_screen(other).visible, "%s still visible over %s" % [other, id])
	menu.go_home()
	await _frames(20)

	# Esc goes back one screen: HOME -> SETUP -> Esc -> HOME.
	menu.go_to(D3Menu.SETUP, {"mode": &"host"})
	await _frames(20)
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	Input.parse_input_event(esc)
	await _frames(20)
	_check(menu.get_current_screen_id() == D3Menu.HOME, "Esc on SETUP does not go back to HOME")

	# Role and map.
	_check(menu.get_selected_role() == Roles.PANTHER, "Panther is not the default role")
	menu.set_selected_role(Roles.CLOUSEAU)
	_check(menu.get_selected_role() == Roles.CLOUSEAU, "set_selected_role does not switch")
	var maps: int = menu.get_map_count()
	menu.step_map(1)
	if maps > 1:
		_check(MapCatalog.selected_id != start_map, "step_map does not change the map")
	for i in maps - 1:
		menu.step_map(1)
	_check(MapCatalog.selected_id == start_map, "the map steps do not wrap around")

	# IP helpers.
	_check(D3Menu.clean_ip(" 192.168.1.20:7777 ") == "192.168.1.20", "clean_ip keeps the port or spaces")
	_check(D3Menu.is_valid_ip("192.168.1.20"), "a good IP is not valid")
	_check(not D3Menu.is_valid_ip("192.168.1"), "three numbers pass as an IP")
	_check(not D3Menu.is_valid_ip("192.168.1.300"), "300 passes as an IP number")
	_check(D3Menu.is_valid_ip("localhost"), "localhost is not accepted")

	# A bad IP never starts a connection; a good one opens the LOBBY, and CANCEL ends the session.
	menu.go_to(D3Menu.JOIN)
	await _frames(10)
	_check(not menu.start_join("not an ip"), "a bad IP starts a connection")
	_check(not Net.is_networked(), "a bad IP left a network peer")
	_check(menu.start_join("127.0.0.1"), "start_join(127.0.0.1) failed")
	await _frames(10)
	_check(menu.get_current_screen_id() == D3Menu.LOBBY, "Join does not open the LOBBY")
	_check(UiSettings.get_last_ip() == "127.0.0.1", "the last IP is not remembered")
	var focus: Control = get_viewport().gui_get_focus_owner()
	_check(focus != null and menu.get_screen(D3Menu.LOBBY).is_ancestor_of(focus), "the LOBBY has no focus")
	Input.parse_input_event(esc)
	await _frames(20)
	_check(not Net.is_networked(), "Esc in the LOBBY does not cancel the connection")
	_check(menu.get_current_screen_id() != D3Menu.LOBBY, "Esc in the LOBBY does not leave it")

	Net.leave(false)
	MapCatalog.selected_id = MapCatalog.DEFAULT_ID
	if _failures.is_empty():
		print("MENU DESIGN3 TEST: PASS")
		get_tree().quit(0)
	else:
		for f: String in _failures:
			print("  FAIL: ", f)
		print("MENU DESIGN3 TEST: FAIL (%d)" % _failures.size())
		get_tree().quit(1)
