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
	await _test_characters()
	# Later phases add: _test_map(), _test_match(), _test_objectives(),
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


func _scripted(character: Character) -> ScriptedInput:
	var scripted := ScriptedInput.new()
	character.set_input(scripted)
	return scripted


func _test_characters() -> void:
	var room: Node2D = (load("res://scenes/characters/character_test.tscn") as PackedScene).instantiate()
	add_child(room)
	await _frames(2)
	var panther := room.get_node("Panther") as Character
	var clouseau := room.get_node("Clouseau") as Character
	var panther_input: ScriptedInput = _scripted(panther)
	_scripted(clouseau)
	var panther_start: Vector2 = panther.position
	var clouseau_start: Vector2 = clouseau.position
	panther_input.move = Vector2.RIGHT
	await _frames(30)
	_check(panther.position.x - panther_start.x > 120.0, "Panther did not move right")
	_check(panther.facing.x > 0.9, "Panther does not face right")
	_check(clouseau.position.distance_to(clouseau_start) < 1.0, "Clouseau moved without input")
	_check(panther.is_locally_controlled(), "Panther is not locally controlled")
	panther_input.move = Vector2.ZERO
	await _frames(10)
	panther.position = Vector2(200, 384)
	var forced_start: float = panther.position.x
	panther.start_forced_move(Vector2.RIGHT * 840.0, Vector2.RIGHT * 320.0, 0.32, &"roll")
	_check(panther.is_forced_moving(), "forced move did not start")
	await _frames(21)
	var covered: float = panther.position.x - forced_start
	_check(not panther.is_forced_moving(), "forced move did not end")
	_check(covered > 150.0 and covered < 260.0, "forced move covered %.0f px" % covered)
	_check(Character.find(get_tree(), Roles.CLOUSEAU) == clouseau, "Character.find(clouseau) failed")
	panther.position = Vector2(1100, 200)
	panther_input.move = Vector2.RIGHT
	await _frames(60)
	_check(panther.position.x < 1280.0 and panther.position.x > 1200.0, "wall did not stop the Panther: x=%.0f" % panther.position.x)
	room.queue_free()
	await _frames(2)
