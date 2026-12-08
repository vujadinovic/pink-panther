extends Node
## Test of the paywall in the game (part C): locked maps in MapCatalog, the series rotation, both menu
## designs and the PaywallDialog (driven through its client's signals: no payment server needed).
## Run: godot --headless res://tests/paywall/paywall_test.tscn   (must print "PAYWALL TEST: PASS")

const TIMEOUT: float = 30.0
const ROUNDS: int = 40
const PAID_MAP: String = "gallery"

var _failures: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_watchdog()
	PaymentStore.persist = false
	PaymentStore.reset_memory()
	PaymentStore.set_unlocked_maps(PackedStringArray())
	_test_locked()
	_test_rotation()
	_test_unlocked()
	for variant: StringName in [&"design1", &"design2"]:
		await _test_menu(variant)
	_test_dialog()
	MapCatalog.selected_id = MapCatalog.DEFAULT_ID
	MatchSeries.stop()
	if _failures.is_empty():
		print("PAYWALL TEST: PASS")
		get_tree().quit(0)
	else:
		for failure: String in _failures:
			print("  FAIL: ", failure)
		print("PAYWALL TEST: FAIL (%d)" % _failures.size())
		get_tree().quit(1)


func _test_locked() -> void:
	_check(MapCatalog.is_locked(PAID_MAP), "locked: gallery is not locked")
	_check(not MapCatalog.is_locked(MapCatalog.DEFAULT_ID), "locked: the standard map is locked")
	_check(PAID_MAP in _ids(MapCatalog.list_maps()), "locked: list_maps() lost gallery")
	_check(PAID_MAP not in _ids(MapCatalog.list_playable_maps()), "locked: list_playable_maps() has gallery")
	_check(MapCatalog.get_product_id(PAID_MAP) == "map_gallery", "locked: wrong product id for gallery")
	_check(MapCatalog.get_product_id("arena") == "", "locked: arena must not be for sale")


func _test_rotation() -> void:
	MatchSeries.start(Roles.PANTHER, PAID_MAP)
	_check(MatchSeries.map_id == MapCatalog.DEFAULT_ID, "rotation: a series started on the locked map")
	_check(PAID_MAP not in _play_rounds(), "rotation: the locked map came up")
	MatchSeries.stop()


func _test_unlocked() -> void:
	PaymentStore.mark_unlocked(PAID_MAP)
	_check(not MapCatalog.is_locked(PAID_MAP), "unlocked: gallery is still locked")
	_check(PAID_MAP in _ids(MapCatalog.list_playable_maps()), "unlocked: list_playable_maps() lacks gallery")
	MatchSeries.start(Roles.PANTHER, PAID_MAP)
	_check(MatchSeries.map_id == PAID_MAP, "unlocked: the series did not start on gallery")
	_check(PAID_MAP in _play_rounds(), "unlocked: gallery never came up")
	MatchSeries.stop()
	PaymentStore.set_unlocked_maps(PackedStringArray())


## ROUNDS rounds in which the Panther always wins (the series never ends): the maps they were on.
func _play_rounds() -> Array[String]:
	var maps: Array[String] = []
	for i in ROUNDS:
		MatchSeries.record_round(Roles.PANTHER, MatchTypes.REASON_ESCAPED)
		MatchSeries.prepare_next_round()
		maps.append(MatchSeries.map_id)
	return maps


func _test_menu(variant: StringName) -> void:
	var scene_path: String = "res://scenes/net/main_menu_%s.tscn" % variant  # design2 is no A/B arm since v4
	MapCatalog.selected_id = PAID_MAP
	var menu := (load(scene_path) as PackedScene).instantiate() as Control
	add_child(menu)
	await get_tree().process_frame
	menu.call("_refresh")
	var unlock: Button = menu.get("_unlock_button")
	_check(unlock.visible, "%s: no unlock button on the locked map" % variant)
	var scene_before: Node = get_tree().current_scene
	for button_name: String in ["_local_button", "_host_button"]:
		(menu.get(button_name) as Button).pressed.emit()
		var dialog: PaywallDialog = menu.get("_paywall")
		_check(dialog != null and dialog.get_parent() == menu, "%s: %s did not open the dialog" % [variant, button_name])
		_check(get_tree().current_scene == scene_before, "%s: %s changed the scene" % [variant, button_name])
		_check(not Net.is_networked(), "%s: %s started a network session" % [variant, button_name])
		if dialog != null:
			(dialog.get("_cancel_button") as Button).pressed.emit()
		_check(menu.get("_paywall") == null, "%s: CANCEL did not close the dialog" % variant)
	unlock.pressed.emit()
	var opened: PaywallDialog = menu.get("_paywall")
	_check(opened != null, "%s: DONATE TO UNLOCK did not open the dialog" % variant)
	if opened != null:
		var escape := InputEventAction.new()
		escape.action = &"ui_cancel"
		escape.pressed = true
		opened._input(escape)
		_check(menu.get("_paywall") == null, "%s: Esc did not close the dialog" % variant)
	(menu.get("_join_button") as Button).pressed.emit()
	_check(not unlock.visible, "%s: the unlock button shows on the Join page" % variant)
	menu.call("_on_cancel_pressed")
	MapCatalog.selected_id = MapCatalog.DEFAULT_ID
	menu.call("_refresh")
	_check(not unlock.visible, "%s: the unlock button shows on a free map" % variant)
	menu.queue_free()
	await get_tree().process_frame


## No frames pass inside, so no answer of a real request can get between the emitted signals.
func _test_dialog() -> void:
	var closed_with: Array[bool] = []
	var dialog: PaywallDialog = _open_dialog(closed_with)
	var client: PaymentClient = dialog.get_client()
	client.catalog_loaded.emit(
			[{"product_id": "map_gallery", "map_id": PAID_MAP, "title": "Gallery", "amount": "199.00", "currency": "RSD"}],
			[{"charity_id": "kids_health", "title": "A"}, {"charity_id": "kids_homes", "title": "B"},
				{"charity_id": "food_aid", "title": "C"}])
	_check(dialog.get_state() == "choose", "dialog: the catalog gives state '%s'" % dialog.get_state())
	var donate: Button = dialog.get("_donate_button")
	_check("199" in donate.text, "dialog: the donate button says '%s'" % donate.text)
	client.purchase_started.emit("PH1", "http://x")
	_check(dialog.get_state() == "waiting", "dialog: a started purchase gives state '%s'" % dialog.get_state())
	# The real client saves the map before it reports "paid".
	PaymentStore.mark_unlocked(PAID_MAP)
	client.purchase_finished.emit("PH1", PAID_MAP, "paid")
	_check(dialog.get_state() == "paid", "dialog: a paid purchase gives state '%s'" % dialog.get_state())
	(dialog.get("_ok_button") as Button).pressed.emit()
	var unlocked: bool = PaymentStore.is_unlocked(PAID_MAP)
	_check(closed_with == [unlocked], "dialog: OK closed with %s, unlocked is %s" % [closed_with, unlocked])
	PaymentStore.set_unlocked_maps(PackedStringArray())

	dialog = _open_dialog(closed_with)
	dialog.get_client().request_failed.emit("server_unreachable", "")
	_check(dialog.get_state() == "error", "dialog: an unreachable server gives state '%s'" % dialog.get_state())
	var message: Label = dialog.get("_message")
	_check("not reachable" in message.text, "dialog: the error says '%s'" % message.text)
	dialog.free()

	dialog = _open_dialog(closed_with)
	dialog.get_client().purchase_started.emit("PH2", "http://x")
	dialog.get_client().purchase_finished.emit("PH2", PAID_MAP, "failed")
	_check(dialog.get_state() == "failed", "dialog: a failed purchase gives state '%s'" % dialog.get_state())
	dialog.free()


func _open_dialog(closed_with: Array[bool]) -> PaywallDialog:
	var dialog := PaywallDialog.new()
	add_child(dialog)
	dialog.get_client().open_browser = false
	dialog.closed.connect(func(unlocked: bool) -> void: closed_with.append(unlocked))
	dialog.open(PAID_MAP)
	return dialog


func _ids(maps: Array[Dictionary]) -> Array[String]:
	var ids: Array[String] = []
	for entry: Dictionary in maps:
		ids.append(String(entry["id"]))
	return ids


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _watchdog() -> void:
	await get_tree().create_timer(TIMEOUT).timeout
	print("PAYWALL TEST: FAIL (timeout)")
	get_tree().quit(1)
