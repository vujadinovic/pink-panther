extends Node
## Game sync (owner: NET-2): what has to travel between the two computers during a match.
##
## - Characters: every computer moves only its own character. A MultiplayerSynchronizer sends its
##   position (through NetInterpolator, for smooth movement), facing, speed and animation to the
##   other computer once per physics step (60 times a second), not once per rendered frame.
## - Match state: only the host decides (MatchState.is_authority). The host sends a snapshot of the
##   state to the client when something changes, and every 0.5 s for the timer.
## - Requests: when the client wants to change the match (an ability effect on the opponent), MatchState
##   gives the request to us and we send it to the host, which decides.
## - Abilities: when a player uses an ability, the other computer plays its visuals.
## RPCs live on this autoload so their node path is the same on both computers.

## Seconds between snapshots while nothing changes (keeps the client's timer in step).
const SNAPSHOT_INTERVAL: float = 0.5
## Least time between two character updates, as a share of one physics tick. The synced fields
## change only in the physics step (60 per second), so sending every rendered frame (144 Hz
## monitor, no vsync) only repeats them. Half a step: at any frame rate of 60 or more at least
## one frame per physics step sends (0.75 gave 100 / 165 Hz monitors only about 50 / 55 updates).
const SYNC_INTERVAL_TICKS: float = 0.5
## Name of the synchronizer added to every character.
const SYNC_NAME: String = "NetSync"
## Only ability scenes may be spawned through the network.
const WORLD_OBJECT_PREFIX: String = "res://scenes/abilities/"
## Character fields sent to the other computer. Position goes through NetInterpolator.
const SYNCED_PROPERTIES: Array[String] = [
	"NetInterpolator:net_position", ".:facing", ".:move_speed", ".:anim", ".:anim_phase",
]

var _active: bool = false
var _snapshot_wait: float = 0.0


func _ready() -> void:
	MatchState.snapshot_changed.connect(_send_snapshot)
	MatchState.request_forwarded.connect(_on_request_forwarded)


func _process(delta: float) -> void:
	if not _active or not Net.is_client_in_match():
		return
	_snapshot_wait -= delta
	if _snapshot_wait <= 0.0:
		_send_snapshot()


## Net calls this when both computers are connected and have their roles.
func begin_session() -> void:
	_active = true
	_snapshot_wait = 0.0
	MatchState.is_authority = multiplayer.is_server()
	# Each player sees only their own character's view (camera, fog, HUD); Tab is off.
	LocalView.allow_switch = false
	LocalView.set_view_role(Net.get_local_role())


## Net calls this when the session is over: back to local mode.
func end_session() -> void:
	_active = false
	MatchState.is_authority = true
	LocalView.allow_switch = true


## Net calls this for every spawned character, on both computers, before it enters the tree:
## adds the smoothing helper, the synchronizer and the ability hooks.
func prepare_character(character: Character) -> void:
	var interpolator := NetInterpolator.new()
	interpolator.name = "NetInterpolator"
	interpolator.net_position = character.position
	character.add_child(interpolator)

	var config := SceneReplicationConfig.new()
	for property: String in SYNCED_PROPERTIES:
		var path := NodePath(property)
		config.add_property(path)
		config.property_set_spawn(path, true)
		config.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	var synchronizer := MultiplayerSynchronizer.new()
	synchronizer.name = SYNC_NAME
	synchronizer.root_path = NodePath("..")
	synchronizer.replication_config = config
	synchronizer.replication_interval = SYNC_INTERVAL_TICKS / float(Engine.physics_ticks_per_second)
	character.add_child(synchronizer)

	var slots: AbilitySlots = character.get_abilities()
	if slots != null:
		slots.ability_activated.connect(_on_ability_activated.bind(character.role))
		slots.world_object_spawned.connect(_on_world_object_spawned.bind(character.role))


# --- Match state: host -> client ---------------------------------------------

func _send_snapshot() -> void:
	if not _active or not Net.is_client_in_match():
		return
	_snapshot_wait = SNAPSHOT_INTERVAL
	var client_id: int = Net.get_other_peer_id()
	# get_snapshot hides the secret exit from Clouseau.
	_rpc_apply_snapshot.rpc_id(client_id, MatchState.get_snapshot(Net.get_role_of_peer(client_id)))


@rpc("authority", "call_remote", "reliable")
func _rpc_apply_snapshot(snapshot: Dictionary) -> void:
	if MatchState.get_match() == null:
		return
	MatchState.apply_snapshot(snapshot)


# --- Requests: client -> host ------------------------------------------------

func _on_request_forwarded(method: StringName, args: Array) -> void:
	if not _active or multiplayer.is_server():
		return
	_rpc_forward.rpc_id(1, method, args)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_forward(method: StringName, args: Array) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != Net.get_other_peer_id():
		return
	# handle_forwarded_request only runs whitelisted methods.
	MatchState.handle_forwarded_request(method, args)


# --- Abilities: owner -> other computer --------------------------------------

func _on_ability_activated(slot: int, _ability_id: StringName, role: StringName) -> void:
	if _active:
		_rpc_play_remote.rpc(role, slot)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_play_remote(role: StringName, slot: int) -> void:
	var slots: AbilitySlots = _slots_from_sender(role)
	if slots != null:
		slots.play_remote(slot)


func _on_world_object_spawned(_slot: int, scene_path: String, world_position: Vector2, data: Dictionary, role: StringName) -> void:
	if _active:
		_rpc_spawn_world_object.rpc(role, scene_path, world_position, data)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_spawn_world_object(role: StringName, scene_path: String, world_position: Vector2, data: Dictionary) -> void:
	if not scene_path.begins_with(WORLD_OBJECT_PREFIX):
		return
	var slots: AbilitySlots = _slots_from_sender(role)
	if slots != null:
		slots.spawn_world_object_remote(scene_path, world_position, data)


## The ability slots of `role`, but only if the sender really controls that role.
func _slots_from_sender(role: StringName) -> AbilitySlots:
	if multiplayer.get_remote_sender_id() != Net.get_peer_id_for_role(role):
		return null
	var character: Character = Character.find(get_tree(), role)
	return character.get_abilities() if character != null else null
