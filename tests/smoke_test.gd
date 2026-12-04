extends Node
## Foundation smoke test. Run: godot --headless res://tests/smoke_test.tscn

const AUTOLOAD_NAMES: Array[String] = ["MatchState", "LocalView", "Net", "NetSync"]
const ARCHIVED_CLASSES: Array[String] = [
	"Player", "PlayerVisual", "Inspector", "PaintableWall", "HazardArea", "Key" + "Colors",
]
const INPUT_ACTIONS: Array[String] = [
	"p1_move_left", "p1_move_right", "p1_move_up", "p1_move_down",
	"p1_ability_1", "p1_ability_2", "p1_ability_3",
	"p2_move_left", "p2_move_right", "p2_move_up", "p2_move_down",
	"p2_ability_1", "p2_ability_2", "p2_ability_3",
	"switch_view", "restart",
]
const OLD_ACTIONS: Array[String] = ["dodge", "paint", "throw", "interact"]

var _failures: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_boot()
	# Later phases add: await _test_characters(), _test_map(), _test_match(), _test_objectives(),
	# _test_abilities(), _test_fog(), _test_network_hooks()
	if _failures.is_empty():
		print("SMOKE TEST: PASS")
		get_tree().quit(0)
	else:
		for f in _failures:
			print("  FAIL: ", f)
		print("SMOKE TEST: FAIL (%d)" % _failures.size())
		get_tree().quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _test_boot() -> void:
	await _frames(1)
	for autoload_name: String in AUTOLOAD_NAMES:
		_check(get_node_or_null("/root/" + autoload_name) != null, "autoload missing: " + autoload_name)
	_check(not Net.is_networked(), "Net must be local")
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		var global_name: String = str(entry["class"])
		_check(not ARCHIVED_CLASSES.has(global_name), "archived class is loaded: " + global_name)
	for action: String in INPUT_ACTIONS:
		_check(InputMap.has_action(action), "input action missing: " + action)
	for action: String in OLD_ACTIONS:
		_check(not InputMap.has_action(action), "old input action still exists: " + action)
