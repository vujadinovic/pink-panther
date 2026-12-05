extends Node
## Paint Spill (Panther, slot 2 / key O) test.
## Run: godot --headless --fixed-fps 60 res://tests/abil_p/paint_spill_test.tscn
## Must end with "PAINT SPILL TEST: PASS".

const SLOT: int = 1
const EFFECT: StringName = &"paint_slip"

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
		print("PAINT SPILL TEST: PASS")
		get_tree().quit(0)
	else:
		for f in _failures:
			print("  FAIL: ", f)
		print("PAINT SPILL TEST: FAIL (%d)" % _failures.size())
		get_tree().quit(1)


func _test(match_node: Match) -> void:
	var panther: Character = match_node.get_character(Roles.PANTHER)
	var clouseau: Character = match_node.get_character(Roles.CLOUSEAU)
	var panther_input := ScriptedInput.new()
	panther.set_input(panther_input)
	var clouseau_input := ScriptedInput.new()
	clouseau.set_input(clouseau_input)
	var ability := panther.get_abilities().get_ability(SLOT) as PaintSpillAbility
	_check(ability != null, "slot 2 (key O) is not Paint Spill")
	if ability == null:
		return
	_check(is_equal_approx(ability.cooldown, 7.5), "cooldown is %.1f, not 7.5" % ability.cooldown)

	# Range: half the sight radius, and walls cut the triangle short.
	_check(is_equal_approx(_reach(ability, _cell(8, 8), Vector2.RIGHT), panther.get_vision_radius() * 0.5),
		"the triangle is not half the sight radius long in an open room")
	var open: PackedVector2Array = ability._build_triangle(_cell(8, 8), Vector2.RIGHT)
	var arc_ok: bool = true
	for i in range(1, open.size() - 1):
		arc_ok = arc_ok and absf(open[i].length() - panther.get_vision_radius() * 0.5) < 0.5
	_check(arc_ok, "the far end is not an arc of the range circle")
	var near_wall: float = _reach(ability, _cell(13, 3), Vector2.RIGHT)
	_check(near_wall < 120.0, "the wall did not cut the triangle: %.0f px" % near_wall)

	# Spill right, Clouseau 2 tiles in front: he slips.
	panther.position = _cell(8, 8)
	clouseau.position = _cell(10, 8)
	panther.facing = Vector2.RIGHT
	await _frames(2)
	_check(panther.request_ability(SLOT), "Paint Spill did not activate")
	_check(not panther.request_ability(SLOT), "Paint Spill ignored its cooldown")
	await _frames(2)
	_check(match_node.get_map().get_ability_objects_root().get_child_count() == 1, "no puddle was spawned")
	# He stands at half the range; the paint spreads over 0.4 s, so it reaches him after ~0.2 s.
	_check(not MatchState.has_effect(Roles.CLOUSEAU, EFFECT), "Clouseau slipped before the paint reached him")
	var waited: int = 0
	while not MatchState.has_effect(Roles.CLOUSEAU, EFFECT) and waited < 30:
		await _frames(1)
		waited += 1
	_check(waited >= 8 and waited <= 16, "the paint reached Clouseau after %d frames, not ~12" % (waited + 2))
	_check(MatchState.has_effect(Roles.CLOUSEAU, EFFECT), "Clouseau did not slip")
	_check(not MatchState.can_move(Roles.CLOUSEAU), "the slipped Clouseau can move")
	_check(not MatchState.can_act(Roles.CLOUSEAU), "the slipped Clouseau can use abilities")
	_check(not MatchState.has_effect(Roles.PANTHER, EFFECT), "the paint hit the Panther")
	var lying: Vector2 = clouseau.position
	clouseau_input.move = Vector2.DOWN
	clouseau_input.press_roll()
	await _frames(30)
	_check(clouseau.position.distance_to(lying) < 1.0, "the slipped Clouseau moved or rolled")
	_check(absf(clouseau.get_visual().rotation) > 1.0, "Clouseau's sprite does not lie on the floor")
	# While he lies in the paint the Panther can run into him and is not caught.
	_check(not MatchState.is_catchable(Roles.PANTHER), "the Panther can be caught while Clouseau lies in the paint")
	panther.position = clouseau.position
	await _frames(5)
	_check(MatchState.is_playing(), "the Panther was caught by a stunned Clouseau")
	panther.position = _cell(8, 8)

	# 1.5 s stun. He is still in the paint, but he must step out before he slips again.
	clouseau_input.move = Vector2.ZERO
	await _frames(70)
	_check(not MatchState.has_effect(Roles.CLOUSEAU, EFFECT), "the stun lasts longer than 1.5 s")
	_check(MatchState.can_move(Roles.CLOUSEAU), "Clouseau cannot move after the stun")
	await _frames(20)
	_check(not MatchState.has_effect(Roles.CLOUSEAU, EFFECT), "Clouseau slipped again without leaving the paint")
	_check(absf(clouseau.get_visual().rotation) < 0.01, "Clouseau's sprite did not stand up")

	# Out of the paint and back in: he slips again.
	clouseau.position = _cell(10, 3)
	await _frames(3)
	_check(not MatchState.has_effect(Roles.CLOUSEAU, EFFECT), "Clouseau slipped outside the paint")
	clouseau.position = _cell(10, 8)
	await _frames(3)
	_check(MatchState.has_effect(Roles.CLOUSEAU, EFFECT), "Clouseau did not slip on the second step in")

	# The puddle dries after its lifetime (8 s).
	await _frames(int(ability.puddle_lifetime * 60.0))
	_check(match_node.get_map().get_ability_objects_root().get_child_count() == 0, "the puddle did not dry")

	# A roll jumps over the paint: spill down, Clouseau rolls right across it and lands past it.
	panther.position = _cell(10, 3)
	panther.facing = Vector2.DOWN
	clouseau.position = _cell(7, 6)
	await _frames(2)
	_check(panther.request_ability(SLOT), "Paint Spill did not activate a second time")
	await _frames(30)
	var puddle := match_node.get_map().get_ability_objects_root().get_child(0) as PaintPuddle
	clouseau_input.move = Vector2.RIGHT
	await _frames(3)
	_check(clouseau.request_roll(), "Clouseau could not roll")
	clouseau_input.move = Vector2.ZERO
	var crossed: bool = false
	for i in 40:
		await _frames(1)
		if clouseau.anim == &"roll":
			crossed = crossed or Geometry2D.is_point_in_polygon(clouseau.global_position - puddle._spill_point, puddle._spread_points())
	_check(crossed, "the roll did not pass over the paint")
	_check(not Geometry2D.is_point_in_polygon(clouseau.global_position - puddle._spill_point, puddle._spread_points()), "the roll landed in the paint")
	_check(not MatchState.has_effect(Roles.CLOUSEAU, EFFECT), "Clouseau slipped while he rolled over the paint")
	# Clouseau is up again: now a touch catches the Panther.
	_check(MatchState.is_catchable(Roles.PANTHER), "the Panther stayed uncatchable after the stun")
	panther.position = clouseau.position
	await _frames(3)
	_check(MatchState.winner == Roles.CLOUSEAU, "the Panther was not caught after the stun")


## Longest reach (px) of a spill from `origin` toward `dir`.
func _reach(ability: PaintSpillAbility, origin: Vector2, dir: Vector2) -> float:
	var best: float = 0.0
	for p: Vector2 in ability._build_triangle(origin, dir):
		best = maxf(best, p.dot(dir))
	return best


func _cell(x: int, y: int) -> Vector2:
	return (Vector2(x, y) + Vector2(0.5, 0.5)) * Map.TILE


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
