extends Node
## The end-of-round animations (the catch, the escape through the floor hatch), the delayed end banner, the roll
## cooldown view in the HUD and the ability icons. Run: godot --headless res://tests/end_anim_test.tscn

var _failures: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_icons()
	await _test_roll_view()
	await _test_boost_and_top_bar()
	await _test_paint_throw()
	await _test_catch()
	await _test_escape()
	await _test_no_animation()
	if _failures.is_empty():
		print("END ANIM TEST: PASS")
		get_tree().quit(0)
	else:
		for f in _failures:
			print("  FAIL: ", f)
		print("END ANIM TEST: FAIL (%d)" % _failures.size())
		get_tree().quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


## Wait (real time: EndCutscene counts real seconds) until the end screens may show; false after `limit` seconds.
func _wait_banner(limit: float) -> bool:
	var start: int = Time.get_ticks_msec()
	while float(Time.get_ticks_msec() - start) / 1000.0 < limit:
		if EndCutscene.banner_ready():
			return true
		await get_tree().process_frame
	return EndCutscene.banner_ready()


func _start_match() -> Match:
	var match_node := (load("res://scenes/match/match.tscn") as PackedScene).instantiate() as Match
	match_node.countdown_time = 0.0
	add_child(match_node)
	await _frames(5)
	return match_node


func _end_match(match_node: Match) -> void:
	match_node.queue_free()
	await _frames(2)
	MatchState.reset()
	LocalView.set_view_role(Roles.PANTHER)


func _test_icons() -> void:
	for role: String in ["panther", "clouseau"]:
		var loadout_path: String = "res://scenes/abilities/%s/%s_loadout.tres" % [role, role]
		var loadout := load(loadout_path) as AbilityLoadout
		_check(loadout != null, "no loadout " + loadout_path)
		if loadout == null:
			continue
		for scene: PackedScene in loadout.slots:
			if scene == null:
				continue
			var ability := scene.instantiate() as Ability
			_check(ability.icon != null, "%s has no icon" % ability.ability_id)
			if ability.icon != null:
				_check(ability.icon.get_size() == Vector2(32.0, 32.0), "%s: the icon is not 32x32" % ability.ability_id)
			ability.free()
	_check(load("res://assets/ui/roll_icon.png") is Texture2D, "no roll icon")


func _test_roll_view() -> void:
	var match_node: Match = await _start_match()
	var panther: Character = match_node.get_character(Roles.PANTHER)
	var view: RollCooldownView = _find_node_of(match_node, "RollView") as RollCooldownView
	_check(view != null, "the HUD has no roll cooldown view")
	_check(RollCooldownView.get_key_label(panther) == "SPACE", "the Panther's roll key is not SPACE")
	var clouseau: Character = match_node.get_character(Roles.CLOUSEAU)
	_check(RollCooldownView.get_key_label(clouseau) == "R-SHIFT", "Clouseau's local roll key is not R-SHIFT")
	if view != null:
		_check(view.get_cooldown_ratio() == 0.0, "the roll shows a cooldown before any roll")
		panther.request_roll()
		await _frames(3)
		_check(view.get_cooldown_ratio() > 0.0, "the roll cooldown is not shown after a roll")
	await _end_match(match_node)


func _test_boost_and_top_bar() -> void:
	var match_node: Match = await _start_match()
	var clouseau: Character = match_node.get_character(Roles.CLOUSEAU)
	var boost: BoostCooldownView = _find_node_of(match_node, "BoostView") as BoostCooldownView
	_check(boost != null, "the HUD has no boost view")
	_check(_find_node_of(match_node, "TopBar") is TopBarView, "the HUD has no small top bar")
	var hud: Node = match_node.get_node("Hud")
	_check(not (hud.get_node("Root/TimerLabel") as Control).visible, "the big timer label is still shown")
	if boost != null:
		_check(not boost.visible, "the Panther's HUD shows a boost icon")
		LocalView.set_view_role(Roles.CLOUSEAU)
		await _frames(3)
		_check(boost.visible, "Clouseau's HUD has no boost icon")
		_check(RollCooldownView.get_key_label(clouseau, "boost") == "ENTER", "wrong boost key label: %s" % RollCooldownView.get_key_label(clouseau, "boost"))
		_check(boost.get_cooldown_ratio() == 0.0, "the boost shows a cooldown before use")
		_check(clouseau.request_boost(), "the boost did not start")
		await _frames(3)
		_check(boost.get_cooldown_ratio() > 0.5, "the boost cooldown is not shown")
		_check(boost._is_active(), "the boost view does not show it is running")
	await _end_match(match_node)


## The Panther's paint throw plays an animation without stopping him.
func _test_paint_throw() -> void:
	var match_node: Match = await _start_match()
	var panther: Character = match_node.get_character(Roles.PANTHER)
	var input := ScriptedInput.new()
	panther.set_input(input)
	input.move = Vector2.RIGHT
	await _frames(20)
	var before: Vector2 = panther.global_position
	_check(panther.request_ability(1), "the paint spill did not activate")
	await _frames(8)
	var fx := panther.get_node_or_null(PaintThrowFx.NODE_NAME) as PaintThrowFx
	_check(fx != null, "no paint throw animation")
	_check(panther.global_position.distance_to(before) > 20.0, "the paint throw stopped the Panther")
	_check(MatchState.can_move(Roles.PANTHER), "the paint throw rooted the Panther")
	await _frames(40)
	_check(panther.get_visual().scale.is_equal_approx(Vector2.ONE), "the Panther's sprite scale was left squashed")
	await _end_match(match_node)


func _find_node_of(node: Node, node_name: String) -> Node:
	var found: Node = node.find_child(node_name, true, false)
	return found


func _test_catch() -> void:
	var match_node: Match = await _start_match()
	var panther: Character = match_node.get_character(Roles.PANTHER)
	var clouseau: Character = match_node.get_character(Roles.CLOUSEAU)
	panther.global_position = match_node.get_map().get_spawn_position(Roles.PANTHER)
	clouseau.global_position = panther.global_position + Vector2(40.0, 0.0)
	await _frames(2)
	MatchState.report_catch()
	await _frames(3)
	_check(MatchState.phase == MatchTypes.Phase.ENDED, "the catch did not end the match")
	var world: Node = match_node.get_map().get_node("World")
	_check(world.get_node_or_null("CatchAnimation") != null, "no catch animation")
	_check(not EndCutscene.banner_ready(), "the end banner must wait for the catch animation")
	_check(not panther.get_visual().visible and not clouseau.get_visual().visible, "the real characters are not hidden")
	_check(await _wait_banner(EndCutscene.CATCH_TIME + 1.0), "the end banner never became ready after the catch")
	await _end_match(match_node)


func _test_escape() -> void:
	var match_node: Match = await _start_match()
	var panther: Character = match_node.get_character(Roles.PANTHER)
	MatchState.report_diamond_touched(Roles.PANTHER)
	var exit_id: int = MatchState.active_exit_id
	var exit: ExitZone = match_node.get_map().get_exit(exit_id)
	panther.global_position = exit.to_global(exit.get_rect().get_center()) + Vector2(20.0, 30.0)
	await _frames(3)
	MatchState.report_exit_touched(Roles.PANTHER, exit_id)
	await _frames(3)
	_check(MatchState.phase == MatchTypes.Phase.ENDED and MatchState.end_reason == MatchTypes.REASON_ESCAPED, "the escape did not end the match")
	var world: Node = match_node.get_map().get_node("World")
	var animation := world.get_node_or_null("ExitAnimation") as ExitAnimation
	_check(animation != null, "no exit animation")
	_check(not EndCutscene.banner_ready(), "the end banner must wait for the exit animation")
	var hatch: Node = match_node.get_map().find_child("ExitHatch", true, false)
	_check(hatch != null, "no hatch under the exit")
	# The hatch is open in the middle of the animation and shut again at the end.
	if animation != null:
		animation.time = 1.0
		_check(animation.get_open() > 0.99, "the hatch is not open")
		animation.time = 2.4
		_check(animation.get_open() < 0.01, "the hatch did not close")
	_check(await _wait_banner(EndCutscene.ESCAPE_TIME + 1.0), "the end banner never became ready after the escape")
	await _end_match(match_node)
	_check(get_tree().get_nodes_in_group("characters").is_empty(), "characters left behind")


## Time up has no animation: the end screens show at once.
func _test_no_animation() -> void:
	var match_node: Match = await _start_match()
	MatchState.request_end(Roles.CLOUSEAU, MatchTypes.REASON_TIME_UP)
	await _frames(3)
	_check(EndCutscene.banner_ready(), "time up must not wait for an animation")
	var world: Node = match_node.get_map().get_node("World")
	_check(world.get_node_or_null("CatchAnimation") == null and world.get_node_or_null("ExitAnimation") == null, "an animation played on time up")
	await _end_match(match_node)
