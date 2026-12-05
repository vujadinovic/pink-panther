extends Node
## Clouseau's abilities: net (I), lasso (O), fake diamond (P) and the Enter boost.
## Run: godot --headless --fixed-fps 60 res://tests/abil_c/abil_c_test.tscn (the fixed rate keeps effect timers and physics frames in step)
## All cases happen in the Panther's start room (tiles x 1..14, y 2..9): no walls between the characters.

const TILE: float = 64.0

var _failures: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_loadout()
	await _test_net_hit()
	await _test_net_miss()
	await _test_net_cut()
	await _test_lasso()
	await _test_lasso_miss()
	await _test_lure_hit()
	await _test_lure_miss()
	await _test_lure_range()
	_test_boost_key()
	if _failures.is_empty():
		print("ABIL-C TEST: PASS")
		get_tree().quit(0)
	else:
		for f in _failures:
			print("  FAIL: ", f)
		print("ABIL-C TEST: FAIL (%d)" % _failures.size())
		get_tree().quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


## A fresh match; Clouseau and the Panther stand still at the given tiles (centers), Clouseau looks right.
func _setup(clouseau_tile: Vector2, panther_tile: Vector2) -> Dictionary:
	var match_node := (load("res://scenes/match/match.tscn") as PackedScene).instantiate() as Match
	match_node.countdown_time = 0.0
	add_child(match_node)
	await _frames(3)
	var clouseau: Character = match_node.get_character(Roles.CLOUSEAU)
	var panther: Character = match_node.get_character(Roles.PANTHER)
	var clouseau_input := ScriptedInput.new()
	clouseau.set_input(clouseau_input)
	var panther_input := ScriptedInput.new()
	panther.set_input(panther_input)
	clouseau.global_position = clouseau_tile * TILE
	panther.global_position = panther_tile * TILE
	clouseau.velocity = Vector2.ZERO
	panther.velocity = Vector2.ZERO
	clouseau.facing = Vector2.RIGHT
	await _frames(2)
	return {"match": match_node, "clouseau": clouseau, "panther": panther,
			"cin": clouseau_input, "pin": panther_input}


func _end(match_node: Match) -> void:
	match_node.queue_free()
	await _frames(2)
	MatchState.reset()


func _objects(match_node: Match) -> int:
	return match_node.get_map().get_ability_objects_root().get_child_count()


func _test_loadout() -> void:
	var s: Dictionary = await _setup(Vector2(3.5, 7.5), Vector2(12.5, 4.5))
	var clouseau := s["clouseau"] as Character
	var slots: AbilitySlots = clouseau.get_abilities()
	var ids: Array[StringName] = [&"net", &"lasso", &"lure"]
	var cooldowns: Array[float] = [7.5, 10.0, 22.5]
	for i in 3:
		var ability: Ability = slots.get_ability(i)
		_check(ability != null and ability.ability_id == ids[i], "slot %d is not '%s'" % [i, ids[i]])
		_check(ability != null and ability.cooldown == cooldowns[i], "slot %d cooldown is %s" % [i, str(ability.cooldown) if ability != null else "none"])
	_check(not clouseau.roll_enabled and clouseau.boost_enabled, "Clouseau must have the boost and no roll")
	_check(InputMap.has_action("p2_boost"), "no p2_boost action")
	await _end(s["match"] as Match)


func _test_net_hit() -> void:
	var s: Dictionary = await _setup(Vector2(3.5, 7.5), Vector2(5.5, 7.5))
	var match_node := s["match"] as Match
	var clouseau := s["clouseau"] as Character
	(s["cin"] as ScriptedInput).press(0)
	_check(clouseau.get_abilities().get_cooldown_left(0) > 7.4, "the net has no 7.5 s cooldown")
	_check(_objects(match_node) == 1, "the net object was not made")
	await _frames(30)
	_check(MatchState.has_effect(Roles.PANTHER, &"netted"), "the net did not reach a Panther 2 tiles away")
	_check(MatchState.phase == MatchTypes.Phase.PLAYING, "the match ended before the net closed")
	await _frames(45)
	_check(MatchState.phase == MatchTypes.Phase.ENDED and MatchState.winner == Roles.CLOUSEAU
			and MatchState.end_reason == MatchTypes.REASON_CAUGHT, "a net hit is not a win for Clouseau (%s, %s)" % [MatchState.winner, MatchState.end_reason])
	await _end(match_node)


## One throw at a Panther 2 tiles away. `scissors_frame`: physics frame (counted from the throw) at which the
## Panther presses I (may be negative: before the throw); 999 = never. Returns { "t": frame of the net's arrival (0 = never), "caught": bool, "cut": bool }.
func _net_run(scissors_frame: int) -> Dictionary:
	var s: Dictionary = await _setup(Vector2(3.5, 7.5), Vector2(5.5, 7.5))
	var match_node := s["match"] as Match
	var panther := s["panther"] as Character
	# The Panther's slot 0 is the Scissors. Frames count from the throw (negative = before it).
	var arrival: int = 0
	var cut_seen: bool = false
	for frame in range(-40, 150):
		if frame == 0:
			(s["cin"] as ScriptedInput).press(0)
		if frame == scissors_frame:
			(s["pin"] as ScriptedInput).press(0)
		await _frames(1)
		if arrival == 0 and MatchState.has_effect(Roles.PANTHER, &"netted"):
			arrival = frame + 1
		for object: Node in match_node.get_map().get_ability_objects_root().get_children():
			var net := object as NetProjectile
			if net != null and net.stage == NetProjectile.Stage.CUT:
				cut_seen = true
	var result: Dictionary = {"t": arrival, "caught": MatchState.phase == MatchTypes.Phase.ENDED
			and MatchState.winner == Roles.CLOUSEAU, "cut": cut_seen, "panther": panther != null}
	await _end(match_node)
	return result


func _test_net_cut() -> void:
	# Reference run without scissors: when does the net arrive?
	var base: Dictionary = await _net_run(999)
	var t: int = int(base["t"])
	_check(t > 0 and bool(base["caught"]), "reference run: the net did not catch (t=%d)" % t)
	# Scissors 0.4 s (24 frames) before the arrival: cut. 0.6 s before: too early. 0.4 s after: cut. 0.6 s after: too late.
	var early_ok: Dictionary = await _net_run(t - 24)
	_check(bool(early_ok["cut"]) and not bool(early_ok["caught"]), "scissors 0.4 s before the net: cut=%s caught=%s" % [early_ok["cut"], early_ok["caught"]])
	var early_late: Dictionary = await _net_run(t - 36)
	_check(not bool(early_late["cut"]) and bool(early_late["caught"]), "scissors 0.6 s before the net should be too early")
	var after_ok: Dictionary = await _net_run(t + 24)
	_check(bool(after_ok["cut"]) and not bool(after_ok["caught"]), "scissors 0.4 s after the net: cut=%s caught=%s" % [after_ok["cut"], after_ok["caught"]])
	var after_late: Dictionary = await _net_run(t + 36)
	_check(not bool(after_late["cut"]) and bool(after_late["caught"]), "scissors 0.6 s after the net should be too late")


func _test_net_miss() -> void:
	# 5 tiles away: farther than the 4 tile range.
	var s: Dictionary = await _setup(Vector2(3.5, 7.5), Vector2(8.5, 7.5))
	var match_node := s["match"] as Match
	var rig := ClouseauArmRig.for_character(s["clouseau"] as Character)
	(s["cin"] as ScriptedInput).press(0)
	await _frames(20)
	_check(rig.visible, "the throwing arm is not shown")
	await _frames(100)
	_check(not MatchState.has_effect(Roles.PANTHER, &"netted"), "the net reached farther than 4 tiles")
	_check(MatchState.phase == MatchTypes.Phase.PLAYING, "a missed net ended the match")
	_check(_objects(match_node) == 0, "the missed net was not hauled back")
	_check(not rig.visible, "the arm stays out after the net came back")
	await _end(match_node)


func _test_lasso() -> void:
	var s: Dictionary = await _setup(Vector2(2.5, 7.5), Vector2(9.5, 7.5))
	var match_node := s["match"] as Match
	var clouseau := s["clouseau"] as Character
	var panther := s["panther"] as Character
	(s["cin"] as ScriptedInput).press(1)
	_check(clouseau.get_abilities().get_cooldown_left(1) > 9.9, "the lasso has no 10 s cooldown")
	await _frames(50)
	_check(MatchState.has_effect(Roles.PANTHER, &"lasso"), "the lasso did not catch a Panther 7 tiles away")
	_check(is_equal_approx(MatchState.get_speed_multiplier(Roles.PANTHER), 0.9), "lasso slow is %f" % MatchState.get_speed_multiplier(Roles.PANTHER))
	_check(MatchState.get_effect_time_left(Roles.PANTHER, &"lasso") > 1.0 and MatchState.get_effect_time_left(Roles.PANTHER, &"lasso") <= 2.0, "the lasso does not last 2 s")
	# He runs away: the rope stops him at 10 tiles.
	(s["pin"] as ScriptedInput).move = Vector2.RIGHT
	var farthest: float = 0.0
	for i in 60:
		await _frames(1)
		farthest = maxf(farthest, panther.global_position.distance_to(clouseau.global_position))
	_check(farthest <= 10.0 * TILE + 2.0, "the Panther got %.0f px away (leash is 640)" % farthest)
	_check(farthest > 10.0 * TILE - 30.0, "the Panther did not reach the end of the leash (%.0f)" % farthest)
	(s["pin"] as ScriptedInput).move = Vector2.ZERO
	await _frames(20)
	var before_pull: float = panther.global_position.distance_to(clouseau.global_position)
	# Wait for the rope to let go: the Panther is pulled 1 tile toward Clouseau.
	var guard: int = 0
	while MatchState.has_effect(Roles.PANTHER, &"lasso") and guard < 400:
		await _frames(1)
		guard += 1
	await _frames(30)
	var after_pull: float = panther.global_position.distance_to(clouseau.global_position)
	_check(absf((before_pull - after_pull) - TILE) < 12.0, "the pull moved the Panther %.0f px (want 64)" % (before_pull - after_pull))
	await _frames(40)
	_check(_objects(match_node) == 0, "the lasso object stays after it let go")
	_check(MatchState.phase == MatchTypes.Phase.PLAYING, "the lasso ended the match")
	await _end(match_node)


func _test_lasso_miss() -> void:
	# 9 tiles away: farther than the 8 tile range.
	var s: Dictionary = await _setup(Vector2(1.5, 7.5), Vector2(10.5, 7.5))
	var match_node := s["match"] as Match
	(s["cin"] as ScriptedInput).press(1)
	await _frames(90)
	_check(not MatchState.has_effect(Roles.PANTHER, &"lasso"), "the lasso reached farther than 8 tiles")
	_check(_objects(match_node) == 0, "the missed lasso was not hauled back")
	await _end(match_node)


func _test_lure_hit() -> void:
	# 5 tiles away: inside the 6 tile range.
	var s: Dictionary = await _setup(Vector2(2.5, 7.5), Vector2(7.5, 7.5))
	var match_node := s["match"] as Match
	var clouseau := s["clouseau"] as Character
	var panther := s["panther"] as Character
	(s["cin"] as ScriptedInput).press(2)
	_check(clouseau.get_abilities().get_cooldown_left(2) > 22.4, "the fake diamond has no 22.5 s cooldown")
	await _frames(70)
	_check(MatchState.has_effect(Roles.PANTHER, &"charm"), "the glint did not charm a Panther 5 tiles away")
	_check(not MatchState.can_act(Roles.PANTHER), "a charmed Panther can use abilities")
	_check(not MatchState.can_move(Roles.CLOUSEAU), "Clouseau does not stand still while he waves the diamond")
	_check(MatchState.get_effect_time_left(Roles.PANTHER, &"charm") > 2.0, "the charm is shorter than 3 s")
	# The Panther's keys are ignored: he walks toward Clouseau even if he pushes away.
	(s["pin"] as ScriptedInput).move = Vector2.RIGHT
	var start_x: float = panther.global_position.x
	await _frames(30)
	_check(panther.global_position.x < start_x - 20.0, "the charmed Panther does not walk toward Clouseau (moved %.0f)" % (panther.global_position.x - start_x))
	_check(absf(panther.move_speed - panther.max_speed * 0.2) < 4.0, "the charmed Panther walks %.0f px/s (want 20%% = %.0f)" % [panther.move_speed, panther.max_speed * 0.2])
	_check(not panther.request_roll(), "a charmed Panther rolled")
	(s["pin"] as ScriptedInput).move = Vector2.ZERO
	# At 20% speed he covers only about 3.6 tiles in 3 s: he does not reach Clouseau from 5 tiles.
	await _frames(170)
	_check(not MatchState.has_effect(Roles.PANTHER, &"charm"), "the charm did not end")
	_check(MatchState.phase == MatchTypes.Phase.PLAYING, "a charmed Panther 5 tiles away was caught")
	_check(panther.global_position.x < start_x - 150.0 and panther.global_position.x > 3.5 * TILE, "the charm moved him %.0f px" % (start_x - panther.global_position.x))
	_check(MatchState.can_move(Roles.CLOUSEAU), "Clouseau stays rooted after the charm")
	await _end(match_node)

	# A Panther 3 tiles away is led to Clouseau and caught by the touch.
	var near: Dictionary = await _setup(Vector2(2.5, 7.5), Vector2(5.5, 7.5))
	(near["cin"] as ScriptedInput).press(2)
	await _frames(240)
	_check(MatchState.phase == MatchTypes.Phase.ENDED and MatchState.winner == Roles.CLOUSEAU, "a Panther charmed from 3 tiles was not caught")
	await _end(near["match"] as Match)


func _test_lure_miss() -> void:
	# Aimed away from the Panther.
	var s: Dictionary = await _setup(Vector2(8.5, 7.5), Vector2(2.5, 7.5))
	var match_node := s["match"] as Match
	var clouseau := s["clouseau"] as Character
	(s["cin"] as ScriptedInput).press(2)
	await _frames(20)
	_check(MatchState.can_move(Roles.CLOUSEAU), "Clouseau is rooted before the glint hit anything")
	await _frames(120)
	_check(not MatchState.has_effect(Roles.PANTHER, &"charm"), "the glint hit a Panther behind Clouseau")
	_check(_objects(match_node) == 0, "the missed glint was not cleaned up")
	_check(not ClouseauArmRig.for_character(clouseau).visible, "the arm stays out after a miss")
	await _end(match_node)


func _test_lure_range() -> void:
	# 7 tiles away: outside the 6 tile range.
	var s: Dictionary = await _setup(Vector2(2.5, 7.5), Vector2(9.5, 7.5))
	(s["cin"] as ScriptedInput).press(2)
	await _frames(100)
	_check(not MatchState.has_effect(Roles.PANTHER, &"charm"), "the glint reached farther than 6 tiles")
	await _end(s["match"] as Match)


func _test_boost_key() -> void:
	var has_enter: bool = false
	for event: InputEvent in InputMap.action_get_events("p2_boost"):
		var key := event as InputEventKey
		if key != null and key.physical_keycode == KEY_ENTER:
			has_enter = true
	_check(has_enter, "the boost is not on Enter")
	_check(InputMap.action_get_events("p2_roll").is_empty(), "p2_roll still has keys")
