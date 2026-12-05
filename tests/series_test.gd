extends Node
## Test of the series (MatchSeries, SeriesDirector): roles swap every round, every round is on a new map,
## and a player wins the game only with two round wins in a row (once as each character).
## Run: godot --headless res://tests/series_test.tscn   (must print "SERIES TEST: PASS")

const TIMEOUT: float = 60.0

var _failures: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	# The match scenes replace the current scene: detach this node so it survives.
	get_tree().current_scene = null
	_watchdog()
	# Do not depend on this computer's payments.cfg: the paid map is locked here.
	PaymentStore.persist = false
	PaymentStore.reset_memory()
	PaymentStore.set_unlocked_maps(PackedStringArray())
	_test_rules()
	await _test_local_rounds()
	MatchSeries.stop()
	MapCatalog.selected_id = MapCatalog.DEFAULT_ID
	if _failures.is_empty():
		print("SERIES TEST: PASS")
		get_tree().quit(0)
	else:
		for failure: String in _failures:
			print("  FAIL: ", failure)
		print("SERIES TEST: FAIL (%d)" % _failures.size())
		get_tree().quit(1)


## The rules without a match scene.
func _test_rules() -> void:
	MatchSeries.start(Roles.PANTHER, MapCatalog.DEFAULT_ID)
	_check(MatchSeries.round_index == 1 and MatchSeries.role_of_player(0) == Roles.PANTHER
			and MatchSeries.role_of_player(1) == Roles.CLOUSEAU, "round 1: wrong roles")
	# Round 1: player 0 (Panther) wins. Not decided yet.
	MatchSeries.record_round(Roles.PANTHER, MatchTypes.REASON_ESCAPED)
	MatchSeries.record_round(Roles.CLOUSEAU, MatchTypes.REASON_CAUGHT)  # a second report is ignored
	_check(MatchSeries.wins == [1, 0], "round 1: wrong score %s" % [MatchSeries.wins])
	_check(not MatchSeries.is_finished(), "one round win must not decide the game")
	MatchSeries.prepare_next_round()
	_check(MatchSeries.round_index == 2, "round 2 did not start")
	_check(MatchSeries.role_of_player(0) == Roles.CLOUSEAU and MatchSeries.role_of_player(1) == Roles.PANTHER,
			"round 2: the roles did not swap")
	_check(MatchSeries.map_id != MapCatalog.DEFAULT_ID, "round 2 is on the same map")
	_check(MapCatalog.selected_id == MatchSeries.map_id, "round 2's map is not the selected map")
	# Round 2: player 1 (now the Panther) wins: 1 - 1, the game goes on.
	MatchSeries.record_round(Roles.PANTHER, MatchTypes.REASON_ESCAPED)
	_check(MatchSeries.wins == [1, 1] and not MatchSeries.is_finished(), "1 - 1 must not decide the game")
	MatchSeries.prepare_next_round()
	# Round 3: player 1 is Clouseau and wins again: two in a row, once as each character.
	_check(MatchSeries.role_of_player(1) == Roles.CLOUSEAU, "round 3: wrong roles")
	MatchSeries.record_round(Roles.CLOUSEAU, MatchTypes.REASON_TIME_UP)
	_check(MatchSeries.series_winner == 1 and MatchSeries.is_finished(), "two wins in a row did not win the game")
	_check(MatchSeries.wins == [1, 2], "round 3: wrong score")
	# A decided game goes on as a new game: round 1, the first role and map again.
	MatchSeries.prepare_next_round()
	_check(MatchSeries.round_index == 1 and MatchSeries.wins == [0, 0] and not MatchSeries.is_finished()
			and MatchSeries.map_id == MapCatalog.DEFAULT_ID and MatchSeries.role_of_player(0) == Roles.PANTHER,
			"NEW GAME did not reset the series")
	# Maps: no map twice until every map was played, never the same map twice in a row.
	var map_count: int = MapCatalog.list_playable_maps().size()
	var seen: Array[String] = [MatchSeries.map_id]
	for i in map_count * 3:
		var previous: String = MatchSeries.map_id
		# The Panther wins every round: the players alternate, so nobody wins twice in a row.
		MatchSeries.record_round(Roles.PANTHER, MatchTypes.REASON_ESCAPED)
		_check(not MatchSeries.is_finished(), "alternating winners must never finish the game")
		MatchSeries.prepare_next_round()
		_check(MatchSeries.map_id != previous, "the same map twice in a row")
		if seen.size() < map_count:
			_check(MatchSeries.map_id not in seen, "a map came back before every map was played")
		seen.append(MatchSeries.map_id)
	# A player who leaves ends the game.
	MatchSeries.record_round(Roles.PANTHER, MatchTypes.REASON_DISCONNECT)
	_check(MatchSeries.aborted and MatchSeries.is_finished(), "a disconnect did not end the game")
	# The client gets the series from the host as a dictionary.
	var copy: Dictionary = MatchSeries.to_dict()
	MatchSeries.start(Roles.CLOUSEAU, MapCatalog.DEFAULT_ID)
	MatchSeries.from_dict(copy)
	_check(MatchSeries.to_dict() == copy, "to_dict / from_dict lost data")
	MatchSeries.stop()


## Two local rounds through the real match scene and the SeriesDirector.
func _test_local_rounds() -> void:
	MapCatalog.selected_id = MapCatalog.DEFAULT_ID
	MatchSeries.start_local(Roles.PANTHER)
	MatchState.reset()
	var first := (load(Net.MATCH_SCENE) as PackedScene).instantiate() as Match
	get_tree().change_scene_to_node(first)
	_check(await _wait_until(func() -> bool: return MatchState.is_playing() and MatchState.get_match() == first, 10.0),
			"round 1 did not start")
	var director := first.get_node_or_null("SeriesDirector") as SeriesDirector
	_check(director != null, "the match has no SeriesDirector")
	_check(first.get_node_or_null("SeriesDirector/SeriesHud") != null, "the match has no SeriesHud")
	_check(_action_set(first, Roles.PANTHER) == "p1" and _action_set(first, Roles.CLOUSEAU) == "p2",
			"round 1: player 1 (WASD) must play the Panther")
	MatchState.request_end(Roles.PANTHER, MatchTypes.REASON_ESCAPED)  # player 1 wins round 1
	await _frames(5)
	_check(MatchSeries.round_done and MatchSeries.wins == [1, 0], "round 1's result was not recorded")
	_check(director != null and director.next_round_left > 0.0, "the next round timer did not start")
	if director == null:
		return
	var first_id: int = first.get_instance_id()
	var first_map_path: String = first.get_map().scene_file_path
	director.go_next()
	director.go_next()  # a second press must not skip a round
	_check(await _wait_until(func() -> bool: return _match_id() not in [0, first_id] and MatchState.is_playing(), 10.0),
			"round 2 did not start")
	var second := MatchState.get_match() as Match
	if second == null:
		return
	_check(MatchSeries.round_index == 2, "round 2: round_index is %d" % MatchSeries.round_index)
	_check(second.get_map().scene_file_path != first_map_path and MatchSeries.map_id != MapCatalog.DEFAULT_ID
			and second.get_map().scene_file_path == MapCatalog.get_map_path(MatchSeries.map_id),
			"round 2 is not on a new map")
	await _frames(3)  # the director swaps the key sets one frame after the spawn
	_check(_action_set(second, Roles.CLOUSEAU) == "p1" and _action_set(second, Roles.PANTHER) == "p2",
			"round 2: the players did not keep their keys (player 1 = WASD now plays Clouseau)")
	_check(LocalView.view_role == Roles.CLOUSEAU, "round 2: the view did not follow player 1")
	# Player 1 wins again, now as Clouseau: two in a row = the game.
	MatchState.request_end(Roles.CLOUSEAU, MatchTypes.REASON_CAUGHT)
	await _frames(5)
	_check(MatchSeries.series_winner == 0, "player 1 won twice in a row but did not win the game")
	var director2 := second.get_node_or_null("SeriesDirector") as SeriesDirector
	_check(director2 != null and director2.next_round_left < 0.0, "a decided game must not start a round by itself")


## Instance id of the current match (0 = none): comparing ids never touches a freed match.
func _match_id() -> int:
	var current: Node = MatchState.get_match()
	return current.get_instance_id() if current != null else 0


func _action_set(match_node: Match, role: StringName) -> String:
	var character: Character = match_node.get_character(role)
	var keyboard := character.input as LocalKeyboardInput if character != null else null
	return keyboard.action_set if keyboard != null else ""


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _wait_until(condition: Callable, seconds: float) -> bool:
	var left: float = seconds
	while left > 0.0:
		if condition.call():
			return true
		await get_tree().physics_frame
		left -= 1.0 / Engine.physics_ticks_per_second
	return bool(condition.call())


func _watchdog() -> void:
	await get_tree().create_timer(TIMEOUT).timeout
	print("SERIES TEST: FAIL (timeout)")
	get_tree().quit(1)
