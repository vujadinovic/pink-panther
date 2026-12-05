extends Node
## Scissors (Panther, slot 1 / key I) test.
## Run: godot --headless --fixed-fps 60 res://tests/abil_p/scissors_test.tscn
## Must end with "SCISSORS TEST: PASS".

const SLOT: int = 0

var _failures: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var match_node := (load("res://scenes/match/match.tscn") as PackedScene).instantiate() as Match
	match_node.countdown_time = 0.0
	add_child(match_node)
	await _frames(3)
	await _test(match_node)
	match_node.queue_free()
	await _frames(2)
	MatchState.reset()
	if _failures.is_empty():
		print("SCISSORS TEST: PASS")
		get_tree().quit(0)
	else:
		for f in _failures:
			print("  FAIL: ", f)
		print("SCISSORS TEST: FAIL (%d)" % _failures.size())
		get_tree().quit(1)


func _test(match_node: Match) -> void:
	var panther: Character = match_node.get_character(Roles.PANTHER)
	panther.set_input(ScriptedInput.new())
	var ability := panther.get_abilities().get_ability(SLOT) as ScissorsAbility
	_check(ability != null, "slot 1 (key I) is not Scissors")
	if ability == null:
		return
	_check(is_equal_approx(ability.cooldown, 2.5), "cooldown is %.1f, not 2.5" % ability.cooldown)

	_check(panther.request_ability(SLOT), "Scissors did not activate")
	_check(not panther.request_ability(SLOT), "Scissors ignored its cooldown")
	await _frames(2)
	_check(ability.is_cutting(), "the scissors are not out")
	_check(MatchState.has_effect(Roles.PANTHER, ScissorsAbility.CUT_EFFECT), "no cut window effect")
	_check(MatchState.can_move(Roles.PANTHER), "the Panther cannot move while cutting")

	# The window closes after 0.5 s.
	await _frames(int(ability.cut_window * 60.0) + 2)
	_check(not ability.is_cutting(), "the scissors stay out longer than the window")
	_check(not MatchState.has_effect(Roles.PANTHER, ScissorsAbility.CUT_EFFECT), "the cut window stays open")
	_check(not panther.request_ability(SLOT), "Scissors ready again before 5 s")

	# Ready again after 5 s.
	await _frames(int((ability.cooldown - ability.cut_window) * 60.0) + 2)
	_check(panther.request_ability(SLOT), "Scissors not ready after 5 s")


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
