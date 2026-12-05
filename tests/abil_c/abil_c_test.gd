extends Node
## Clouseau's abilities: speed up (I), lasso (O), blackout (P), the Enter boost, and the net (out of the
## loadout now; the net cases put it back into slot I for their run).
## Run: godot --headless --fixed-fps 60 res://tests/abil_c/abil_c_test.tscn (the fixed rate keeps effect timers and physics frames in step)
## All cases happen in the Panther's start room (tiles x 1..14, y 2..9): no walls between the characters.

const TILE: float = 64.0

var _failures: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_loadout()
	await _test_speed_up()
	var loadout := load("res://scenes/abilities/clouseau/clouseau_loadout.tres") as AbilityLoadout
	var slot0: PackedScene = loadout.slots[0]
	loadout.slots[0] = load("res://scenes/abilities/clouseau/net.tscn") as PackedScene
	await _test_net_hit()
	await _test_net_miss()
	await _test_net_cut()
	loadout.slots[0] = slot0
	await _test_lasso()
	await _test_lasso_miss()
	await _test_lasso_near()
	await _test_lasso_cut()
	await _test_blackout()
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
	var ids: Array[StringName] = [&"speed_up", &"lasso", &"blackout"]
	var cooldowns: Array[float] = [10.0, 10.0, 22.5]
	for i in 3:
		var ability: Ability = slots.get_ability(i)
		_check(ability != null and ability.ability_id == ids[i], "slot %d is not '%s'" % [i, ids[i]])
		_check(ability != null and ability.cooldown == cooldowns[i], "slot %d cooldown is %s" % [i, str(ability.cooldown) if ability != null else "none"])
	_check(clouseau.roll_enabled and clouseau.boost_enabled, "Clouseau must have the roll and the boost")
	_check(InputMap.has_action("p2_boost"), "no p2_boost action")
	await _end(s["match"] as Match)


func _test_speed_up() -> void:
	var s: Dictionary = await _setup(Vector2(3.5, 7.5), Vector2(12.5, 4.5))
	var clouseau := s["clouseau"] as Character
	var cin := s["cin"] as ScriptedInput
	cin.move = Vector2.RIGHT
	await _frames(20)
	var x0: float = clouseau.global_position.x
	await _frames(10)
	var normal: float = clouseau.global_position.x - x0
	cin.press(0)
	_check(clouseau.get_abilities().get_cooldown_left(0) > 9.9, "speed up has no 10 s cooldown")
	await _frames(2)
	x0 = clouseau.global_position.x
	await _frames(10)
	var fast: float = clouseau.global_position.x - x0
	_check(fast > normal * 1.3, "speed up is not faster (%.1f px vs %.1f px)" % [fast, normal])
	cin.move = Vector2.ZERO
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
	# 7 tiles away: farther than the 6 tile range.
	var s: Dictionary = await _setup(Vector2(3.5, 7.5), Vector2(10.5, 7.5))
	var match_node := s["match"] as Match
	var rig := ClouseauArmRig.for_character(s["clouseau"] as Character)
	(s["cin"] as ScriptedInput).press(0)
	await _frames(20)
	_check(rig.visible, "the throwing arm is not shown")
	await _frames(100)
	_check(not MatchState.has_effect(Roles.PANTHER, &"netted"), "the net reached farther than 6 tiles")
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
	var guard: int = 0
	while not MatchState.has_effect(Roles.PANTHER, &"lasso") and guard < 90:
		await _frames(1)
		guard += 1
	_check(MatchState.has_effect(Roles.PANTHER, &"lasso"), "the lasso did not catch a Panther 7 tiles away")
	_check(MatchState.can_act(Roles.PANTHER), "a just lassoed Panther cannot use his Scissors (0.4 s grace)")
	_check(is_equal_approx(MatchState.get_speed_multiplier(Roles.PANTHER), 0.7), "pull speed is %f" % MatchState.get_speed_multiplier(Roles.PANTHER))
	_check(MatchState.get_effect_time_left(Roles.PANTHER, &"lasso") > 1.1, "the lasso pulls shorter than 1.2 s")
	await _frames(2)
	_check(not MatchState.can_move(Roles.CLOUSEAU), "Clouseau does not stand still while he hauls")
	# The Panther's keys are ignored: he is pulled toward Clouseau even if he pushes away.
	(s["pin"] as ScriptedInput).move = Vector2.RIGHT
	# The pull winds along a random wave, so it is measured as the distance to Clouseau.
	var start_gap: float = panther.global_position.distance_to(clouseau.global_position)
	var start_y: float = panther.global_position.y
	var side_max: float = 0.0
	await _frames(20)
	var early_pull: float = start_gap - panther.global_position.distance_to(clouseau.global_position)
	_check(early_pull > 8.0, "the lassoed Panther is not pulled toward Clouseau (came %.0f px closer)" % early_pull)
	_check(not panther.request_roll(), "a lassoed Panther rolled")
	await _frames(14)
	_check(not MatchState.can_act(Roles.PANTHER), "a lassoed Panther can use abilities after the 0.4 s grace")
	guard = 0
	while MatchState.has_effect(Roles.PANTHER, &"lasso") and guard < 200:
		await _frames(1)
		side_max = maxf(side_max, absf(panther.global_position.y - start_y))
		guard += 1
	var pulled: float = start_gap - panther.global_position.distance_to(clouseau.global_position)
	_check(pulled > 2.6 * TILE and pulled < 4.6 * TILE, "the lasso pulled him %.0f px closer (want about 3.5 tiles)" % pulled)
	_check(side_max > 8.0, "the pull is a straight line (%.0f px to the side at most)" % side_max)
	await _frames(10)
	_check(not panther.is_move_overridden(), "the pull goes on after the lasso")
	_check(MatchState.can_move(Roles.CLOUSEAU), "Clouseau stays rooted after the lasso")
	# He has his keys back.
	var free_x: float = panther.global_position.x
	await _frames(20)
	_check(panther.global_position.x > free_x + 20.0, "the Panther cannot walk away after the lasso")
	(s["pin"] as ScriptedInput).move = Vector2.ZERO
	await _frames(60)
	_check(_objects(match_node) == 0, "the lasso object stays after it let go")
	_check(MatchState.phase == MatchTypes.Phase.PLAYING, "the lasso ended the match")
	await _end(match_node)


## Lassoed from 2 tiles: the pull stops outside Clouseau's reach, so the lasso alone does not catch.
func _test_lasso_near() -> void:
	var s: Dictionary = await _setup(Vector2(2.5, 7.5), Vector2(4.5, 7.5))
	var panther := s["panther"] as Character
	var clouseau := s["clouseau"] as Character
	(s["cin"] as ScriptedInput).press(1)
	await _frames(120)
	_check(MatchState.phase == MatchTypes.Phase.PLAYING, "the lasso pulled the Panther into a catch")
	var gap: float = panther.global_position.distance_to(clouseau.global_position)
	_check(gap > 0.95 * TILE and gap < 1.6 * TILE, "the near pull left a gap of %.0f px" % gap)
	await _end(s["match"] as Match)


## One lasso throw at a Panther 4 tiles away. `scissors_frame`: physics frame (counted from the throw) at
## which the Panther presses I; 999 = never. Returns { "t": frame the loop landed (0 = never), "cut": bool,
## "pulled": px the Panther moved toward Clouseau, "free": nothing holds either of them at the end }.
func _lasso_run(scissors_frame: int) -> Dictionary:
	var s: Dictionary = await _setup(Vector2(2.5, 7.5), Vector2(6.5, 7.5))
	var match_node := s["match"] as Match
	var panther := s["panther"] as Character
	var start_x: float = panther.global_position.x
	var arrival: int = 0
	var cut_seen: bool = false
	for frame in range(-40, 150):
		if frame == 0:
			(s["cin"] as ScriptedInput).press(1)
		if frame == scissors_frame:
			(s["pin"] as ScriptedInput).press(0)
		await _frames(1)
		if arrival == 0 and MatchState.has_effect(Roles.PANTHER, &"lasso"):
			arrival = frame + 1
		for object: Node in match_node.get_map().get_ability_objects_root().get_children():
			var lasso := object as LassoProjectile
			if lasso != null and lasso.stage == LassoProjectile.Stage.CUT:
				cut_seen = true
	var free: bool = not MatchState.has_effect(Roles.PANTHER, &"lasso") and not MatchState.has_effect(Roles.PANTHER, &"lasso_silence") \
			and MatchState.can_move(Roles.CLOUSEAU) and not panther.is_move_overridden() and _objects(match_node) == 0
	var result: Dictionary = {"t": arrival, "cut": cut_seen, "pulled": start_x - panther.global_position.x, "free": free}
	await _end(match_node)
	return result


func _test_lasso_cut() -> void:
	var ref: Dictionary = await _lasso_run(999)
	var t: int = int(ref["t"])
	_check(t > 0 and not bool(ref["cut"]) and float(ref["pulled"]) > TILE, "the reference lasso did not pull (t=%d pulled=%.0f)" % [t, float(ref["pulled"])])
	# Scissors 0.15 s before the loop lands: cut. 0.3 s before: too early. 0.3 s after: cut. 0.5 s after: too late.
	var early_ok: Dictionary = await _lasso_run(t - 9)
	_check(bool(early_ok["cut"]) and float(early_ok["pulled"]) < 0.3 * TILE and bool(early_ok["free"]),
			"scissors 0.15 s before the lasso: cut=%s pulled=%.0f free=%s" % [early_ok["cut"], float(early_ok["pulled"]), early_ok["free"]])
	var early_late: Dictionary = await _lasso_run(t - 18)
	_check(not bool(early_late["cut"]) and float(early_late["pulled"]) > TILE, "scissors 0.3 s before the lasso should be too early")
	var after_ok: Dictionary = await _lasso_run(t + 18)
	_check(bool(after_ok["cut"]) and float(after_ok["pulled"]) < float(ref["pulled"]) - 0.5 * TILE and bool(after_ok["free"]),
			"scissors 0.3 s after the lasso: cut=%s pulled=%.0f free=%s" % [after_ok["cut"], float(after_ok["pulled"]), after_ok["free"]])
	var after_late: Dictionary = await _lasso_run(t + 30)
	_check(not bool(after_late["cut"]) and float(after_late["pulled"]) > TILE, "scissors 0.5 s after the lasso should be too late")


func _test_lasso_miss() -> void:
	# 9 tiles away: farther than the 8 tile range.
	var s: Dictionary = await _setup(Vector2(1.5, 7.5), Vector2(10.5, 7.5))
	var match_node := s["match"] as Match
	(s["cin"] as ScriptedInput).press(1)
	await _frames(90)
	_check(not MatchState.has_effect(Roles.PANTHER, &"lasso"), "the lasso reached farther than 8 tiles")
	_check(_objects(match_node) == 0, "the missed lasso was not hauled back")
	await _end(match_node)


func _test_blackout() -> void:
	# 3 tiles apart, nothing between them.
	var s: Dictionary = await _setup(Vector2(3.5, 7.5), Vector2(6.5, 7.5))
	var match_node := s["match"] as Match
	var clouseau := s["clouseau"] as Character
	var panther := s["panther"] as Character
	var spill := panther.get_abilities().get_ability(1) as PaintSpillAbility
	var spill_before: float = spill._build_triangle(Vector2(8.5, 7.5) * TILE, Vector2.UP).size()
	_check(Vision.can_see(clouseau, panther) and Vision.can_see(panther, clouseau), "they do not see each other before the blackout")
	(s["cin"] as ScriptedInput).press(2)
	_check(clouseau.get_abilities().get_cooldown_left(2) > 22.4, "the blackout has no 22.5 s cooldown")
	await _frames(2)
	_check(BlackoutAbility.is_dark(), "the lights did not go out")
	_check(is_equal_approx(panther.get_sight_radius(), 2.0 * TILE), "the Panther sees %.0f px in the dark (want 2 tiles)" % panther.get_sight_radius())
	_check(is_equal_approx(clouseau.get_sight_radius(), 12.0 * TILE), "Clouseau sees %.0f px in the dark (want 12 tiles)" % clouseau.get_sight_radius())
	_check(Vision.can_see(clouseau, panther), "Clouseau does not see the Panther 3 tiles away in the dark")
	_check(not Vision.can_see(panther, clouseau), "the Panther sees Clouseau 3 tiles away in the dark")
	_check(panther.is_sight_limited(), "the Panther's fog is not darker in the blackout")
	_check(not clouseau.is_sight_limited(), "Clouseau's sight is limited in the blackout (he should see more)")
	_check(is_equal_approx(panther.get_vision_radius(), 8.0 * TILE), "the blackout changed the base sight (ability ranges)")
	_check(spill._build_triangle(Vector2(8.5, 7.5) * TILE, Vector2.UP).size() == spill_before, "the blackout changed Paint Spill")
	_check(MatchState.can_move(Roles.PANTHER) and MatchState.can_act(Roles.PANTHER), "the blackout stops the Panther")
	var shade := clouseau.get_abilities().get_ability(2).get_node("BlackoutOverlay").get_child(0) as ColorRect
	await _frames(12)
	_check(shade.color.a > 0.3, "the lights do not flicker out (overlay alpha %.2f)" % shade.color.a)
	# 4 s.
	await _frames(int(3.6 * 60.0))
	_check(BlackoutAbility.is_dark(), "the blackout is shorter than 4 s")
	await _frames(30)
	_check(not BlackoutAbility.is_dark(), "the blackout is longer than 4 s")
	_check(is_equal_approx(panther.get_sight_radius(), 8.0 * TILE) and is_equal_approx(clouseau.get_sight_radius(), 8.0 * TILE), "sight did not come back to 8 tiles")
	_check(Vision.can_see(panther, clouseau), "the Panther does not see Clouseau after the blackout")
	await _end(match_node)


func _test_boost_key() -> void:
	var has_enter: bool = false
	for event: InputEvent in InputMap.action_get_events("p2_boost"):
		var key := event as InputEventKey
		if key != null and key.physical_keycode == KEY_ENTER:
			has_enter = true
	_check(has_enter, "the boost is not on Enter")
	_check(not InputMap.action_get_events("p2_roll").is_empty(), "p2_roll has no key (Clouseau rolls too)")
