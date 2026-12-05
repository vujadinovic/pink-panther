extends Node
## Network edge cases (NET-1 + NET-2): what happens when a player leaves at an awkward moment, NEXT ROUND
## pressed early or twice, many rounds in a row, the secret exit, and a laggy computer.
##
## Run all:  godot --headless res://tests/net1/net_edge_test.tscn
## Run one:  godot --headless res://tests/net1/net_edge_test.tscn -- only=host_leaves_playing
## List:     godot --headless res://tests/net1/net_edge_test.tscn -- list
##
## This process is only the ORCHESTRATOR: for every scenario it starts two more Godot processes, a host
## and a client (this same scene with `-- edge_role=host|client scenario=<name> port=<port>`), each with
## its own log file (user://net_edge_<scenario>_<side>.log). They play over 127.0.0.1 on their own UDP
## port (BASE_PORT + scenario index; never 7777 or the net test's 17777). Afterwards the orchestrator reads
## both logs:
## - "EDGE FAIL: ..." lines (a side's own checks) fail the scenario,
## - any "ERROR" line (SCRIPT ERROR, USER ERROR, engine errors) fails it, except the engine's
##   "N resources still in use at exit" line, which every Godot test in this repo prints on quit (see
##   KNOWN_EXIT_NOISE; it is reported, not failed),
## - "EDGE STATE <tag> {json}" lines written by both sides with the same tag must agree (round, map,
##   score, series result) and show opposite roles,
## - each side must print "EDGE DONE" (a side that crashed or hit its watchdog never does), except a host
##   the scenario kills on purpose.
## Ends with "NET EDGE TEST: PASS" (exit 0) or "NET EDGE TEST: FAIL" (exit 1).

const SCENE_PATH: String = "res://tests/net1/net_edge_test.tscn"
## Ports BASE_PORT .. BASE_PORT + SCENARIOS.size() - 1 (one per scenario, so a slow exit never blocks the next).
const BASE_PORT: int = 7790
## Seconds one scenario may take before the orchestrator kills both processes.
const SCENARIO_TIMEOUT: float = 150.0
## Seconds a host / client process may run before its own watchdog gives up.
const SIDE_TIMEOUT: float = 140.0
const KNOWN_EXIT_NOISE: String = "resources still in use at exit"
const MOVED_PX: float = 20.0

## Every scenario, in run order. Each has a _host_<name> and a _client_<name> part below.
const SCENARIOS: Array[String] = [
	"host_leaves_playing",       # the host closes the session mid-match (Net.leave)
	"host_quits_playing",        # the host's game quits mid-match (window closed)
	"host_leaves_cutscene",      # the host quits during the escape animation
	"host_leaves_catch_cutscene",  # the host quits during the catch animation
	"host_leaves_endscreen",     # the host presses MAIN MENU on the end screen between rounds
	"client_leaves_playing",     # the client's game quits mid-match
	"client_leaves_endscreen",   # the client presses MAIN MENU on the end screen, then joins again
	"client_leaves_during_load",  # the client quits while the host is loading the next round
	"rematch_during_cutscene",   # NEXT ROUND during the end animation, then pressed twice quickly
	"multi_round",               # 5 rounds, every way to go on, the series decided, then a new series
	"secret_exit",               # Clouseau's computer never gets the active exit before the end
	"lag_spikes",                # both computers freeze for short moments; one long freeze at a round end
	"host_killed_playing",       # the host's process dies (no goodbye packet): ENet timeout on the client
	"host_leaves_countdown",     # the host quits during "3, 2, 1"
	"client_leaves_countdown",   # the client quits during "3, 2, 1"
	"lossy_link",                # every packet through a relay that drops 8 % and delays 20-80 ms (jitter, reordering)
	"host_menu_during_load",     # the host presses NEXT ROUND, then MAIN MENU before the next round loaded
	"third_player_joins",        # a third computer tries to join a running match (a third process)
]
## lossy_link: the orchestrator relays the client's UDP packets on this port + the scenario's port offset.
const RELAY_PORT_OFFSET: int = 100
const RELAY_DROP: float = 0.08
const RELAY_DELAY_MS_MIN: int = 20
const RELAY_DELAY_MS_MAX: int = 80

var _role_arg: String = ""
var _scenario: String = ""
var _port: int = 0
var _failures: Array[String] = []
## Barrier flags sent by the other process (_rpc_flag).
var _flags: Dictionary = {}
var _flag_values: Dictionary = {}
var _session_end_reasons: Array[StringName] = []
var _match_registrations: int = 0
var _match_ends: int = 0
## Lag simulation (lag_spikes): freeze this process for a moment every few physics frames.
var _lag_every: int = 0
var _lag_ms_min: int = 0
var _lag_ms_max: int = 0
var _frame_counter: int = 0
## lossy_link relay (orchestrator only): the socket the client talks to, the socket that talks to the host,
## the client's address, and the packets on their way: [deliver_at_msec, to_host, PackedByteArray].
var _relay_client_side: PacketPeerUDP = null
var _relay_host_side: PacketPeerUDP = null
var _relay_client_ip: String = ""
var _relay_client_port: int = 0
var _relay_queue: Array[Array] = []
var _relay_stats: Dictionary = {"relayed": 0, "dropped": 0}


func _ready() -> void:
	_role_arg = _arg("edge_role")
	_scenario = _arg("scenario")
	_port = int(_arg("port", "0"))
	_run.call_deferred()


func _process(_delta: float) -> void:
	if _relay_client_side != null:
		_relay_poll()


func _physics_process(_delta: float) -> void:
	_frame_counter += 1
	if _lag_every > 0 and _frame_counter % _lag_every == 0:
		OS.delay_msec(randi_range(_lag_ms_min, _lag_ms_max))


func _run() -> void:
	# Net changes the scene (menu <-> match). Detach this node from "current scene" so it survives.
	get_tree().current_scene = null
	if _role_arg == "":
		await _run_orchestrator()
		return
	PlayerProfile.persist = false
	PaymentStore.persist = false
	PaymentStore.reset_memory()
	MapCatalog.selected_id = MapCatalog.DEFAULT_ID
	Net.session_ended.connect(func(reason: StringName) -> void: _session_end_reasons.append(reason))
	MatchState.match_registered.connect(func(_node: Node) -> void: _match_registrations += 1)
	MatchState.match_ended.connect(func(_w: StringName, _r: StringName) -> void: _match_ends += 1)
	_side_watchdog()
	print("EDGE START %s %s port %d" % [_role_arg, _scenario, _port])
	if _role_arg == "host":
		PlayerProfile.set_player_name("Edge Host")
		await _run_host_part()
	elif _role_arg == "intruder":
		PlayerProfile.set_player_name("Edge Third")
		await _run_intruder_part()
	else:
		PlayerProfile.set_player_name("Edge Client")
		await _run_client_part()
	_side_done()


# =====================================================================================================
# Orchestrator
# =====================================================================================================

func _run_orchestrator() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if "list" in args:
		for scenario: String in SCENARIOS:
			print(scenario)
		get_tree().quit(0)
		return
	var only: String = _arg("only")
	var results: Array[String] = []
	var failed: int = 0
	for index: int in SCENARIOS.size():
		var scenario: String = SCENARIOS[index]
		if only != "" and scenario != only:
			continue
		var problems: Array[String] = await _run_scenario(scenario, BASE_PORT + index)
		if problems.is_empty():
			results.append("  PASS  " + scenario)
		else:
			failed += 1
			results.append("  FAIL  " + scenario)
			for problem: String in problems:
				results.append("          - " + problem)
		# Let the OS free the port and the processes settle before the next pair starts.
		await get_tree().create_timer(1.0).timeout
	print("")
	print("NET EDGE TEST results:")
	for line: String in results:
		print(line)
	if results.is_empty():
		print("NET EDGE TEST: FAIL (no scenario named '%s')" % only)
		get_tree().quit(1)
	elif failed == 0:
		print("NET EDGE TEST: PASS")
		get_tree().quit(0)
	else:
		print("NET EDGE TEST: FAIL (%d scenario(s))" % failed)
		get_tree().quit(1)


## Runs one scenario (host + client process) and returns its problems (empty = pass).
func _run_scenario(scenario: String, port: int) -> Array[String]:
	print("--- NET EDGE scenario: %s (port %d)" % [scenario, port])
	var logs: Dictionary = {}
	var pids: Dictionary = {}
	var kill_file: String = _kill_file(scenario)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(kill_file))
	var problems: Array[String] = []
	var relay_port: int = 0
	if scenario == "lossy_link":
		relay_port = port + RELAY_PORT_OFFSET
		if not _relay_start(relay_port, port):
			problems.append("could not open the lossy relay on port %d" % relay_port)
	var sides: Array[String] = ["host", "client"]
	if scenario == "third_player_joins":
		sides.append("intruder")
	for side: String in sides:
		var log_path: String = "user://net_edge_%s_%s.log" % [scenario, side]
		DirAccess.remove_absolute(ProjectSettings.globalize_path(log_path))
		logs[side] = log_path
		var args := PackedStringArray([
			"--headless", "--path", ProjectSettings.globalize_path("res://"),
			"--log-file", ProjectSettings.globalize_path(log_path),
			SCENE_PATH, "--", "edge_role=" + side, "scenario=" + scenario, "port=" + str(port),
		])
		if side == "client" and relay_port > 0:
			args.append("connect_port=" + str(relay_port))
		pids[side] = OS.create_process(OS.get_executable_path(), args)
	var running: Dictionary = {}
	for side: String in sides:
		running[side] = int(pids[side]) > 0
		if not bool(running[side]):
			problems.append("could not start the %s process" % side)
	var killed_host: bool = false
	# Ask about a process only until it is gone: once reaped, Godot prints an error for every later question.
	var left: float = SCENARIO_TIMEOUT
	while left > 0.0 and running.values().has(true):
		for side: String in sides:
			if bool(running[side]) and not OS.is_process_running(int(pids[side])):
				running[side] = false
		if not killed_host and bool(running["host"]) and FileAccess.file_exists(kill_file):
			# The host asked to die without a goodbye (host_killed_playing): SIGKILL, like a crash or a pulled plug.
			OS.kill(int(pids["host"]))
			killed_host = true
			print("    (orchestrator: killed the host process)")
		await get_tree().create_timer(0.25).timeout
		left -= 0.25
	for side: String in sides:
		if bool(running[side]) and OS.is_process_running(int(pids[side])):
			OS.kill(int(pids[side]))
			problems.append("%s: still running after %d s (killed)" % [side, int(SCENARIO_TIMEOUT)])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(kill_file))
	if relay_port > 0:
		print("    (relay: %d packets relayed, %d dropped)" % [int(_relay_stats["relayed"]), int(_relay_stats["dropped"])])
		if int(_relay_stats["dropped"]) == 0:
			problems.append("the lossy relay dropped nothing (did the client use it?)")
		_relay_stop()

	var states: Dictionary = {}
	for side: String in sides:
		var text: String = FileAccess.get_file_as_string(String(logs[side]))
		states[side] = {}
		var done: bool = false
		for raw: String in text.split("\n"):
			var line: String = raw.strip_edges()
			if line.begins_with("EDGE FAIL:"):
				problems.append("%s: %s" % [side, line.trim_prefix("EDGE FAIL:").strip_edges()])
			elif line.begins_with("EDGE DONE"):
				done = true
			elif line.begins_with("EDGE STATE "):
				var rest: String = line.trim_prefix("EDGE STATE ")
				var space: int = rest.find(" ")
				var parsed: Variant = JSON.parse_string(rest.substr(space + 1))
				if parsed is Dictionary:
					(states[side] as Dictionary)[rest.substr(0, space)] = parsed
			elif line.contains("ERROR"):
				if line.contains(KNOWN_EXIT_NOISE):
					print("    (known, not failed) %s: %s" % [side, line])
				else:
					problems.append("%s log: %s" % [side, line])
			elif line.begins_with("EDGE INFO"):
				print("    %s: %s" % [side, line])
		var host_may_die: bool = side == "host" and killed_host
		if not done and not host_may_die:
			problems.append("%s: never printed EDGE DONE (crashed, stuck or watchdog); log %s" % [side, ProjectSettings.globalize_path(String(logs[side]))])
	problems.append_array(_compare_states(states["host"], states["client"]))
	print("    -> %s" % ("PASS" if problems.is_empty() else "FAIL"))
	return problems


## Both sides log "EDGE STATE <tag>" at the same moments: the shared parts must match, roles must differ.
func _compare_states(host_states: Dictionary, client_states: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	for tag: String in host_states:
		if not client_states.has(tag):
			continue
		var host_state: Dictionary = host_states[tag]
		var client_state: Dictionary = client_states[tag]
		for key: String in ["round", "map", "map_scene", "wins", "series_winner", "finished", "active"]:
			if str(host_state.get(key)) != str(client_state.get(key)):
				problems.append("state '%s': %s differs (host %s, client %s)" % [tag, key, host_state.get(key), client_state.get(key)])
		if str(host_state.get("role")) == str(client_state.get("role")):
			problems.append("state '%s': both computers play %s" % [tag, host_state.get("role")])
	return problems


func _kill_file(scenario: String) -> String:
	return "user://net_edge_%s.kill" % scenario


# --- lossy_link: a UDP relay between the client and the host ----------------------------------------
# ENet runs over UDP: the client sends to the relay, the relay forwards to the host and back. Every
# packet is dropped with RELAY_DROP chance, the rest are held for a random 20-80 ms (jitter; later
# packets may overtake earlier ones). Nothing in the game is changed for this.

func _relay_start(listen_port: int, host_port: int) -> bool:
	_relay_client_side = PacketPeerUDP.new()
	if _relay_client_side.bind(listen_port, "127.0.0.1") != OK:
		_relay_client_side = null
		return false
	_relay_host_side = PacketPeerUDP.new()
	_relay_host_side.bind(0, "127.0.0.1")
	_relay_host_side.set_dest_address("127.0.0.1", host_port)
	_relay_queue.clear()
	_relay_stats = {"relayed": 0, "dropped": 0}
	return true


func _relay_stop() -> void:
	if _relay_client_side != null:
		_relay_client_side.close()
	if _relay_host_side != null:
		_relay_host_side.close()
	_relay_client_side = null
	_relay_host_side = null
	_relay_queue.clear()


func _relay_poll() -> void:
	while _relay_client_side.get_available_packet_count() > 0:
		var packet: PackedByteArray = _relay_client_side.get_packet()
		_relay_client_ip = _relay_client_side.get_packet_ip()
		_relay_client_port = _relay_client_side.get_packet_port()
		_relay_enqueue(packet, true)
	while _relay_host_side.get_available_packet_count() > 0:
		_relay_enqueue(_relay_host_side.get_packet(), false)
	var now: int = Time.get_ticks_msec()
	var waiting: Array[Array] = []
	for entry: Array in _relay_queue:
		if int(entry[0]) > now:
			waiting.append(entry)
		elif bool(entry[1]):
			_relay_host_side.put_packet(entry[2])
		elif _relay_client_port != 0:
			_relay_client_side.set_dest_address(_relay_client_ip, _relay_client_port)
			_relay_client_side.put_packet(entry[2])
	_relay_queue = waiting


func _relay_enqueue(packet: PackedByteArray, to_host: bool) -> void:
	if randf() < RELAY_DROP:
		_relay_stats["dropped"] = int(_relay_stats["dropped"]) + 1
		return
	_relay_stats["relayed"] = int(_relay_stats["relayed"]) + 1
	_relay_queue.append([Time.get_ticks_msec() + randi_range(RELAY_DELAY_MS_MIN, RELAY_DELAY_MS_MAX), to_host, packet])


# =====================================================================================================
# Host and client parts, one pair per scenario
# =====================================================================================================

func _run_host_part() -> void:
	match _scenario:
		"host_leaves_playing":
			await _host_leaves_playing(&"leave")
		"host_quits_playing":
			await _host_leaves_playing(&"quit")
		"host_killed_playing":
			await _host_leaves_playing(&"kill")
		"host_leaves_cutscene":
			await _host_leaves_cutscene(Roles.PANTHER, MatchTypes.REASON_ESCAPED)
		"host_leaves_catch_cutscene":
			await _host_leaves_cutscene(Roles.CLOUSEAU, MatchTypes.REASON_CAUGHT)
		"host_leaves_endscreen":
			await _host_leaves_endscreen()
		"client_leaves_playing":
			await _host_client_leaves_playing()
		"client_leaves_endscreen":
			await _host_client_leaves_endscreen()
		"client_leaves_during_load":
			await _host_client_leaves_during_load()
		"rematch_during_cutscene":
			await _host_rematch_during_cutscene()
		"multi_round":
			await _host_multi_round()
		"secret_exit":
			await _host_secret_exit()
		"lag_spikes":
			await _host_lag_spikes()
		"host_leaves_countdown":
			await _host_leaves_countdown()
		"client_leaves_countdown":
			await _host_client_leaves_playing(MatchTypes.Phase.COUNTDOWN)
		"lossy_link":
			await _host_lossy_link()
		"host_menu_during_load":
			await _host_menu_during_load()
		"third_player_joins":
			await _host_third_player_joins()
		_:
			_fail("unknown scenario '%s'" % _scenario)


func _run_client_part() -> void:
	match _scenario:
		"host_leaves_playing", "host_quits_playing":
			await _client_host_leaves(10.0, false)
		"host_killed_playing":
			await _client_host_leaves(45.0, false)
		"host_leaves_cutscene", "host_leaves_catch_cutscene":
			await _client_host_leaves(10.0, true)
		"host_leaves_endscreen":
			await _client_host_leaves_endscreen()
		"client_leaves_playing":
			await _client_leaves_playing()
		"client_leaves_endscreen":
			await _client_leaves_endscreen()
		"client_leaves_during_load":
			await _client_leaves_during_load()
		"rematch_during_cutscene":
			await _client_follow_rounds(3)
		"multi_round":
			await _client_follow_rounds(6)
		"secret_exit":
			await _client_secret_exit()
		"lag_spikes":
			await _client_lag_spikes()
		"host_leaves_countdown":
			await _client_host_leaves_countdown()
		"client_leaves_countdown":
			await _client_leaves_countdown()
		"lossy_link":
			await _client_lossy_link()
		"host_menu_during_load":
			await _client_host_leaves_endscreen()
		"third_player_joins":
			await _client_third_player_joins()
		_:
			_fail("unknown scenario '%s'" % _scenario)


# --- 1. The host leaves mid-match ----------------------------------------------------------------

## `how`: &"leave" = Net.leave() (session closed, process stays), &"quit" = the game quits (window closed),
## &"kill" = the process dies without a goodbye (the orchestrator sends SIGKILL).
func _host_leaves_playing(how: StringName) -> void:
	if not await _host_start(Roles.PANTHER):
		return
	await _walk_local(30)
	# A short timer, so a client that keeps "playing" the dead match on its own would end it soon
	# (the snapshot carries time_left to the client).
	MatchState.time_left = 6.0
	MatchState.snapshot_changed.emit()
	await _seconds(1.0)
	_info("host leaves (%s) at time_left %.1f" % [how, MatchState.time_left])
	match how:
		&"leave":
			Net.leave()
			await _seconds(2.0)
		&"quit":
			_side_done()  # never returns
		&"kill":
			FileAccess.open(_kill_file(_scenario), FileAccess.WRITE).store_string("kill")
			await _seconds(30.0)
			_fail("the orchestrator did not kill the host")


## Client: wait for the host to vanish, then check that the game is back in a clean menu.
func _client_host_leaves(detect_seconds: float, expect_end_animation: bool) -> void:
	if not await _client_start():
		return
	_check(await _wait_until(func() -> bool: return MatchState.time_left < 10.0 or MatchState.phase == MatchTypes.Phase.ENDED, 10.0),
			"the host's snapshot (short timer / end) did not arrive")
	if expect_end_animation:
		_check(await _wait_until(func() -> bool: return MatchState.phase == MatchTypes.Phase.ENDED, 10.0), "the match did not end")
		await _frames(2)
		_check(not EndCutscene.banner_ready(), "no end animation is playing")
		_check(_count_cutscene_nodes() > 0, "no CutsceneActor stand-ins are in the match")
	var started: int = Time.get_ticks_msec()
	_check(await _wait_until(func() -> bool: return _session_end_reasons.has(Net.END_HOST_LEFT), detect_seconds),
			"the client never noticed that the host left (waited %d s)" % int(detect_seconds))
	_info("noticed the host leaving after %.1f s" % ((Time.get_ticks_msec() - started) / 1000.0))
	await _check_back_in_menu("The host left.")


## Checks after "the host left": the menu is open, no match / characters / stand-ins are left, the game is
## in local mode, and the dead match does not go on ticking in MatchState (a phantom "time up" later).
func _check_back_in_menu(expected_message: String) -> void:
	_check(await _wait_until(_menu_is_open, 5.0), "the menu did not open (current scene: %s)" % _scene_name())
	await _frames(10)
	_check(Net.last_message == expected_message, "Net.last_message is '%s', not '%s'" % [Net.last_message, expected_message])
	_check(MatchState.get_match() == null, "a match is still registered")
	_check(get_tree().get_nodes_in_group("match").is_empty(), "a match node is still in the tree")
	_check(get_tree().get_nodes_in_group("characters").is_empty(), "characters are still in the tree")
	_check(_count_cutscene_nodes() == 0, "cutscene stand-ins are still in the tree")
	_check(not Net.is_networked(), "still networked")
	_check(multiplayer.multiplayer_peer is OfflineMultiplayerPeer, "the ENet peer was not closed")
	_check(not MatchSeries.active, "the series is still active")
	_check(MatchState.is_authority and LocalView.allow_switch, "not back in local mode (authority / Tab)")
	var ends_before: int = _match_ends
	await _seconds(8.0)
	_check(_match_ends == ends_before,
			"BUG: the dead match ended by itself %d time(s) while the menu was open (reason %s): MatchState kept ticking"
			% [_match_ends - ends_before, MatchState.end_reason])
	_check(MatchState.phase != MatchTypes.Phase.PLAYING and MatchState.phase != MatchTypes.Phase.COUNTDOWN,
			"BUG: MatchState is still in phase %d (PLAYING/COUNTDOWN) in the menu" % MatchState.phase)
	_check(_menu_is_open(), "the menu was replaced (current scene: %s)" % _scene_name())
	var orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_info("orphan nodes in the menu: %d" % orphans)
	if orphans > 0:
		Node.print_orphan_nodes()


# --- 2. The host leaves during the end animation / on the end screen --------------------------------

func _host_leaves_cutscene(winner: StringName, reason: StringName) -> void:
	if not await _host_start(Roles.PANTHER):
		return
	var panther: Character = _character(Roles.PANTHER)
	var clouseau: Character = _character(Roles.CLOUSEAU)
	if reason == MatchTypes.REASON_CAUGHT and panther != null and clouseau != null:
		# The catch animation starts from where they stand; put them close like a real catch.
		await _seconds(0.5)
	MatchState.request_end(winner, reason)
	await _seconds(0.8)
	_check(not EndCutscene.banner_ready(), "host: no end animation is playing")
	_info("host quits during the %s animation" % reason)
	_side_done()  # quits


func _host_leaves_endscreen() -> void:
	if not await _host_start(Roles.PANTHER):
		return
	MatchState.request_end(Roles.CLOUSEAU, MatchTypes.REASON_CAUGHT)
	_check(await _wait_until(func() -> bool: return EndCutscene.banner_ready(), 6.0), "host: the end screen never showed")
	await _seconds(1.0)
	var overlay: Node = _overlay()
	_check(overlay != null, "host: no NetOverlay")
	var menu_button: Button = _overlay_button("MAIN MENU")
	_check(menu_button != null and menu_button.is_visible_in_tree(), "host: the MAIN MENU button is not shown")
	_info("host presses MAIN MENU on the end screen")
	if menu_button != null:
		menu_button.pressed.emit()
	else:
		Net.go_to_menu()
	_check(await _wait_until(_menu_is_open, 5.0), "host: the menu did not open")
	_check(not Net.is_networked() and MatchState.get_match() == null, "host: not cleanly back in the menu")
	await _seconds(2.0)


func _client_host_leaves_endscreen() -> void:
	if not await _client_start():
		return
	_check(await _wait_until(func() -> bool: return MatchState.phase == MatchTypes.Phase.ENDED, 10.0), "the match did not end")
	_check(await _wait_until(func() -> bool: return _session_end_reasons.has(Net.END_HOST_LEFT), 12.0),
			"the client never noticed that the host left")
	await _check_back_in_menu("The host left.")


# --- 3. The client leaves ------------------------------------------------------------------------

func _host_client_leaves_playing(phase: int = MatchTypes.Phase.PLAYING) -> void:
	if not await _host_start(Roles.CLOUSEAU, phase):
		return
	_check(await _wait_until(func() -> bool: return MatchState.end_reason == MatchTypes.REASON_DISCONNECT, 10.0),
			"host: the client quit but the match did not end as disconnect (phase %d, reason '%s')" % [MatchState.phase, MatchState.end_reason])
	_check(MatchState.winner == Roles.CLOUSEAU, "host: the host (Clouseau) did not win, winner '%s'" % MatchState.winner)
	_check(MatchSeries.aborted and MatchSeries.is_finished(), "host: the series is not aborted")
	_check(_session_end_reasons.has(Net.END_PEER_LEFT), "host: no session_ended(peer_left)")
	_check(Net.is_networked() and Net.is_host() and Net.get_other_peer_id() == 0, "host: not back to waiting for a player")
	_check(Net.get_local_role() == &"", "host: still has a session role")
	await _frames(10)
	var next_button: Button = _overlay_rematch_button()
	_check(next_button != null and not next_button.visible, "host: NEXT ROUND is offered without a client")
	var menu_button: Button = _overlay_button("MAIN MENU")
	_check(menu_button != null and menu_button.is_visible_in_tree(), "host: the MAIN MENU button is not shown")
	var director: SeriesDirector = _director()
	_check(director != null and director.next_round_left < 0.0, "host: the series director still counts down to a next round")
	var match_id: int = _match_id()
	await _seconds(MatchSeries.NEXT_ROUND_DELAY + 1.0)
	_check(_match_id() == match_id, "host: a new round started without a client")
	if menu_button != null:
		menu_button.pressed.emit()
	_check(await _wait_until(_menu_is_open, 5.0), "host: MAIN MENU did not open the menu")
	_check(not Net.is_networked(), "host: still hosting after MAIN MENU")


func _client_leaves_playing() -> void:
	if not await _client_start():
		return
	await _walk_local(20)
	_info("client quits mid-match")
	_side_done()  # quits


func _client_leaves_countdown() -> void:
	if not await _client_start(MatchTypes.Phase.COUNTDOWN):
		return
	_info("client quits during the countdown (%.1f s left)" % MatchState.countdown_left)
	_side_done()  # quits


## The host quits during "3, 2, 1" (once the client is in the countdown too).
func _host_leaves_countdown() -> void:
	if not await _host_start(Roles.PANTHER, MatchTypes.Phase.COUNTDOWN):
		return
	await _wait_flag("in_countdown", 5.0)
	_info("host quits during the countdown (%.1f s left)" % MatchState.countdown_left)
	_side_done()  # quits


func _client_host_leaves_countdown() -> void:
	if not await _client_start(MatchTypes.Phase.COUNTDOWN):
		return
	_send_flag("in_countdown")
	_check(await _wait_until(func() -> bool: return _session_end_reasons.has(Net.END_HOST_LEFT), 10.0),
			"the client never noticed that the host left")
	await _check_back_in_menu("The host left.")


## The client presses MAIN MENU on the end screen, then joins the same host again: a fresh series.
func _host_client_leaves_endscreen() -> void:
	if not await _host_start(Roles.PANTHER):
		return
	MatchState.request_end(Roles.PANTHER, MatchTypes.REASON_TIME_UP)
	var old_match: int = _match_id()
	_check(await _wait_until(func() -> bool: return Net.get_other_peer_id() == 0, 10.0), "host: the client did not leave")
	_check(Net.is_networked() and Net.is_host(), "host: stopped hosting when the client left")
	# CLAUDE.md: "A player leaving ends the series (aborted, reason disconnect)", on the end screen too.
	_check(MatchSeries.aborted and MatchSeries.is_finished(),
			"BUG: the client left on the end screen but the series is not aborted (the HUD counts down to round %d)" % (MatchSeries.round_index + 1))
	await _frames(5)
	var next_button: Button = _overlay_rematch_button()
	_check(next_button != null and not next_button.visible, "host: NEXT ROUND is offered without a client")
	_info("host after the client left: series round %d, aborted %s, finished %s" % [MatchSeries.round_index, MatchSeries.aborted, MatchSeries.is_finished()])
	# The client comes back: a new series must start on both computers, round 1, 0-0.
	_check(await _wait_until(func() -> bool: return _match_id() != old_match and MatchState.is_playing(), 30.0),
			"host: the second join did not start a match")
	_check(MatchSeries.active and MatchSeries.round_index == 1 and MatchSeries.wins == [0, 0], "host: the rejoin did not start a new series")
	_check(Net.get_local_role() == Roles.PANTHER, "host: the host's role changed after the rejoin")
	_log_state("rejoin")
	await _wait_flag("client_done", 20.0)


func _client_leaves_endscreen() -> void:
	if not await _client_start():
		return
	_check(await _wait_until(func() -> bool: return MatchState.phase == MatchTypes.Phase.ENDED, 10.0), "the match did not end")
	_check(await _wait_until(func() -> bool: return EndCutscene.banner_ready(), 6.0), "the end screen never showed")
	await _frames(5)
	var menu_button: Button = _overlay_button("MAIN MENU")
	_check(menu_button != null and menu_button.is_visible_in_tree(), "the MAIN MENU button is not shown")
	_info("client presses MAIN MENU on the end screen")
	if menu_button != null:
		menu_button.pressed.emit()
	else:
		Net.go_to_menu()
	_check(await _wait_until(_menu_is_open, 5.0), "the menu did not open")
	_check(not Net.is_networked() and MatchState.get_match() == null, "not cleanly back in the menu")
	await _seconds(2.0)
	_info("client joins again")
	_check(Net.join("127.0.0.1", _port) == OK, "the second join() failed")
	_check(await _wait_until(func() -> bool: return MatchState.get_match() != null and MatchState.is_playing(), 30.0),
			"the second join did not reach a match")
	_check(Net.get_local_role() == Roles.CLOUSEAU, "wrong role after the rejoin: %s" % Net.get_local_role())
	_check(MatchSeries.active and MatchSeries.round_index == 1 and MatchSeries.wins == [0, 0], "the rejoin did not get a new series")
	_log_state("rejoin")
	_send_flag("client_done")
	await _seconds(0.5)


# --- 3b. The client leaves while the host loads the next round ------------------------------------

func _host_client_leaves_during_load() -> void:
	if not await _host_start(Roles.PANTHER):
		return
	# Time up has no end animation: the NEXT ROUND button shows at once. The host presses it right away,
	# the client quits at the same moment (or the 9 s timer fires just as the client presses MAIN MENU).
	MatchState.request_end(Roles.CLOUSEAU, MatchTypes.REASON_TIME_UP)
	await _frames(2)
	_info("host presses NEXT ROUND while the client quits")
	Net.request_rematch()
	_check(await _wait_until(func() -> bool: return Net.get_other_peer_id() == 0, 10.0), "host: the client did not leave")
	await _seconds(3.0)
	# Whatever happened, the host must not be stuck: it needs a match with the end-screen overlay (MAIN MENU),
	# or the menu. A match without characters and without NetOverlay is a dead end.
	var current: Match = MatchState.get_match() as Match
	if current != null:
		_check(current.get_node_or_null("NetOverlay") != null,
				"BUG: host stuck in an empty match without NetOverlay (no MAIN MENU button) after the client left during the load (phase %d, %d characters)"
				% [MatchState.phase, current.characters.size()])
		_check(current.characters.size() == 2 or MatchState.phase == MatchTypes.Phase.ENDED,
				"BUG: host's match has %d characters in phase %d (nothing will ever start)" % [current.characters.size(), MatchState.phase])
		_check(_overlay_button("MAIN MENU") != null and _overlay_button("MAIN MENU").is_visible_in_tree(),
				"host: no visible MAIN MENU button after the client left during the load")
	else:
		_check(_menu_is_open(), "host: no match and no menu")
	_check(Net.is_networked() and Net.is_host(), "host: stopped hosting")


func _client_leaves_during_load() -> void:
	if not await _client_start():
		return
	_check(await _wait_until(func() -> bool: return MatchState.phase == MatchTypes.Phase.ENDED, 10.0), "the match did not end")
	_info("client quits as the round ends")
	_side_done()  # quits


# --- 4. NEXT ROUND during the end animation, and pressed twice ------------------------------------

func _host_rematch_during_cutscene() -> void:
	if not await _host_start(Roles.PANTHER):
		return
	_log_state("r1_start")
	MatchState.request_end(Roles.PANTHER, MatchTypes.REASON_ESCAPED)
	await _seconds(0.5)
	_check(not EndCutscene.banner_ready(), "host: no end animation is playing")
	var registered: int = _match_registrations
	var old_match: int = _match_id()
	_info("host: NEXT ROUND during the escape animation, twice in one frame, then again 3 frames later")
	Net.request_rematch()
	Net.request_rematch()
	await _frames(3)
	Net.request_rematch()
	_check(await _wait_until(func() -> bool: return _match_id() != old_match and MatchState.is_playing(), 20.0), "host: round 2 did not start")
	await _seconds(1.0)
	_check(_match_registrations - registered == 1, "host: %d matches were loaded for one NEXT ROUND" % (_match_registrations - registered))
	_check(MatchSeries.round_index == 2 and Net.get_local_role() == Roles.CLOUSEAU, "host: round 2 is wrong (round %d, role %s)" % [MatchSeries.round_index, Net.get_local_role()])
	_log_state("r2_start")
	await _walk_local(20)

	# Round 2: the end screen's NEXT ROUND button pressed twice in one frame and once more a frame later.
	# The client (the Panther now) wins, so the series goes on (1-1; a host win would decide it).
	MatchState.request_end(Roles.PANTHER, MatchTypes.REASON_ESCAPED)
	_check(await _wait_until(func() -> bool: return EndCutscene.banner_ready(), 6.0), "host: the end screen never showed")
	await _frames(3)
	var button: Button = _overlay_rematch_button()
	_check(button != null and button.visible and button.text == "NEXT ROUND", "host: no NEXT ROUND button on the end screen")
	registered = _match_registrations
	old_match = _match_id()
	_log_state("r2_end")
	if button != null:
		_info("host: NEXT ROUND button pressed twice in one frame, then once more")
		button.pressed.emit()
		button.pressed.emit()
		await _frames(1)
		if is_instance_valid(button):
			button.pressed.emit()
	_check(await _wait_until(func() -> bool: return _match_id() != old_match and MatchState.is_playing(), 20.0), "host: round 3 did not start")
	await _seconds(1.0)
	_check(_match_registrations - registered == 1, "host: %d matches were loaded for a double press" % (_match_registrations - registered))
	_check(MatchSeries.round_index == 3 and Net.get_local_role() == Roles.PANTHER, "host: round 3 is wrong")
	_log_state("r3_start")
	await _seconds(0.5)
	_send_flag("finish")
	await _wait_flag("client_done", 15.0)


## Client of the round scenarios: log the state at every round start and end, until the host says finish.
func _client_follow_rounds(max_rounds: int) -> void:
	if not await _client_start():
		return
	var seen: int = 0
	var last_role: StringName = &""
	var last_match: int = 0
	while seen < max_rounds and not _flags.has("finish"):
		var this_match: int = last_match
		var ok: bool = await _wait_until(func() -> bool:
				return _flags.has("finish") or (_match_id() != this_match and _match_id() != 0 and MatchState.is_playing()), 40.0)
		if _flags.has("finish") and not (_match_id() != this_match and MatchState.is_playing()):
			break
		if not ok:
			_fail("round %d did not start here" % (seen + 1))
			break
		last_match = _match_id()
		seen += 1
		var role: StringName = Net.get_local_role()
		if last_role != &"" and MatchSeries.round_index != 1:
			_check(role == Roles.other(last_role), "round %d: my role did not swap (%s again)" % [MatchSeries.round_index, role])
		last_role = role
		var match_scene: Match = MatchState.get_match() as Match
		_check(match_scene != null and match_scene.characters.size() == 2, "round %d: characters missing" % MatchSeries.round_index)
		if match_scene != null and match_scene.get_character(role) != null:
			_check(match_scene.get_character(role).is_locally_controlled(), "round %d: my %s is not controlled here" % [MatchSeries.round_index, role])
		_check(LocalView.view_role == role, "round %d: the view is not my role" % MatchSeries.round_index)
		_log_state("r%d_start" % MatchSeries.round_index if MatchSeries.round_index > 1 or seen == 1 else "new_series_start")
		await _walk_local(15)
		var round_now: int = MatchSeries.round_index
		var ended: bool = await _wait_until(func() -> bool: return _flags.has("finish") or MatchState.phase == MatchTypes.Phase.ENDED, 40.0)
		if MatchState.phase == MatchTypes.Phase.ENDED:
			await _frames(2)
			_log_state("r%d_end" % round_now)
		elif not ended:
			_fail("round %d did not end here" % round_now)
			break
	if not _flags.has("finish"):
		await _wait_flag("finish", 30.0)
	_send_flag("client_done")
	await _seconds(0.5)


# --- 5. Many rounds in a row ---------------------------------------------------------------------

func _host_multi_round() -> void:
	if not await _host_start(Roles.PANTHER):
		return
	# Winners (by role) and how the next round is started. Player 0 = host. Round 1 host = Panther.
	# R1 Panther wins (host 1-0), R2 Panther wins (client, 1-1), R3 Panther wins (host 2-1),
	# R4 Panther wins (client 2-2), R5 Clouseau (the client) wins: two in a row -> the client wins the series.
	var plan: Array[Dictionary] = [
		{"winner": Roles.PANTHER, "reason": MatchTypes.REASON_ESCAPED, "next": "button"},
		{"winner": Roles.PANTHER, "reason": MatchTypes.REASON_ESCAPED, "next": "timer"},
		{"winner": Roles.PANTHER, "reason": MatchTypes.REASON_ESCAPED, "next": "api"},
		{"winner": Roles.PANTHER, "reason": MatchTypes.REASON_ESCAPED, "next": "button"},
		{"winner": Roles.CLOUSEAU, "reason": MatchTypes.REASON_CAUGHT, "next": "button"},
	]
	var expected_wins: Array = [[1, 0], [1, 1], [2, 1], [2, 2], [2, 3]]
	var last_role: StringName = &""
	var maps: Array[String] = []
	for index: int in plan.size():
		var step: Dictionary = plan[index]
		var round_number: int = index + 1
		_check(MatchSeries.round_index == round_number, "host: expected round %d, got %d" % [round_number, MatchSeries.round_index])
		var role: StringName = Net.get_local_role()
		_check(role == (Roles.PANTHER if round_number % 2 == 1 else Roles.CLOUSEAU), "host: round %d role is %s" % [round_number, role])
		if last_role != &"":
			_check(role == Roles.other(last_role), "host: round %d did not swap roles" % round_number)
		last_role = role
		_check(MapCatalog.selected_id == MatchSeries.map_id, "host: round %d MapCatalog / series map differ" % round_number)
		_check(MatchSeries.map_id not in maps or maps.size() >= MapCatalog.list_playable_maps().size(),
				"host: round %d repeats map %s" % [round_number, MatchSeries.map_id])
		maps.append(MatchSeries.map_id)
		_log_state("r%d_start" % round_number)
		await _walk_local(15)
		MatchState.request_end(StringName(step["winner"]), StringName(step["reason"]))
		_check(await _wait_until(func() -> bool: return EndCutscene.banner_ready(), 6.0), "host: round %d end screen never showed" % round_number)
		await _frames(5)
		_check(MatchSeries.wins == expected_wins[index], "host: round %d score %s, expected %s" % [round_number, MatchSeries.wins, expected_wins[index]])
		_log_state("r%d_end" % round_number)
		var old_match: int = _match_id()
		match String(step["next"]):
			"button":
				var button: Button = _overlay_rematch_button()
				_check(button != null and button.visible, "host: round %d: no continue button" % round_number)
				if button != null:
					_check(button.text == MatchSeries.continue_label(), "host: button says %s" % button.text)
					button.pressed.emit()
			"timer":
				_info("host: waiting for the series timer (%.0f s)" % MatchSeries.NEXT_ROUND_DELAY)
			"api":
				Net.request_rematch()
		var wait_for: float = MatchSeries.NEXT_ROUND_DELAY + 15.0
		_check(await _wait_until(func() -> bool: return _match_id() != old_match and MatchState.is_playing(), wait_for),
				"host: the match after round %d did not start" % round_number)
	_check(MatchSeries.round_index == 1 and MatchSeries.wins == [0, 0] and MatchSeries.series_winner == -1,
			"host: NEW SERIES did not reset the series")
	_check(Net.get_local_role() == Roles.PANTHER, "host: the new series does not start with the first role")
	_info("maps played: %s, then %s" % [maps, MatchSeries.map_id])
	_log_state("new_series_start")
	await _seconds(0.5)
	_send_flag("finish")
	await _wait_flag("client_done", 15.0)


# --- 6. Secret exit ------------------------------------------------------------------------------

func _host_secret_exit() -> void:
	if not await _host_start(Roles.PANTHER):
		return
	_check(int(MatchState.settings["exit_mode"]) == MatchTypes.ExitMode.RANDOM, "host: exit mode is not Random")
	await _wait_flag("client_ready", 10.0)
	MatchState.report_diamond_touched(Roles.PANTHER)
	_check(MatchState.active_exit_id >= 0, "host: no active exit after the diamond was taken")
	_info("round 1: active exit %d (host Panther, client Clouseau)" % MatchState.active_exit_id)
	# More snapshots: an effect on each side and some periodic ones.
	MatchState.request_effect(Roles.CLOUSEAU, &"edge_test", 1.0, {})
	MatchState.request_effect(Roles.PANTHER, &"edge_test", 1.0, {})
	await _seconds(3.0)
	_send_flag("check_hidden", MatchState.active_exit_id)
	await _wait_flag("hidden_checked", 10.0)
	MatchState.report_exit_touched(Roles.PANTHER, MatchState.active_exit_id)
	_check(MatchState.end_reason == MatchTypes.REASON_ESCAPED, "host: the escape did not end the match")
	await _seconds(1.0)
	var old_match: int = _match_id()
	Net.request_rematch()
	_check(await _wait_until(func() -> bool: return _match_id() != old_match and MatchState.is_playing(), 20.0), "host: round 2 did not start")
	# Round 2: the client is the Panther and must know the exit; the host (Clouseau) still decides it.
	_check(Net.get_local_role() == Roles.CLOUSEAU, "host: round 2 role is not Clouseau")
	await _wait_flag("client_ready_2", 10.0)
	MatchState.report_diamond_touched(Roles.PANTHER)
	# The host is Clouseau now. It judges the exit, so MatchState holds the id here (a design limit of a
	# host-authoritative game: see AGENT_REPORT.md), but nothing this player sees may show it.
	_check(MatchState.active_exit_id >= 0, "host: no active exit after the diamond was taken (round 2)")
	_check(LocalView.view_role == Roles.CLOUSEAU, "host: round 2 view is not Clouseau")
	_check(MatchState.get_active_exit_for(LocalView.view_role) == -1,
			"host: get_active_exit_for(Clouseau) shows the secret exit to the host's Clouseau")
	await _seconds(1.5)
	_check(_pulsing_exits().is_empty(), "host: the host's Clouseau view draws exit(s) %s as active" % [_pulsing_exits()])
	_info("round 2: active exit %d (host Clouseau, client Panther), drawn active here: %s" % [MatchState.active_exit_id, _pulsing_exits()])
	_send_flag("check_known", MatchState.active_exit_id)
	await _wait_flag("client_done", 15.0)


func _client_secret_exit() -> void:
	if not await _client_start():
		return
	# Every value the client ever holds before the end is watched, frame by frame and by signal.
	var leaks: Array[String] = []
	var on_exit := func(exit_id: int) -> void:
		if Net.get_local_role() == Roles.CLOUSEAU and exit_id != -1 and MatchState.phase != MatchTypes.Phase.ENDED:
			leaks.append("active_exit_changed(%d) in phase %d" % [exit_id, MatchState.phase])
	MatchState.active_exit_changed.connect(on_exit)
	_check(Net.get_local_role() == Roles.CLOUSEAU, "round 1: the client is not Clouseau")
	_send_flag("client_ready")
	var frames_checked: int = 0
	while not _flags.has("check_hidden"):
		if MatchState.phase != MatchTypes.Phase.ENDED:
			if MatchState.active_exit_id != -1:
				leaks.append("active_exit_id %d in phase %d" % [MatchState.active_exit_id, MatchState.phase])
			if int(MatchState.settings.get("rng_seed", 0)) != 0:
				leaks.append("rng_seed %d" % int(MatchState.settings["rng_seed"]))
			if MatchState.get_active_exit_for(Roles.CLOUSEAU) != -1 or MatchState.get_active_exit_for(Roles.PANTHER) != -1:
				leaks.append("get_active_exit_for() returned an exit")
		frames_checked += 1
		await get_tree().physics_frame
	_check(MatchState.diamond_holder == Roles.PANTHER, "round 1: the client never learned that the diamond was taken")
	_check(_pulsing_exits().is_empty(), "round 1: Clouseau's view draws exit(s) %s as active" % [_pulsing_exits()])
	_check(leaks.is_empty(), "SECRET EXIT LEAK on Clouseau's computer: %s" % ", ".join(leaks.slice(0, 5)))
	_info("round 1: checked %d frames, the host's exit was %d, the client saw %d" % [frames_checked, int(_flag_values.get("check_hidden", -2)), MatchState.active_exit_id])
	_send_flag("hidden_checked")
	_check(await _wait_until(func() -> bool: return MatchState.phase == MatchTypes.Phase.ENDED, 10.0), "round 1 did not end")
	await _frames(3)
	_info("after the end (allowed): the client sees exit %d" % MatchState.active_exit_id)
	MatchState.active_exit_changed.disconnect(on_exit)
	var old_match: int = _match_id()
	_check(await _wait_until(func() -> bool: return _match_id() != old_match and MatchState.is_playing(), 20.0), "round 2 did not start")
	_check(Net.get_local_role() == Roles.PANTHER, "round 2: the client is not the Panther")
	_send_flag("client_ready_2")
	await _wait_flag("check_known", 15.0)
	var host_exit: int = int(_flag_values.get("check_known", -2))
	_check(MatchState.active_exit_id == host_exit and host_exit >= 0,
			"round 2: the Panther's computer has exit %d, the host picked %d" % [MatchState.active_exit_id, host_exit])
	_check(MatchState.get_active_exit_for(Roles.PANTHER) == host_exit, "round 2: get_active_exit_for(Panther) is wrong")
	_info("round 2: the Panther's view draws exit(s) %s as active (host picked %d)" % [_pulsing_exits(), host_exit])
	_send_flag("client_done")
	await _seconds(0.5)


# --- 7. Lag spikes -------------------------------------------------------------------------------

func _host_lag_spikes() -> void:
	if not await _host_start(Roles.PANTHER):
		return
	_lag_every = 37
	_lag_ms_min = 50
	_lag_ms_max = 250
	await _walk_local(60)
	_log_state("r1_start")
	await _seconds(2.0)
	# Time up has no animation: NEXT ROUND at once, while the client is frozen for 1.5 s (longer than
	# Net.STOP_SYNC_TIMEOUT), so the host reloads before the client confirmed that it stopped syncing.
	_send_flag("freeze_soon")
	await _seconds(0.3)
	MatchState.request_end(Roles.CLOUSEAU, MatchTypes.REASON_TIME_UP)
	await _frames(2)
	var old_match: int = _match_id()
	Net.request_rematch()
	_check(await _wait_until(func() -> bool: return _match_id() != old_match and MatchState.is_playing(), 30.0), "host: round 2 did not start")
	_log_state("r2_start")
	await _walk_local(60)
	await _seconds(2.0)
	_lag_every = 0
	_send_flag("finish")
	await _wait_flag("client_done", 20.0)


func _client_lag_spikes() -> void:
	if not await _client_start():
		return
	_lag_every = 23
	_lag_ms_min = 50
	_lag_ms_max = 300
	_log_state("r1_start")
	await _walk_local(60)
	await _wait_flag("freeze_soon", 20.0)
	# Freeze the moment the end arrives (the host presses NEXT ROUND two frames later).
	_check(await _wait_until(func() -> bool: return MatchState.phase == MatchTypes.Phase.ENDED, 10.0), "the match did not end")
	_info("client freezes for 1.5 s at the round end")
	OS.delay_msec(1500)
	var old_match: int = _match_id()
	_check(await _wait_until(func() -> bool: return _match_id() != old_match and MatchState.is_playing(), 30.0), "round 2 did not start")
	_log_state("r2_start")
	await _walk_local(60)
	_lag_every = 0
	await _wait_flag("finish", 30.0)
	_send_flag("client_done")
	await _seconds(0.5)


# --- 8. A lossy, jittery link (the orchestrator's relay) -----------------------------------------

func _host_lossy_link() -> void:
	if not await _host_start(Roles.PANTHER):
		return
	_log_state("r1_start")
	var clouseau: Character = _character(Roles.CLOUSEAU)
	var start: Vector2 = clouseau.position if clouseau != null else Vector2.ZERO
	await _walk_local(40)
	var objects: Node = (MatchState.get_match() as Match).get_map().get_ability_objects_root()
	_check(await _wait_until(func() -> bool: return MatchState.has_effect(Roles.PANTHER, &"edge_lossy"), 15.0),
			"host: the client's forwarded effect did not arrive over the lossy link")
	_check(await _wait_until(func() -> bool: return objects.get_child_count() > 0, 15.0),
			"host: the client's Lasso did not appear over the lossy link")
	_check(await _wait_until(func() -> bool: return clouseau != null and clouseau.position.distance_to(start) > MOVED_PX, 15.0),
			"host: the client's Clouseau never moved here over the lossy link")
	_info("ping over the lossy link: %d ms" % Net.get_ping_ms())
	await _wait_flag("round1_checked", 20.0)
	MatchState.request_end(Roles.PANTHER, MatchTypes.REASON_ESCAPED)
	_check(await _wait_until(func() -> bool: return EndCutscene.banner_ready(), 6.0), "host: the end screen never showed")
	await _frames(5)
	_log_state("r1_end")
	var old_match: int = _match_id()
	var button: Button = _overlay_rematch_button()
	if button != null:
		button.pressed.emit()
	else:
		Net.request_rematch()
	_check(await _wait_until(func() -> bool: return _match_id() != old_match and MatchState.is_playing(), 30.0), "host: round 2 did not start")
	_log_state("r2_start")
	await _walk_local(40)
	await _seconds(3.0)
	_send_flag("finish")
	await _wait_flag("client_done", 20.0)


func _client_lossy_link() -> void:
	if not await _client_start():
		return
	_log_state("r1_start")
	var panther: Character = _character(Roles.PANTHER)
	var start: Vector2 = panther.position if panther != null else Vector2.ZERO
	await _walk_local(40)
	MatchState.request_effect(Roles.PANTHER, &"edge_lossy", 60.0, {})
	_check(await _wait_until(func() -> bool: return MatchState.has_effect(Roles.PANTHER, &"edge_lossy"), 15.0),
			"the forwarded effect did not come back over the lossy link")
	var mine: Character = _character(Roles.CLOUSEAU)
	_check(mine != null and mine.request_ability(1), "the Lasso did not activate")
	_check(await _wait_until(func() -> bool: return panther != null and panther.position.distance_to(start) > MOVED_PX, 15.0),
			"the host's Panther never moved here over the lossy link")
	_info("ping over the lossy link: %d ms" % Net.get_ping_ms())
	_send_flag("round1_checked")
	_check(await _wait_until(func() -> bool: return MatchState.phase == MatchTypes.Phase.ENDED, 20.0), "round 1 did not end")
	_check(MatchState.end_reason == MatchTypes.REASON_ESCAPED, "wrong end reason %s" % MatchState.end_reason)
	await _frames(5)
	_check(await _wait_until(func() -> bool: return EndCutscene.banner_ready(), 6.0), "the end screen never showed")
	_log_state("r1_end")
	var old_match: int = _match_id()
	_check(await _wait_until(func() -> bool: return _match_id() != old_match and MatchState.is_playing(), 30.0), "round 2 did not start")
	_check(Net.get_local_role() == Roles.PANTHER, "round 2 did not swap the roles")
	_log_state("r2_start")
	await _walk_local(40)
	await _wait_flag("finish", 30.0)
	_send_flag("client_done")
	await _seconds(0.5)


# --- 9. The host goes to the menu while the next round loads ----------------------------------------

func _host_menu_during_load() -> void:
	if not await _host_start(Roles.PANTHER):
		return
	MatchState.request_end(Roles.CLOUSEAU, MatchTypes.REASON_TIME_UP)
	_check(await _wait_until(func() -> bool: return EndCutscene.banner_ready(), 6.0), "host: the end screen never showed")
	await _frames(5)
	var next_button: Button = _overlay_rematch_button()
	var menu_button: Button = _overlay_button("MAIN MENU")
	_check(next_button != null and menu_button != null, "host: the end buttons are missing")
	if next_button == null or menu_button == null:
		return
	_info("host presses NEXT ROUND, then MAIN MENU 3 frames later (the load waits for the client to stop syncing)")
	next_button.pressed.emit()
	await _frames(3)
	if is_instance_valid(menu_button):
		menu_button.pressed.emit()
	_check(await _wait_until(_menu_is_open, 5.0), "host: the menu did not open")
	await _seconds(3.0)
	_check(_menu_is_open(), "BUG: the host left the menu again (current scene: %s): the cancelled load went on" % _scene_name())
	_check(MatchState.get_match() == null, "BUG: a match was opened on the host after MAIN MENU")
	_check(not Net.is_networked(), "host: still networked after MAIN MENU")


# --- 10. A third computer tries to join ------------------------------------------------------------

func _host_third_player_joins() -> void:
	if not await _host_start(Roles.PANTHER):
		return
	var client_id: int = Net.get_other_peer_id()
	var match_id: int = _match_id()
	_check(await _wait_until(func() -> bool: return _flags.has("client_done"), 40.0), "host: the client never finished")
	_check(Net.get_other_peer_id() == client_id, "host: the client changed (was %d, now %d)" % [client_id, Net.get_other_peer_id()])
	_check(_match_id() == match_id and MatchState.is_playing(), "host: the match was disturbed by the third computer")
	_check(multiplayer.get_peers().size() == 1, "host: %d peers connected" % multiplayer.get_peers().size())


func _client_third_player_joins() -> void:
	if not await _client_start():
		return
	var panther: Character = _character(Roles.PANTHER)
	_check(panther != null, "no Panther")
	# The intruder tries for up to Net.CONNECT_TIMEOUT (8 s) from about 4 s after the start.
	await _walk_local(60)
	await _seconds(12.0)
	_check(MatchState.is_playing() and Net.get_local_role() == Roles.CLOUSEAU, "the match here was disturbed")
	_send_flag("client_done")
	await _seconds(0.5)


func _run_intruder_part() -> void:
	await _seconds(4.0)
	var failed: Array[bool] = [false]
	Net.connection_failed.connect(func() -> void: failed[0] = true)
	_check(Net.join("127.0.0.1", _port) == OK, "intruder: join() failed to start")
	_check(await _wait_until(func() -> bool: return failed[0] or not Net.is_networked(), Net.CONNECT_TIMEOUT + 4.0),
			"intruder: neither refused nor timed out")
	_check(Net.get_local_role() == &"" and MatchState.get_match() == null, "intruder: got into the match")
	_check(Net.last_message.begins_with("Could not connect"), "intruder: last message '%s'" % Net.last_message)
	_info("intruder: refused (%s)" % Net.last_message)


# =====================================================================================================
# Helpers
# =====================================================================================================

## Host: start hosting as `role`, wait for the client and a match in `phase` (PLAYING by default).
func _host_start(role: StringName, phase: int = MatchTypes.Phase.PLAYING) -> bool:
	if Net.host(_port, role) != OK:
		_fail("host() failed on port %d" % _port)
		return false
	if not await _wait_until(func() -> bool: return Net.get_other_peer_id() != 0, 20.0):
		_fail("host: the client did not connect")
		return false
	if not await _wait_until(func() -> bool: return MatchState.get_match() != null and MatchState.phase == phase, 30.0):
		_fail("host: the match did not reach phase %d" % phase)
		return false
	if phase == MatchTypes.Phase.PLAYING:
		await _frames(5)
	return true


## Client: join the host (it started at the same time, so wait a moment), wait for a match in `phase`.
## `connect_port=` (lossy_link) points the client at the orchestrator's lossy relay instead of the host.
func _client_start(phase: int = MatchTypes.Phase.PLAYING) -> bool:
	await _seconds(1.0)
	if Net.join("127.0.0.1", int(_arg("connect_port", str(_port)))) != OK:
		_fail("join() failed")
		return false
	if not await _wait_until(func() -> bool: return MatchState.get_match() != null and MatchState.phase == phase, 30.0):
		_fail("the match did not reach phase %d (last status: %s)" % [phase, Net.last_message])
		return false
	if phase == MatchTypes.Phase.PLAYING:
		await _frames(5)
	return true


func _character(role: StringName) -> Character:
	var match_scene: Match = MatchState.get_match() as Match
	return match_scene.get_character(role) if match_scene != null else null


## Walk my own character right for `frames` physics frames (keeps the synchronizer busy).
func _walk_local(frames: int) -> void:
	var mine: Character = _character(Net.get_local_role())
	if mine == null:
		return
	var scripted := ScriptedInput.new()
	mine.set_input(scripted)
	scripted.move = Vector2.RIGHT
	await _frames(frames)
	if is_instance_valid(mine):
		scripted.move = Vector2.ZERO


func _overlay() -> Node:
	var match_scene: Node = MatchState.get_match()
	return match_scene.get_node_or_null("NetOverlay") if match_scene != null else null


## The overlay's button with this text (MAIN MENU), or null.
func _overlay_button(text: String) -> Button:
	var overlay: Node = _overlay()
	if overlay == null:
		return null
	for node: Node in overlay.find_children("*", "Button", true, false):
		if (node as Button).text == text:
			return node as Button
	return null


## The overlay's REMATCH / NEXT ROUND / NEW SERIES button (the first button), or null.
func _overlay_rematch_button() -> Button:
	var overlay: Node = _overlay()
	if overlay == null:
		return null
	for node: Node in overlay.find_children("*", "Button", true, false):
		if (node as Button).text != "MAIN MENU":
			return node as Button
	return null


## Exit ids whose floor mat this computer draws as the active, pulsing exit (ExitZone._pulsing is set in _draw).
func _pulsing_exits() -> Array[int]:
	var result: Array[int] = []
	var match_scene: Match = MatchState.get_match() as Match
	if match_scene == null:
		return result
	for exit: Node in match_scene.get_map().get_exits():
		if bool(exit.get("_pulsing")):
			result.append(int(exit.get("exit_id")))
	return result


func _director() -> SeriesDirector:
	var match_scene: Node = MatchState.get_match()
	return match_scene.get_node_or_null("SeriesDirector") as SeriesDirector if match_scene != null else null


func _count_cutscene_nodes() -> int:
	var count: int = 0
	for node: Node in get_tree().root.find_children("*", "", true, false):
		if node.get_script() != null and String((node.get_script() as Script).resource_path).contains("cutscene_actor"):
			count += 1
	return count


func _menu_is_open() -> bool:
	var scene: Node = get_tree().current_scene
	return scene != null and not scene is Match and scene.scene_file_path.begins_with("res://scenes/net/main_menu")


func _scene_name() -> String:
	var scene: Node = get_tree().current_scene
	return "<none>" if scene == null else "%s (%s)" % [scene.name, scene.scene_file_path]


## Instance id of the current match (0 = none). Comparing ids avoids touching a freed match.
func _match_id() -> int:
	var current: Node = MatchState.get_match()
	return current.get_instance_id() if current != null else 0


## One line the orchestrator compares with the other side's line of the same tag.
func _log_state(tag: String) -> void:
	var match_scene: Match = MatchState.get_match() as Match
	var map_scene: String = ""
	if match_scene != null:
		map_scene = match_scene.get_map().scene_file_path
	var state: Dictionary = {
		"round": MatchSeries.round_index, "role": String(Net.get_local_role()), "map": MatchSeries.map_id,
		"selected": MapCatalog.selected_id, "map_scene": map_scene, "wins": MatchSeries.wins,
		"series_winner": MatchSeries.series_winner, "finished": MatchSeries.is_finished(),
		"active": MatchSeries.active, "phase": MatchState.phase,
	}
	_check(MapCatalog.selected_id == MatchSeries.map_id, "state %s: MapCatalog.selected_id %s != series map %s" % [tag, MapCatalog.selected_id, MatchSeries.map_id])
	print("EDGE STATE %s %s" % [tag, JSON.stringify(state)])


func _send_flag(flag: String, value: Variant = null) -> void:
	if Net.get_other_peer_id() == 0:
		_fail("cannot send '%s': no other computer" % flag)
		return
	_rpc_flag.rpc_id(Net.get_other_peer_id(), flag, value)


func _wait_flag(flag: String, seconds: float) -> void:
	if not await _wait_until(func() -> bool: return _flags.has(flag), seconds):
		_fail("the other computer never sent '%s'" % flag)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_flag(flag: String, value: Variant) -> void:
	_flags[flag] = true
	_flag_values[flag] = value


func _arg(key: String, default: String = "") -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(key + "="):
			return arg.substr(key.length() + 1)
	return default


func _check(condition: bool, message: String) -> void:
	if not condition:
		_fail(message)


func _fail(message: String) -> void:
	_failures.append(message)
	print("EDGE FAIL: ", message)


func _info(message: String) -> void:
	print("EDGE INFO ", message)


## End this side: print the marker, close the session, quit (exit 0 = no failures).
func _side_done() -> void:
	print("EDGE DONE %s (%d failure(s))" % [_role_arg, _failures.size()])
	get_tree().quit(0 if _failures.is_empty() else 1)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _seconds(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _wait_until(condition: Callable, seconds: float) -> bool:
	var deadline: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if condition.call():
			return true
		await get_tree().physics_frame
	return bool(condition.call())


func _side_watchdog() -> void:
	await get_tree().create_timer(SIDE_TIMEOUT).timeout
	_fail("watchdog: the %s side of '%s' ran out of time (%d s)" % [_role_arg, _scenario, int(SIDE_TIMEOUT)])
	get_tree().quit(2)
