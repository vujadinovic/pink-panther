extends Node
## Two-process network test (NET-1 + NET-2). Run: godot --headless res://tests/net1/net_test.tscn
## This process hosts and plays the Panther. It starts a second Godot process as the client
## (Clouseau). Both play a short match over 127.0.0.1, then round 2 of the series (roles swapped, a new
## map), then the client reports its own checks.
## Ends with "NET TEST: PASS" (exit 0) or "NET TEST: FAIL" (exit 1).

const TEST_PORT: int = 17777
const TIMEOUT: float = 90.0
const CLIENT_LOG: String = "user://net_test_client.log"
const TEST_EFFECT: StringName = &"net_test"
## How far a character must move to count as "moved" (px).
const MOVED_PX: float = 20.0

var _is_client: bool = false
var _failures: Array[String] = []
var _client_report: Dictionary = {}
var _client_pid: int = -1


func _ready() -> void:
	_is_client = "client" in OS.get_cmdline_user_args()
	_run.call_deferred()


func _run() -> void:
	# Net changes the scene (menu -> match). Detach this node from "current scene" so it survives.
	get_tree().current_scene = null
	_watchdog()
	if _is_client:
		await _run_client()
	else:
		await _run_host()


# --- Host (this process) -------------------------------------------------------

func _run_host() -> void:
	PlayerProfile.persist = false
	PlayerProfile.set_player_name("Host Hero")
	_check(Net.host(TEST_PORT, Roles.PANTHER) == OK, "host() failed")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CLIENT_LOG))
	var args := PackedStringArray([
		"--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", ProjectSettings.globalize_path(CLIENT_LOG),
		"res://tests/net1/net_test.tscn", "--", "client",
	])
	_client_pid = OS.create_process(OS.get_executable_path(), args)
	_check(_client_pid > 0, "could not start the client process")

	_check(await _wait_until(func() -> bool: return Net.get_other_peer_id() != 0, 20.0), "host: the client did not connect")
	_check(await _wait_until(func() -> bool: return MatchState.is_playing(), 20.0), "host: the match did not start")
	var match_scene := MatchState.get_match() as Match
	if match_scene == null:
		_finish()
		return
	var panther: Character = match_scene.get_character(Roles.PANTHER)
	var clouseau: Character = match_scene.get_character(Roles.CLOUSEAU)
	_check(panther != null and clouseau != null, "host: a character is missing")
	if panther == null or clouseau == null:
		_finish()
		return
	_check(Net.get_local_role() == Roles.PANTHER, "host: wrong local role")
	_check(panther.is_locally_controlled(), "host: the Panther is not controlled here")
	_check(not clouseau.is_locally_controlled(), "host: the client's Clouseau is controlled here")
	_check(MatchState.is_authority, "host: not the authority")
	_check(not LocalView.allow_switch and LocalView.view_role == Roles.PANTHER, "host: wrong view")

	# Move my Panther; the client checks that it sees him move.
	await _walk(panther, Vector2.RIGHT, 30)
	var clouseau_start: Vector2 = clouseau.position
	_check(await _wait_until(func() -> bool: return clouseau.position.distance_to(clouseau_start) > MOVED_PX, 10.0),
			"host: the client's Clouseau never moved here")
	_check(await _wait_until(func() -> bool: return MatchState.has_effect(Roles.PANTHER, TEST_EFFECT), 10.0),
			"host: the client's forwarded request did not arrive")
	# The client's Lasso (slot 1; slot 0 is Speed Up, which makes no world object) makes a world object that must appear here too (NET-2 replicates it).
	var objects: Node = match_scene.get_map().get_ability_objects_root()
	_check(await _wait_until(func() -> bool: return objects.get_child_count() > 0, 10.0),
			"host: the client's Lasso object did not appear")
	_check(Net.get_ping_ms() >= 0, "host: no ping")
	_check(await _wait_until(func() -> bool: return PlayerProfile.get_rival_name() == "CLIENT KID", 10.0),
			"host: the client's name did not arrive (got '%s')" % PlayerProfile.get_rival_name())

	# End the match, then rematch.
	await _frames(20)
	MatchState.request_end(Roles.PANTHER, MatchTypes.REASON_ESCAPED)
	await _frames(40)
	Net.request_rematch()
	var old_id: int = match_scene.get_instance_id()
	_check(await _wait_until(func() -> bool: return _match_id() != old_id and MatchState.is_playing(), 20.0),
			"host: the rematch did not start")
	var rematch := MatchState.get_match() as Match
	_check(rematch != null and rematch.characters.size() == 2, "host: the rematch has no characters")
	# One game = a series (MatchSeries): the rematch is round 2, roles swapped, on another map.
	_check(MatchSeries.active and MatchSeries.round_index == 2, "host: the rematch is not round 2 of the series")
	_check(Net.get_local_role() == Roles.CLOUSEAU, "host: round 2 did not swap the roles")
	_check(LocalView.view_role == Roles.CLOUSEAU, "host: round 2: wrong view")
	_check(MatchSeries.map_id != MapCatalog.DEFAULT_ID, "host: round 2 is on the same map")
	if rematch != null and rematch.get_character(Roles.CLOUSEAU) != null:
		_check(rematch.get_character(Roles.CLOUSEAU).is_locally_controlled(), "host: round 2's Clouseau is not mine")

	# The client reports, then leaves: the host must end the match as "disconnect".
	_check(await _wait_until(func() -> bool: return not _client_report.is_empty(), 20.0), "host: no report from the client")
	for failure: String in _client_report.get("failures", []):
		_failures.append("client: " + failure)
	_check(await _wait_until(func() -> bool: return MatchState.end_reason == MatchTypes.REASON_DISCONNECT, 15.0),
			"host: the client left but the match did not end as disconnect")
	_check(MatchState.winner == Roles.CLOUSEAU, "host: the remaining player (Clouseau in round 2) did not win")
	_check(MatchSeries.aborted, "host: the series did not end when the client left")
	MapCatalog.selected_id = MapCatalog.DEFAULT_ID
	_finish()


# --- Client (second process) ---------------------------------------------------

func _run_client() -> void:
	PlayerProfile.persist = false
	PlayerProfile.set_player_name("Client Kid")
	_check(Net.join("127.0.0.1", TEST_PORT) == OK, "join() failed")
	_check(await _wait_until(func() -> bool: return MatchState.get_match() != null and MatchState.is_playing(), 30.0),
			"the match did not start")
	var match_scene := MatchState.get_match() as Match
	if match_scene == null:
		await _send_report()
		return
	var panther: Character = match_scene.get_character(Roles.PANTHER)
	var clouseau: Character = match_scene.get_character(Roles.CLOUSEAU)
	if panther == null or clouseau == null:
		_check(false, "a character is missing")
		await _send_report()
		return
	_check(Net.get_local_role() == Roles.CLOUSEAU, "wrong local role")
	_check(clouseau.is_locally_controlled(), "my Clouseau is not controlled here")
	_check(not panther.is_locally_controlled(), "the host's Panther is controlled here")
	_check(not MatchState.is_authority, "the client must not be the authority")
	_check(LocalView.view_role == Roles.CLOUSEAU, "wrong view")

	var panther_start: Vector2 = panther.position
	await _walk(clouseau, Vector2.RIGHT, 30)
	_check(await _wait_until(func() -> bool: return panther.position.distance_to(panther_start) > MOVED_PX, 10.0),
			"the host's Panther never moved here")

	# A request only the host may decide: it must come back in a snapshot.
	MatchState.request_effect(Roles.PANTHER, TEST_EFFECT, 30.0, {})
	_check(not MatchState.has_effect(Roles.PANTHER, TEST_EFFECT), "the client stored an effect itself")
	_check(await _wait_until(func() -> bool: return MatchState.has_effect(Roles.PANTHER, TEST_EFFECT), 10.0),
			"the forwarded effect did not come back in a snapshot")
	_check(clouseau.request_ability(1), "the Lasso did not activate")
	_check(await _wait_until(func() -> bool: return PlayerProfile.get_rival_name() == "HOST HERO", 10.0),
			"the host's name did not arrive (got '%s')" % PlayerProfile.get_rival_name())
	_check(MatchSeries.player_name(0) == "HOST HERO", "the series does not show the host's name")
	_check(Net.get_ping_ms() >= 0, "no ping")

	_check(await _wait_until(func() -> bool: return MatchState.phase == MatchTypes.Phase.ENDED, 20.0),
			"the host's match end did not arrive")
	_check(MatchState.end_reason == MatchTypes.REASON_ESCAPED, "wrong end reason: %s" % MatchState.end_reason)
	var old_id: int = match_scene.get_instance_id()
	_check(await _wait_until(func() -> bool: return _match_id() != old_id and MatchState.is_playing(), 20.0),
			"the rematch did not start")
	var rematch := MatchState.get_match() as Match
	_check(rematch != null and rematch.characters.size() == 2, "the rematch has no characters")
	_check(MatchSeries.active and MatchSeries.round_index == 2 and MatchSeries.wins == [1, 0],
			"the client did not get round 2 of the series")
	_check(Net.get_local_role() == Roles.PANTHER, "round 2 did not swap the roles")
	_check(LocalView.view_role == Roles.PANTHER, "round 2: wrong view")
	_check(MapCatalog.selected_id == MatchSeries.map_id and MatchSeries.map_id != MapCatalog.DEFAULT_ID,
			"round 2 is not on the host's new map")
	if rematch != null and rematch.get_character(Roles.PANTHER) != null:
		_check(rematch.get_character(Roles.PANTHER).is_locally_controlled(), "round 2's Panther is not mine")
	await _send_report()


func _send_report() -> void:
	_rpc_report.rpc_id(1, {"failures": _failures})
	await _frames(30)
	Net.leave()
	get_tree().quit(0 if _failures.is_empty() else 1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_report(report: Dictionary) -> void:
	_client_report = report


# --- Helpers -------------------------------------------------------------------

## Instance id of the current match (0 = none). Comparing ids avoids touching a freed match.
func _match_id() -> int:
	var current: Node = MatchState.get_match()
	return current.get_instance_id() if current != null else 0


func _walk(character: Character, direction: Vector2, frames: int) -> void:
	var scripted := ScriptedInput.new()
	character.set_input(scripted)
	scripted.move = direction
	await _frames(frames)
	scripted.move = Vector2.ZERO


func _finish() -> void:
	if _client_pid > 0 and OS.is_process_running(_client_pid):
		await _frames(60)
		if OS.is_process_running(_client_pid):
			OS.kill(_client_pid)
	var log_text: String = FileAccess.get_file_as_string(CLIENT_LOG)
	for line: String in log_text.split("\n"):
		if line.contains("ERROR"):
			_failures.append("client log: " + line.strip_edges())
	Net.leave(false)
	if _failures.is_empty():
		print("NET TEST: PASS")
		get_tree().quit(0)
	else:
		for failure: String in _failures:
			print("  FAIL: ", failure)
		print("NET TEST: FAIL (%d)" % _failures.size())
		get_tree().quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition and message != "":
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
		left -= 1.0 / float(Engine.physics_ticks_per_second)
	return bool(condition.call())


func _watchdog() -> void:
	await get_tree().create_timer(TIMEOUT).timeout
	print("NET TEST: TIMEOUT (%s)" % ("client" if _is_client else "host"))
	for failure: String in _failures:
		print("  FAIL: ", failure)
	if _client_pid > 0 and OS.is_process_running(_client_pid):
		OS.kill(_client_pid)
	get_tree().quit(2)
