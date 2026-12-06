extends Node
## Ability and action sounds (scripts/audio/sfx_player.gd): every file loads, and every event makes its sound once.
## Run: godot --headless --fixed-fps 60 res://tests/sfx_test.tscn   (must print "SFX TEST: PASS")

var _failures: Array[String] = []
var _match: Match = null
var _sfx: SfxPlayer = null


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_match = (load("res://scenes/match/match.tscn") as PackedScene).instantiate() as Match
	_match.countdown_time = 0.0
	add_child(_match)
	await _frames(40)
	_sfx = get_tree().root.get_node_or_null(SfxPlayer.NODE_NAME) as SfxPlayer
	_check(_sfx != null, "no sound player after the match started")
	if _sfx == null:
		_finish()
		return
	for sound_id: StringName in SfxPlayer.SOUNDS:
		_check(_sfx.get_stream(sound_id) != null, "the file of '%s' does not load" % sound_id)
	await _frames(10)

	var panther: Character = _match.get_character(Roles.PANTHER)
	var clouseau: Character = _match.get_character(Roles.CLOUSEAU)
	_check(MatchState.is_playing() and panther != null and clouseau != null, "the match did not start")

	# Effects on a player.
	await _expect(&"scissors", func() -> void: MatchState.request_effect(Roles.PANTHER, ScissorsAbility.CUT_EFFECT, 0.5))
	await _expect(&"lasso_hit", func() -> void: MatchState.request_effect(Roles.PANTHER, LassoProjectile.EFFECT_ID, 0.3))
	await _expect(&"slip", func() -> void: MatchState.request_effect(Roles.CLOUSEAU, PaintSpillAbility.SLIP_EFFECT, 0.3))
	# The blackout is put on both players but must sound once; its end sounds once too.
	_sfx.play_log.clear()
	MatchState.request_effect(Roles.PANTHER, BlackoutAbility.EFFECT_ID, 0.3)
	MatchState.request_effect(Roles.CLOUSEAU, BlackoutAbility.EFFECT_ID, 0.3)
	await _frames(5)
	_check(_count(&"lights_off") == 1, "the blackout start sounded %d times" % _count(&"lights_off"))
	await _frames(40)
	_check(_count(&"lights_on") == 1, "the blackout end sounded %d times" % _count(&"lights_on"))

	# Roll (before the diamond: taking it roots the Panther for a moment).
	var scripted := ScriptedInput.new()
	panther.set_input(scripted)
	scripted.move = Vector2.RIGHT
	await _frames(3)
	await _expect(&"roll", func() -> void: panther.request_roll())

	# The diamond.
	await _expect(&"diamond", func() -> void: MatchState.report_diamond_touched(Roles.PANTHER))

	# Objects of abilities: the puddle, the lasso, the painted door (painting and stepping through).
	var slots: AbilitySlots = panther.get_abilities()
	await _expect(&"paint_splat", func() -> void:
		slots.spawn_world_object_remote("res://scenes/abilities/panther/paint_puddle.tscn", panther.global_position, {}))
	await _expect(&"door_paint", func() -> void:
		slots.spawn_world_object_remote("res://scenes/abilities/panther/painted_door.tscn", panther.global_position,
				{"kind": &"entrance", "style": 0, "draw_time": 1.0, "lifetime": 2.0}))
	await _expect(&"door_step_through", func() -> void:
		slots.spawn_world_object_remote("res://scenes/abilities/panther/painted_door.tscn", panther.global_position,
				{"kind": &"exit", "style": 0, "draw_time": 0.0, "lifetime": 2.0}))

	# Clouseau's abilities by the real slots: Speed Up (the owner hears it) and the Lasso throw, then the cut.
	var speed_slot: int = _slot_of(clouseau, &"speed_up")
	var lasso_slot: int = _slot_of(clouseau, &"lasso")
	_check(speed_slot >= 0 and lasso_slot >= 0, "Clouseau has no Speed Up / Lasso in his slots")
	await _expect(&"speed_up", func() -> void: clouseau.execute_ability(speed_slot))
	await _expect(&"lasso_throw", func() -> void: clouseau.execute_ability(lasso_slot))
	var lasso: LassoProjectile = null
	for child: Node in _match.get_map().get_ability_objects_root().get_children():
		if child is LassoProjectile:
			lasso = child
	_check(lasso != null, "the Lasso object did not appear")
	if lasso != null:
		_sfx.play_log.clear()
		lasso.stage = LassoProjectile.Stage.CUT
		await _frames(3)
		_check(_count(&"scissors_cut_rope") == 1, "a cut Lasso sounded %d times" % _count(&"scissors_cut_rope"))
	# The "caught" sound is one of the variants and never the same twice in a row.
	_sfx.play_log.clear()
	for i in 30:
		_sfx.play_caught()
	var seen: Dictionary = {}
	for i in _sfx.play_log.size():
		_check(SfxPlayer.CAUGHT_VARIANTS.has(_sfx.play_log[i]), "unknown caught sound %s" % _sfx.play_log[i])
		seen[_sfx.play_log[i]] = true
		_check(i == 0 or _sfx.play_log[i] != _sfx.play_log[i - 1], "the caught sound repeated")
	_check(seen.size() == SfxPlayer.CAUGHT_VARIANTS.size(), "not every caught sound was played: %s" % [seen.keys()])

	# The end of the round (a single match, no series): the winner's round jingle, once, and the music ducks.
	_sfx.play_log.clear()
	MatchState.request_end(Roles.CLOUSEAU, MatchTypes.REASON_TIME_UP)
	await _frames(5)
	_check(_count(&"clouseau_round_win") == 1, "time up: %s (expected clouseau_round_win once)" % [_sfx.play_log])
	var music: MusicPlayer = get_tree().root.get_node_or_null(MusicPlayer.NODE_NAME) as MusicPlayer
	if music != null:
		await _frames(30)
		_check(music.volume_db < MusicPlayer.VOLUME_DB - 6.0, "the music was not ducked (%.1f dB)" % music.volume_db)
	_check_series_jingles()
	_finish()


## Which jingle a round's end plays in a series (MatchSeries driven by hand, as SeriesDirector does).
func _check_series_jingles() -> void:
	MatchSeries.start(Roles.PANTHER, MapCatalog.DEFAULT_ID)
	# Round 1: player 0 (Panther) wins. Round 2: player 1 (now Panther) wins: one in a row each, no series win.
	_round(1, Roles.PANTHER, MatchTypes.REASON_ESCAPED, &"panther_round_win")
	_round(2, Roles.PANTHER, MatchTypes.REASON_ESCAPED, &"panther_round_win")
	# Round 3: player 1 is Clouseau and wins on time: two in a row, he wins the series.
	_round(3, Roles.CLOUSEAU, MatchTypes.REASON_TIME_UP, &"clouseau_series_win")
	MatchSeries.restart()
	_round(1, Roles.CLOUSEAU, MatchTypes.REASON_CAUGHT, &"clouseau_round_win")
	_round(2, Roles.PANTHER, MatchTypes.REASON_ESCAPED, &"panther_series_win")
	MatchSeries.restart()
	_round(1, Roles.PANTHER, MatchTypes.REASON_DISCONNECT, &"")
	MatchSeries.stop()
	MapCatalog.selected_id = MapCatalog.DEFAULT_ID


func _round(round_index: int, winner_role: StringName, reason: StringName, expected: StringName) -> void:
	MatchSeries.round_index = round_index
	MatchSeries.round_done = false
	MatchSeries.record_round(winner_role, reason)
	var got: StringName = SfxPlayer.win_jingle_for(winner_role, reason)
	_check(got == expected, "round %d won by %s (%s): jingle '%s', expected '%s'" % [round_index, winner_role, reason, got, expected])


## Run `action`, then the sound `sound_id` must have been asked for exactly once.
func _expect(sound_id: StringName, action: Callable) -> void:
	_sfx.play_log.clear()
	action.call()
	await _frames(5)
	_check(_count(sound_id) == 1, "'%s' sounded %d times (expected 1): %s" % [sound_id, _count(sound_id), _sfx.play_log])


func _count(sound_id: StringName) -> int:
	return _sfx.play_log.count(sound_id)


func _slot_of(character: Character, ability_id: StringName) -> int:
	var slots: AbilitySlots = character.get_abilities()
	for slot in AbilitySlots.SLOT_COUNT:
		var ability: Ability = slots.get_ability(slot)
		if ability != null and ability.ability_id == ability_id:
			return slot
	return -1


func _finish() -> void:
	# Clean up (no leaked objects at exit): the match, the sound player and the music.
	if _match != null and is_instance_valid(_match):
		_match.queue_free()
	await _frames(2)
	MatchState.reset()
	# Stop everything that plays and give the audio server a moment to let go of the streams (else the exit prints
	# "resources still in use").
	for node_name: String in [SfxPlayer.NODE_NAME, MusicPlayer.NODE_NAME]:
		var node: Node = get_tree().root.get_node_or_null(node_name)
		if node == null:
			continue
		for child: Node in node.get_children():
			if child is AudioStreamPlayer:
				(child as AudioStreamPlayer).stop()
		if node is AudioStreamPlayer:
			(node as AudioStreamPlayer).stop()
	# The headless audio thread runs in real time while the frames here run faster: really wait a moment.
	for i in 5:
		OS.delay_msec(100)
		await _frames(2)
	if _failures.is_empty():
		print("SFX TEST: PASS")
		get_tree().quit(0)
	else:
		for failure: String in _failures:
			print("  FAIL: ", failure)
		print("SFX TEST: FAIL (%d)" % _failures.size())
		get_tree().quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
