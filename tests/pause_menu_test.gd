extends Node
## Test of the Esc menu (PauseMenu): on one computer it pauses and offers RESTART GAME (the series from round 1,
## or the single match); over the network nothing pauses and there is no restart; MAIN MENU leaves cleanly.
## Run: godot --headless res://tests/pause_menu_test.tscn   (must print "PAUSE MENU TEST: PASS")

const TIMEOUT: float = 60.0
const PORT: int = 7791

var _failures: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # the test goes on while the game is paused
	_run.call_deferred()


func _run() -> void:
	# The match scenes replace the current scene: detach this node so it survives.
	get_tree().current_scene = null
	_watchdog()
	PlayerProfile.persist = false
	PaymentStore.persist = false
	PaymentStore.reset_memory()
	PaymentStore.set_unlocked_maps(PackedStringArray())
	await _test_series()
	await _test_single_match()
	await _test_network()
	MatchSeries.stop()
	MapCatalog.selected_id = MapCatalog.DEFAULT_ID
	if _failures.is_empty():
		print("PAUSE MENU TEST: PASS")
		get_tree().quit(0)
	else:
		for failure: String in _failures:
			print("  FAIL: ", failure)
		print("PAUSE MENU TEST: FAIL (%d)" % _failures.size())
		get_tree().quit(1)


func _test_series() -> void:
	MapCatalog.selected_id = MapCatalog.DEFAULT_ID
	MatchSeries.start_local(Roles.CLOUSEAU)
	var game: Match = await _open_match()
	var menu: PauseMenu = _menu(game)
	_check(not menu.is_open(), "the menu is open at the start")
	await _press(KEY_ESCAPE)
	_check(menu.is_open() and get_tree().paused, "Esc did not open the menu and pause")
	_check(_button_texts(menu) == ["RESUME", "RESTART GAME", "MAIN MENU", "EXIT GAME"],
			"local buttons: %s" % [_button_texts(menu)])
	_check(get_viewport().gui_get_focus_owner() == menu.resume_button, "RESUME has no focus")
	var frozen: float = MatchState.countdown_left
	await _wait(0.3)
	_check(is_equal_approx(frozen, MatchState.countdown_left), "the countdown went on while paused")
	await _press(KEY_ESCAPE)
	_check(not menu.is_open() and not get_tree().paused, "Esc did not close the menu")
	await _wait(0.3)
	_check(MatchState.countdown_left < frozen, "the countdown did not go on after RESUME")
	# Round 1 ends, round 2 starts, then RESTART GAME goes back to round 1.
	MatchState.request_end(Roles.PANTHER, MatchTypes.REASON_ESCAPED)
	(get_tree().get_first_node_in_group("series_director") as SeriesDirector).go_next()
	game = await _wait_for_new_match(game)
	_check(MatchSeries.round_index == 2, "round 2 did not start")
	await _press(KEY_ESCAPE)
	_menu(game).restart_button.pressed.emit()
	game = await _wait_for_new_match(game)
	_check(not get_tree().paused, "still paused after RESTART GAME")
	_check(MatchSeries.active and MatchSeries.round_index == 1 and MatchSeries.wins == [0, 0],
			"RESTART GAME did not restart the series")
	_check(MatchSeries.map_id == MapCatalog.DEFAULT_ID, "RESTART GAME: not round 1's map")
	_check(LocalView.view_role == Roles.CLOUSEAU, "RESTART GAME: the view did not stay with its player")
	_check(MatchState.phase == MatchTypes.Phase.COUNTDOWN and game.characters.size() == 2,
			"RESTART GAME: the new match did not start")
	# MAIN MENU in the middle of a match.
	await _press(KEY_ESCAPE)
	_menu(game).main_menu_button.pressed.emit()
	await _wait(0.3)
	_check_in_menu("local MAIN MENU")


func _test_single_match() -> void:
	var game: Match = await _open_match()
	await _press(KEY_ESCAPE)
	_menu(game).restart_button.pressed.emit()
	var fresh: Match = await _wait_for_new_match(game)
	_check(fresh != null and not get_tree().paused and not MatchSeries.active, "single match did not restart")
	# Esc works on the end screen too.
	MatchState.request_end(Roles.CLOUSEAU, MatchTypes.REASON_TIME_UP)
	await _press(KEY_ESCAPE)
	_check(_menu(fresh).is_open() and get_tree().paused, "Esc does not work after the match")
	_menu(fresh).main_menu_button.pressed.emit()
	await _wait(0.3)
	_check_in_menu("MAIN MENU on the end screen")


func _test_network() -> void:
	_check(Net.host(PORT) == OK, "could not host")
	var game: Match = await _open_match()
	var panther: Character = game.spawn_character(Roles.PANTHER)
	var keyboard := LocalKeyboardInput.new()
	keyboard.action_set = "any"
	panther.set_input(keyboard)
	game.start_match()
	var menu: PauseMenu = _menu(game)
	await _press(KEY_ESCAPE)
	_check(menu.is_open() and not get_tree().paused, "network: the menu must not pause")
	_check(_button_texts(menu) == ["RESUME", "MAIN MENU", "EXIT GAME"],
			"network buttons: %s" % [_button_texts(menu)])
	_check(menu.restart_button == null, "network: there is a restart button")
	_check(not keyboard.enabled, "network: the keyboard still moves the character")
	_check(get_viewport().gui_get_focus_owner() == null, "network: a button has the focus (Space would press it)")
	await _press(KEY_DOWN)
	_check(get_viewport().gui_get_focus_owner() == menu.resume_button, "network: Down did not focus RESUME")
	var before: float = MatchState.countdown_left
	await _wait(0.3)
	_check(MatchState.countdown_left < before, "network: the match stood still")
	await _press(KEY_ESCAPE)
	_check(not menu.is_open() and keyboard.enabled, "network: closing did not give the keyboard back")
	await _press(KEY_ESCAPE)
	menu.main_menu_button.pressed.emit()
	await _wait(0.3)
	_check(not Net.is_networked(), "network MAIN MENU did not leave the session")
	_check_in_menu("network MAIN MENU")


func _check_in_menu(what: String) -> void:
	var scene: Node = get_tree().current_scene
	_check(scene != null and not scene is Match and MatchState.get_match() == null, "%s: not in the menu" % what)
	_check(not get_tree().paused, "%s: the tree is paused" % what)
	_check(MatchState.phase == MatchTypes.Phase.IDLE, "%s: the match still runs behind the menu" % what)
	_check(not MatchSeries.active, "%s: the series still runs" % what)


func _open_match() -> Match:
	if get_tree().current_scene != null:
		get_tree().current_scene.queue_free()
		get_tree().current_scene = null
		await get_tree().process_frame
	var game := (load(Net.MATCH_SCENE) as PackedScene).instantiate() as Match
	get_tree().root.add_child(game)
	get_tree().current_scene = game
	await _wait(0.2)
	return game


func _wait_for_new_match(old: Match) -> Match:
	var old_id: int = old.get_instance_id()
	for i in 120:
		await get_tree().process_frame
		var now := MatchState.get_match() as Match
		if now != null and now.get_instance_id() != old_id and now == get_tree().current_scene:
			await _wait(0.2)
			return now
	_failures.append("no new match appeared")
	return MatchState.get_match() as Match


func _menu(game: Match) -> PauseMenu:
	return game.get_node("PauseMenu") as PauseMenu


func _button_texts(menu: PauseMenu) -> Array[String]:
	var texts: Array[String] = []
	for node: Node in menu.find_children("*", "Button", true, false):
		if not node.is_queued_for_deletion():
			texts.append((node as Button).text)
	return texts


func _press(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		await get_tree().process_frame
		await get_tree().process_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true).timeout


func _watchdog() -> void:
	await _wait(TIMEOUT)
	print("PAUSE MENU TEST: FAIL (timeout)")
	get_tree().quit(1)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures.append(message)
