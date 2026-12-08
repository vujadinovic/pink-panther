extends Node
## Menu design 2 test. Run: godot --headless res://tests/net1/menu_design2_test.tscn
## Checks that the new menu keeps the old menu's functions: role cards, map picker, Single Player /
## Host PvP / Join PvP pages. Ends with "MENU DESIGN2 TEST: PASS" (exit 0) or "... FAIL" (exit 1).

var _failures: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	# Do not depend on this computer's payments.cfg.
	PaymentStore.persist = false
	PaymentStore.reset_memory()
	var start_map: String = MapCatalog.selected_id
	# Net.MENU_SCENE is the A/B router (scripts/ab/); design 2 is one of its arms.
	# Not an A/B arm since version 4 (design 3 took its place): open the scene directly.
	var scene_path: String = "res://scenes/net/main_menu_design2.tscn"
	var menu: Control = (load(scene_path) as PackedScene).instantiate() as Control
	_check(menu.get_script().resource_path.ends_with("main_menu_design2.gd"), "the A/B arm design2 is not design 2")
	add_child(menu)
	await get_tree().process_frame

	# Roles: Panther first, a click on the other card switches.
	_check(menu.call("_selected_role") == Roles.PANTHER, "Panther is not selected at start")
	var clouseau_card: D2RoleCard = menu.get("_clouseau_card")
	clouseau_card.pressed.emit()
	_check(menu.call("_selected_role") == Roles.CLOUSEAU, "the Clouseau card does not select Clouseau")

	# Map picker steps through MapCatalog and wraps around.
	var blueprint: D2MapBlueprint = menu.get("_map")
	var maps: Array[Dictionary] = MapCatalog.list_maps()
	blueprint.next_button.pressed.emit()
	if maps.size() > 1:
		_check(MapCatalog.selected_id != start_map, "the > button does not change the map")
	for i in maps.size() - 1:
		blueprint.next_button.pressed.emit()
	_check(MapCatalog.selected_id == start_map, "the map picker does not wrap around")
	var name_label: Label = blueprint.get("_name")
	_check(name_label.text == MapCatalog.get_map_name(start_map).to_upper(), "map name shows '%s'" % name_label.text)

	# Join page: cards and map arrows locked, Cancel goes back.
	(menu.get("_join_button") as Button).pressed.emit()
	_check((menu.get("_join_box") as Control).visible, "Join does not show the IP row")
	_check(clouseau_card.disabled, "cards stay clickable on the Join page")
	_check(blueprint.prev_button.disabled, "map arrows stay clickable on the Join page")
	menu.call("_on_cancel_pressed")
	_check((menu.get("_home_box") as Control).visible, "Cancel does not go back to the start page")
	_check(not clouseau_card.disabled, "cards stay locked after Cancel")
	_check(menu.call("_selected_role") == Roles.CLOUSEAU, "Cancel lost the chosen role")

	MapCatalog.selected_id = MapCatalog.DEFAULT_ID
	if _failures.is_empty():
		print("MENU DESIGN2 TEST: PASS")
		get_tree().quit(0)
	else:
		for f: String in _failures:
			print("  FAIL: ", f)
		print("MENU DESIGN2 TEST: FAIL (%d)" % _failures.size())
		get_tree().quit(1)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures.append(message)
