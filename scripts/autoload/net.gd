extends Node
## Network session (owner: NET-1): ENet host / join for a 1v1 LAN match, roles, loading the match on
## both computers and spawning both characters. The rest of the team only needs is_networked(),
## is_host(), get_local_role() and the signals; nobody else has to know about ENet.
##
## Host = server AND player (peer id 1). The other computer is the client. One client at most.
## Who decides what: each computer moves its own character; the host judges the match (MatchState).
## The game sync itself (positions, snapshots, abilities) is in the NetSync autoload.

## Client: the connection to the host is up (the roles follow right after).
signal connected
## Client: the host could not be reached (wrong IP, firewall, host not running).
signal connection_failed
## The other computer left or the connection broke. reason: see END_* below.
signal disconnected(reason: StringName)
## Both computers are connected and have their roles. The host then loads the match on both.
signal session_ready
## The session is over (left, host left, connection lost).
signal session_ended(reason: StringName)
## Human-readable status for the menu ("Waiting for the other player...").
signal status_changed(text: String)

## UDP port. Both computers must use the same one; the host must allow it in the firewall.
const DEFAULT_PORT: int = 7777
const DEFAULT_IP: String = "127.0.0.1"
## The A/B menu router: it opens this launch's menu design (scripts/ab/, ABConfig).
const MENU_SCENE: String = "res://scenes/net/menu_router.tscn"
const MATCH_SCENE: String = "res://scenes/match/match.tscn"
const SPAWNER_NAME: String = "CharacterSpawner"
const OVERLAY_SCRIPT: Script = preload("res://scripts/net/session/net_overlay.gd")
const MAX_CLIENTS: int = 1
## Seconds a client waits for the host before giving up.
const CONNECT_TIMEOUT: float = 8.0
## Rematch: longest wait for the client to stop syncing (s), then a short pause for packets on the way.
const STOP_SYNC_TIMEOUT: float = 1.0
const STOP_SYNC_GRACE: float = 0.15

const END_LEFT: StringName = &"left"  ## this computer left
const END_PEER_LEFT: StringName = &"peer_left"  ## host: the client left
const END_HOST_LEFT: StringName = &"host_left"  ## client: the host left
const END_FAILED: StringName = &"connection_failed"  ## client: could not connect

enum State { OFFLINE, HOSTING, JOINING, IN_SESSION }

## Last status text, so the menu can show it after a scene change ("The host left").
var last_message: String = ""

var _state: State = State.OFFLINE
## peer id -> role (&"panther" / &"clouseau")
var _roles: Dictionary = {}
var _client_id: int = 0
var _connect_time_left: float = 0.0
# Match loading handshake (host side).
var _host_match_ready: bool = false
var _client_match_ready: bool = false
var _client_characters_ready: bool = false
var _spawned: bool = false
var _sync_stopped: bool = false
## Host: a match load is on its way (stops a second Rematch / NEXT ROUND press).
var _loading: bool = false


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	MatchState.match_registered.connect(_on_match_registered)


func _process(delta: float) -> void:
	if _state == State.JOINING:
		_connect_time_left -= delta
		if _connect_time_left <= 0.0:
			_on_connection_failed()


# --- Foundation API ---------------------------------------------------------

## True while a LAN session (host or client) is running, also while the host waits for the client.
func is_networked() -> bool:
	return _state != State.OFFLINE


## The scene main.gd opens at startup: the menu. `godot -- local` skips it and opens a local match.
func get_start_scene_path() -> String:
	if "local" in OS.get_cmdline_user_args():
		return MATCH_SCENE
	return MENU_SCENE


## The role this computer plays in a network session; &"" in local mode (both roles on one PC).
func get_local_role() -> StringName:
	if _state != State.IN_SESSION:
		return &""
	return StringName(_roles.get(multiplayer.get_unique_id(), &""))


# --- Session API (NET-1) ----------------------------------------------------

## True on the computer that hosts (the server, which judges the match).
func is_host() -> bool:
	return is_networked() and multiplayer.is_server()


## The peer id that controls a role (1 = host), or 0 if nobody has it yet.
func get_peer_id_for_role(role: StringName) -> int:
	for peer_id: int in _roles:
		if StringName(_roles[peer_id]) == role:
			return peer_id
	return 0


## The role a peer controls, or &"".
func get_role_of_peer(peer_id: int) -> StringName:
	return StringName(_roles.get(peer_id, &""))


## Host: the client's peer id (0 = no client). Client: 1 (the host).
func get_other_peer_id() -> int:
	if not is_networked():
		return 0
	return _client_id if multiplayer.is_server() else 1


## Host only: true once the client has the match loaded and both characters spawned.
func is_client_in_match() -> bool:
	return is_host() and _client_characters_ready


## Round trip time to the other computer in milliseconds (-1 = no connection).
## ENet measures it all the time; on the same Wi-Fi it is usually 2..30 ms.
func get_ping_ms() -> int:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var other: int = get_other_peer_id()
	if enet == null or other == 0 or _state != State.IN_SESSION:
		return -1
	var packet_peer: ENetPacketPeer = enet.get_peer(other)
	if packet_peer == null:
		return -1
	return int(packet_peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))


## Start hosting: this computer becomes the server and plays `host_role`; the client gets the other role.
func host(port: int = DEFAULT_PORT, host_role: StringName = Roles.PANTHER) -> Error:
	leave(false)
	var peer := ENetMultiplayerPeer.new()
	var error: Error = peer.create_server(port, MAX_CLIENTS)
	if error != OK:
		_set_status("Could not host on port %d (error %d). Is the port already used?" % [port, error])
		return error
	multiplayer.multiplayer_peer = peer
	_state = State.HOSTING
	_roles = {1: host_role}
	_set_status("Hosting on port %d as %s. Waiting for the other player..." % [port, Roles.display_name(host_role)])
	return OK


## Connect to a host. `connected` (or `connection_failed`) follows; then `session_ready`.
func join(ip: String = DEFAULT_IP, port: int = DEFAULT_PORT) -> Error:
	leave(false)
	var peer := ENetMultiplayerPeer.new()
	var error: Error = peer.create_client(ip.strip_edges(), port)
	if error != OK:
		_set_status("Could not start the connection to %s:%d (error %d)." % [ip, port, error])
		return error
	multiplayer.multiplayer_peer = peer
	_state = State.JOINING
	_connect_time_left = CONNECT_TIMEOUT
	_set_status("Connecting to %s:%d..." % [ip, port])
	return OK


## Close the connection and go back to local mode. `emit_end` = emit session_ended(&"left").
func leave(emit_end: bool = true) -> void:
	var was_networked: bool = is_networked()
	if multiplayer.multiplayer_peer != null and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_state = State.OFFLINE
	_roles.clear()
	_client_id = 0
	PlayerProfile.set_rival_name("")
	_reset_handshake()
	MatchSeries.stop()
	NetSync.end_session()
	if was_networked and emit_end:
		session_ended.emit(END_LEFT)


## Leave the session and open the menu.
func go_to_menu() -> void:
	if MatchSeries.active:
		MapCatalog.selected_id = MatchSeries.first_map_id  # the menu shows the map picked there
	leave()
	get_tree().change_scene_to_file(MENU_SCENE)


## Host: load a fresh match on both computers (the end screen's button). In a series (MatchSeries) this
## is the next round (roles swapped, a new map), or a new series once the last one is decided.
func request_rematch() -> void:
	if is_host() and _client_id != 0 and not _loading:
		MatchSeries.prepare_next_round()
		_load_match()


## IPv4 addresses of this computer that the other computer can type in (no 127.x, no 169.254.x).
func get_lan_addresses() -> PackedStringArray:
	var result := PackedStringArray()
	for address: String in IP.get_local_addresses():
		if address.count(".") != 3 or address.begins_with("127.") or address.begins_with("169.254."):
			continue
		result.append(address)
	return result


# --- Connection events ------------------------------------------------------

func _on_peer_connected(id: int) -> void:
	if not multiplayer.is_server() or _state == State.OFFLINE:
		return
	if _client_id != 0:
		# Only one opponent. ENet's limit (MAX_CLIENTS) normally stops a third computer already.
		(multiplayer.multiplayer_peer as ENetMultiplayerPeer).disconnect_peer(id)
		return
	_client_id = id
	_roles[id] = Roles.other(StringName(_roles[1]))
	_rpc_session_start.rpc_id(id, _roles)
	_begin_session()
	# One game = a series of rounds; the host's role and map choice are round 1's.
	MatchSeries.start(StringName(_roles[1]), MapCatalog.selected_id)
	_load_match()


func _on_peer_disconnected(id: int) -> void:
	if not multiplayer.is_server() or id != _client_id:
		return
	_client_id = 0
	_roles.erase(id)
	_reset_handshake()
	_state = State.HOSTING
	last_message = "The other player left."
	_set_status(last_message + " Waiting for a new player...")
	# The old match's characters must not be replicated to the next client that joins: the replication
	# sends every spawned node to a new peer as soon as it connects, while that client is still in its menu
	# ("Node not found: Match/CharacterSpawner", "ID 2 not found in cache"). A hidden synchronizer hides
	# its node's spawn and its data (the client does the same in _rpc_stop_sync).
	_hide_characters_from_peers()
	if MatchState.get_match() != null and MatchState.phase != MatchTypes.Phase.ENDED:
		MatchState.request_end(StringName(_roles[1]), MatchTypes.REASON_DISCONNECT)
	elif MatchSeries.active and not MatchSeries.is_finished():
		# Left on the end screen between rounds: the series is over all the same (no next round comes).
		MatchSeries.aborted = true
	disconnected.emit(END_PEER_LEFT)
	session_ended.emit(END_PEER_LEFT)


func _on_connected_to_server() -> void:
	_set_status("Connected. Waiting for the host to start...")
	connected.emit()


func _on_connection_failed() -> void:
	if _state != State.JOINING:
		return
	leave(false)
	last_message = "Could not connect. Check the IP address, the port and the host's firewall."
	_set_status(last_message)
	connection_failed.emit()
	session_ended.emit(END_FAILED)


func _on_server_disconnected() -> void:
	var was_in_match: bool = MatchState.get_match() != null
	leave(false)
	if was_in_match:
		# The match is gone with the host. leave() made this computer the authority again, so a match
		# left in COUNTDOWN / PLAYING would go on ticking in the menu and end by itself ("time up")
		# minutes later (a phantom match_ended for ABTelemetry). Back to IDLE.
		MatchState.reset()
	last_message = "The host left."
	_set_status(last_message)
	disconnected.emit(END_HOST_LEFT)
	session_ended.emit(END_HOST_LEFT)
	if was_in_match:
		get_tree().change_scene_to_file(MENU_SCENE)


## Both sides: the other player's name (PlayerProfile).
@rpc("any_peer", "call_remote", "reliable")
func _rpc_player_name(player_name: String) -> void:
	PlayerProfile.set_rival_name(player_name)


## Client: the host sent the roles.
@rpc("authority", "call_remote", "reliable")
func _rpc_session_start(roles: Dictionary) -> void:
	_roles = roles.duplicate()
	_begin_session()


func _begin_session() -> void:
	_state = State.IN_SESSION
	last_message = ""
	# Tell the other computer the player's name (HUD, result screens); theirs comes the same way.
	if multiplayer.get_peers().size() > 0:
		_rpc_player_name.rpc(PlayerProfile.get_player_name())
	NetSync.begin_session()
	_set_status("Connected! You play %s." % Roles.display_name(get_local_role()))
	session_ready.emit()


# --- Loading the match and spawning -------------------------------------------

## Host: open the match here first, then on the client. The order matters for a rematch: the host
## frees the old characters first, so the client gets the "despawn" messages before its own reload.
func _load_match() -> void:
	_loading = true
	_reset_handshake()
	if _client_id != 0 and MatchState.get_match() != null:
		# Rematch: the client stops sending its position first, so no data arrives for a freed node.
		_sync_stopped = false
		_rpc_stop_sync.rpc_id(_client_id)
		var wait: float = STOP_SYNC_TIMEOUT
		while not _sync_stopped and wait > 0.0:
			await get_tree().process_frame
			wait -= get_process_delta_time()
		await get_tree().create_timer(STOP_SYNC_GRACE).timeout
		if _client_id == 0:
			# The client left while we waited (_on_peer_disconnected ran). Loading now would open a match
			# with nobody to spawn and no NetOverlay (no MAIN MENU button): a dead end. Stay on the end
			# screen instead, which shows MAIN MENU and waits for a new player.
			_loading = false
			return
	if MatchSeries.active and _client_id != 0:
		# Series: this round's roles (they swap every round) and map.
		_roles[1] = MatchSeries.role_of_player(0)
		_roles[_client_id] = MatchSeries.role_of_player(1)
		LocalView.set_view_role(get_local_role())
	get_tree().change_scene_to_file(MATCH_SCENE)
	await get_tree().process_frame
	await get_tree().process_frame
	_loading = false
	if _client_id != 0:
		# Reliable RPCs arrive in order: the client has the roles and the series before it loads the match.
		_rpc_series_round.rpc_id(_client_id, _roles, MatchSeries.to_dict())
		_rpc_load_match.rpc_id(_client_id, MapCatalog.selected_id)


## Client: this round's roles and the series state (MatchSeries), right before "load match".
@rpc("authority", "call_remote", "reliable")
func _rpc_series_round(roles: Dictionary, series: Dictionary) -> void:
	_roles = roles.duplicate()
	MatchSeries.from_dict(series)
	LocalView.set_view_role(get_local_role())


## Client: stop sending my character's state (the host is about to reload the match).
@rpc("authority", "call_remote", "reliable")
func _rpc_stop_sync() -> void:
	for node: Node in get_tree().get_nodes_in_group("characters"):
		var synchronizer := node.get_node_or_null(NetSync.SYNC_NAME) as MultiplayerSynchronizer
		if synchronizer != null and synchronizer.is_multiplayer_authority():
			synchronizer.public_visibility = false
	_rpc_sync_stopped.rpc_id(1)


## Host, when the client left: stop replicating the old match's characters (spawn and data) to anyone.
## The next client gets fresh characters with the next match.
func _hide_characters_from_peers() -> void:
	for node: Node in get_tree().get_nodes_in_group("characters"):
		var synchronizer := node.get_node_or_null(NetSync.SYNC_NAME) as MultiplayerSynchronizer
		if synchronizer == null:
			continue
		if not synchronizer.is_multiplayer_authority():
			# The client that left owned this one. Spawn visibility only counts synchronizers this computer
			# owns, so take it over (the character itself keeps its owner: nobody drives it any more).
			synchronizer.set_multiplayer_authority(multiplayer.get_unique_id(), false)
		synchronizer.public_visibility = false


## Host: the client stopped sending.
@rpc("any_peer", "call_remote", "reliable")
func _rpc_sync_stopped() -> void:
	if multiplayer.get_remote_sender_id() == _client_id:
		_sync_stopped = true


## Client: the host says "open the match" on this map (MapCatalog id).
@rpc("authority", "call_remote", "reliable")
func _rpc_load_match(map_id: String) -> void:
	if not MapCatalog.has_map(map_id):
		push_warning("Net: the host plays map '%s', which this computer does not have. Pull the same branch." % map_id)
		_set_status("The host's map '%s' is missing here: pull the same branch on both computers." % map_id)
	MapCatalog.selected_id = map_id
	get_tree().change_scene_to_file(MATCH_SCENE)


## Every computer: a match scene is ready. Add the spawner, then tell the host we are ready.
func _on_match_registered(match_node: Node) -> void:
	if _state != State.IN_SESSION:
		return
	var match_scene := match_node as Match
	if match_scene == null:
		return
	# The spawner must exist on both computers before the host spawns (same name, same path).
	var spawner := MultiplayerSpawner.new()
	spawner.name = SPAWNER_NAME
	spawner.spawn_function = _spawn_character
	spawner.spawn_path = NodePath("../" + str(match_scene.get_path_to(match_scene.get_map().get_characters_root())))
	match_scene.add_child(spawner)
	match_scene.character_spawned.connect(_on_character_spawned)
	var overlay: CanvasLayer = OVERLAY_SCRIPT.new()
	overlay.name = "NetOverlay"
	match_scene.add_child(overlay)
	if multiplayer.is_server():
		_host_match_ready = true
		_try_spawn()
	else:
		_rpc_client_match_ready.rpc_id(1)


## Host: the client's match scene (and spawner) is ready.
@rpc("any_peer", "call_remote", "reliable")
func _rpc_client_match_ready() -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != _client_id:
		return
	_client_match_ready = true
	_try_spawn()


func _try_spawn() -> void:
	if _spawned or not _host_match_ready or not _client_match_ready:
		return
	var match_scene := MatchState.get_match() as Match
	if match_scene == null:
		return
	var spawner := match_scene.get_node_or_null(SPAWNER_NAME) as MultiplayerSpawner
	if spawner == null:
		return
	_spawned = true
	for role: StringName in Roles.ALL:
		spawner.spawn({"role": role, "peer_id": get_peer_id_for_role(role)})


## Runs on BOTH computers for every spawn (the host when it spawns, the client when the message arrives).
## Must return the node without adding it: the spawner adds it under Map/World/Characters.
func _spawn_character(data: Variant) -> Node:
	var info: Dictionary = data
	var role: StringName = StringName(info["role"])
	var peer_id: int = int(info["peer_id"])
	var match_scene := MatchState.get_match() as Match
	var character: Character = match_scene.build_character(role, peer_id)
	if peer_id == multiplayer.get_unique_id():
		# My character: WASD or arrows, Space / Enter, I/O/P or , . / all work.
		var keyboard := LocalKeyboardInput.new()
		keyboard.action_set = "any"
		character.set_input(keyboard)
	else:
		# The other player's character: no input here, it follows the synced fields.
		character.set_input(CharacterInput.new())
	NetSync.prepare_character(character)
	return character


func _on_character_spawned(_character: Character) -> void:
	var match_scene := MatchState.get_match() as Match
	if match_scene == null or match_scene.characters.size() < Roles.ALL.size():
		return
	if multiplayer.is_server():
		_try_start()
	else:
		_rpc_client_characters_ready.rpc_id(1)


## Host: both characters exist on the client too.
@rpc("any_peer", "call_remote", "reliable")
func _rpc_client_characters_ready() -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != _client_id:
		return
	_client_characters_ready = true
	_try_start()


func _try_start() -> void:
	var match_scene := MatchState.get_match() as Match
	if match_scene == null or not _client_characters_ready:
		return
	if match_scene.characters.size() < Roles.ALL.size() or MatchState.phase != MatchTypes.Phase.IDLE:
		return
	match_scene.start_match()


func _reset_handshake() -> void:
	_host_match_ready = false
	_client_match_ready = false
	_client_characters_ready = false
	_spawned = false


func _set_status(text: String) -> void:
	status_changed.emit(text)
