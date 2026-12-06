class_name SfxPlayer
extends Node
## Sound effects of the abilities and base actions. One player lives on the scene tree's root (like `MusicPlayer`),
## made by `SfxPlayer.ensure(tree)` when a match starts, and plays on every peer when the event happens there.
##
## It only LISTENS, so no ability script has to know about sound:
##  - effects on a player (`MatchState.effect_started` / `effect_ended`, the same on every peer):
##    Scissors, Lasso hit, Paint slip, Blackout on / off;
##  - objects made by abilities (they appear under the map's AbilityObjects on every peer):
##    paint puddle, Lasso throw, painted door (painting / stepping through);
##  - a cut Lasso (the projectile enters its CUT stage), Speed Up (the owner's `ability_activated`),
##    a roll / slide (the character's synced `anim`), the diamond being taken.
## The Panther being caught (`match_ended` with reason `caught`) plays a random sad sound (CAUGHT_VARIANTS).
## The end of a round plays the winner's victory jingle (`win_jingle_for`): a short one for a round, a long one for the
## round that wins the whole series. It waits for the end animation (`EndCutscene.banner_ready()`), so it starts with
## the end banner and does not cover the catch sound; the theme song is ducked while it plays (`MusicPlayer.duck`).
## The sound files are in `assets/audio/sfx/` (free Mixkit sound effects, see `assets/audio/sfx/README.txt`).

const NODE_NAME: String = "Sfx"
const DIR: String = "res://assets/audio/sfx/"
## id -> file and volume (dB). The music plays at about -9 dB and is much quieter than these files.
const SOUNDS: Dictionary = {
	&"scissors": {"file": "scissors.wav", "db": -6.0},
	&"scissors_cut_rope": {"file": "scissors_cut_rope.wav", "db": -6.0},
	&"paint_splat": {"file": "paint_splat.wav", "db": -6.0},
	&"slip": {"file": "slip.wav", "db": -6.0},
	&"door_paint": {"file": "door_paint.wav", "db": -8.0},
	&"door_step_through": {"file": "door_step_through.wav", "db": -8.0},
	&"speed_up": {"file": "speed_up.wav", "db": -7.0},
	&"lasso_throw": {"file": "lasso_throw.wav", "db": -6.0},
	&"lasso_hit": {"file": "lasso_hit.wav", "db": -5.0},
	&"lights_off": {"file": "lights_off.wav", "db": -5.0},
	&"lights_on": {"file": "lights_on.wav", "db": -8.0},
	&"roll": {"file": "roll.wav", "db": -13.0},
	&"diamond": {"file": "diamond.wav", "db": -6.0},
	&"caught": {"file": "caught.wav", "db": -6.0},
	&"caught_horn": {"file": "caught_horn.wav", "db": -6.0},
	&"caught_boing_horn": {"file": "caught_boing_horn.wav", "db": -6.0},
	&"panther_round_win": {"file": "panther_round_win.ogg", "db": -5.0},
	&"clouseau_round_win": {"file": "clouseau_round_win.ogg", "db": -5.0},
	&"panther_series_win": {"file": "panther_series_win.ogg", "db": -5.0},
	&"clouseau_series_win": {"file": "clouseau_series_win.ogg", "db": -5.0},
}
## The Panther being caught plays one of these at random (never the same one twice in a row).
const CAUGHT_VARIANTS: Array[StringName] = [&"caught", &"caught_horn", &"caught_boing_horn"]
## Quieter roll when it is the other player's (dB less).
const OTHER_PLAYER_ROLL_DB: float = -6.0
## At most this many sounds at once.
const MAX_AT_ONCE: int = 12

## The last sounds asked for (for tests).
var play_log: Array[StringName] = []

var _streams: Dictionary = {}
var _last_caught: StringName = &""
var _bound_match: Node = null
var _objects_root: Node = null
var _anims: Dictionary = {}
var _cut_lassos: Dictionary = {}
## The victory jingle waiting for the end banner (&"" = none).
var _pending_jingle: StringName = &""


## Make the player if there is none (safe to call for every match).
static func ensure(tree: SceneTree) -> void:
	if tree.root.get_node_or_null(NODE_NAME) != null:
		return
	var player := SfxPlayer.new()
	player.name = NODE_NAME
	tree.root.add_child.call_deferred(player)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	MatchState.effect_started.connect(_on_effect_started)
	MatchState.effect_ended.connect(_on_effect_ended)
	MatchState.diamond_holder_changed.connect(_on_diamond_holder_changed)
	MatchState.match_ended.connect(_on_match_ended)


## Play a sound by id (see SOUNDS). `extra_db` makes it quieter or louder.
func play(sound_id: StringName, extra_db: float = 0.0) -> void:
	var entry: Dictionary = SOUNDS.get(sound_id, {})
	if entry.is_empty():
		return
	play_log.append(sound_id)
	if play_log.size() > 64:
		play_log.pop_front()
	var stream: AudioStream = get_stream(sound_id)
	if stream == null or get_child_count() >= MAX_AT_ONCE:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = float(entry["db"]) + extra_db
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


## The loaded stream of a sound (null when the file is missing).
func get_stream(sound_id: StringName) -> AudioStream:
	if _streams.has(sound_id):
		return _streams[sound_id]
	var entry: Dictionary = SOUNDS.get(sound_id, {})
	var path: String = DIR + String(entry.get("file", ""))
	var stream: AudioStream = load(path) as AudioStream if ResourceLoader.exists(path) else null
	_streams[sound_id] = stream
	return stream


func _process(_delta: float) -> void:
	var current: Node = MatchState.get_match()
	if current != _bound_match:
		_bind_match(current)
	_poll_characters()
	_poll_lassos()
	if _pending_jingle != &"" and EndCutscene.banner_ready():
		var jingle: StringName = _pending_jingle
		_pending_jingle = &""
		play(jingle)
		var stream: AudioStream = get_stream(jingle)
		if stream != null:
			MusicPlayer.duck(get_tree(), stream.get_length())


func _bind_match(match_node: Node) -> void:
	if _objects_root != null and is_instance_valid(_objects_root) \
			and _objects_root.child_entered_tree.is_connected(_on_object_added):
		_objects_root.child_entered_tree.disconnect(_on_object_added)
	_bound_match = match_node
	_objects_root = null
	_anims.clear()
	_cut_lassos.clear()
	_pending_jingle = &""  # a new round opened before the last one's jingle could play
	var typed := match_node as Match
	if typed == null or typed.get_map() == null:
		return
	_objects_root = typed.get_map().get_ability_objects_root()
	if _objects_root != null:
		_objects_root.child_entered_tree.connect(_on_object_added)


# --- Effects on a player (the same events on every peer) ---------------------------------------

func _on_effect_started(role: StringName, effect_id: StringName, _duration: float, _params: Dictionary) -> void:
	if effect_id == ScissorsAbility.CUT_EFFECT and role == Roles.PANTHER:
		play(&"scissors")
	elif effect_id == LassoProjectile.EFFECT_ID and role == Roles.PANTHER:
		play(&"lasso_hit")
	elif effect_id == PaintSpillAbility.SLIP_EFFECT and role == Roles.CLOUSEAU:
		play(&"slip")
	elif effect_id == BlackoutAbility.EFFECT_ID and role == Roles.PANTHER:
		play(&"lights_off")  # the blackout is put on both players: sound it once


func _on_effect_ended(role: StringName, effect_id: StringName) -> void:
	if effect_id == BlackoutAbility.EFFECT_ID and role == Roles.PANTHER and MatchState.is_playing():
		play(&"lights_on")


func _on_match_ended(winner_role: StringName, reason: StringName) -> void:
	if reason == &"caught":
		play_caught()
	# Deferred: SeriesDirector records the round in its own match_ended handler, which runs after this one.
	_queue_win_jingle.call_deferred(winner_role, reason)


func _queue_win_jingle(winner_role: StringName, reason: StringName) -> void:
	if MatchState.phase == MatchTypes.Phase.ENDED:
		_pending_jingle = win_jingle_for(winner_role, reason)


## The victory jingle for the end of a round (&"" = none): the winner's series jingle when this round won the series
## (two round wins in a row), else the winner's round jingle (also for a single match without a series). Time up is a
## round won by Clouseau. A player leaving has no jingle. Call it after `MatchSeries.record_round()`.
static func win_jingle_for(winner_role: StringName, reason: StringName) -> StringName:
	if reason == MatchTypes.REASON_DISCONNECT:
		return &""
	if winner_role != Roles.PANTHER and winner_role != Roles.CLOUSEAU:
		return &""
	var series_won: bool = MatchSeries.active and not MatchSeries.aborted and MatchSeries.series_winner >= 0 \
			and MatchSeries.role_of_player(MatchSeries.series_winner) == winner_role
	return StringName("%s_%s_win" % [winner_role, "series" if series_won else "round"])


func _on_diamond_holder_changed(holder_role: StringName) -> void:
	if holder_role != &"":
		play(&"diamond")


# --- Objects made by abilities -----------------------------------------------------------------

func _on_object_added(node: Node) -> void:
	if node is PaintPuddle:
		play(&"paint_splat")
	elif node is LassoProjectile:
		play(&"lasso_throw")
	elif node is PaintedDoor:
		_on_door_added.call_deferred(node)  # its data (painting or exit) is set right after it enters


func _on_door_added(door: PaintedDoor) -> void:
	if is_instance_valid(door):
		# PaintedDoor has no public "is this the painting door" check: the first door of a use is the entrance (kind).
		play(&"door_paint" if door.get("_kind") == &"entrance" else &"door_step_through")


## A Lasso that the Scissors cut: the loop falls apart.
func _poll_lassos() -> void:
	if _objects_root == null or not is_instance_valid(_objects_root):
		return
	for child: Node in _objects_root.get_children():
		var lasso := child as LassoProjectile
		if lasso != null and lasso.stage == LassoProjectile.Stage.CUT and not _cut_lassos.has(lasso.get_instance_id()):
			_cut_lassos[lasso.get_instance_id()] = true
			play(&"scissors_cut_rope")


# --- Characters ----------------------------------------------------------------------------------

func _poll_characters() -> void:
	for node: Node in get_tree().get_nodes_in_group("characters"):
		var character := node as Character
		if character == null:
			continue
		if not character.has_meta(&"sfx_bound"):
			character.set_meta(&"sfx_bound", true)
			var slots: AbilitySlots = character.get_abilities()
			if slots != null:
				slots.ability_activated.connect(_on_ability_activated)
		var id: int = character.get_instance_id()
		var anim: StringName = character.anim
		if anim == _anims.get(id, &""):
			continue
		_anims[id] = anim
		if anim == &"roll" or anim == &"slide":
			play(&"roll", 0.0 if character.is_locally_controlled() else OTHER_PLAYER_ROLL_DB)


func _on_ability_activated(_slot: int, ability_id: StringName) -> void:
	if ability_id == &"speed_up":
		play(&"speed_up")


## A random "caught" sound, never the one that played last.
func play_caught() -> void:
	var options: Array = CAUGHT_VARIANTS.filter(func(id: StringName) -> bool: return id != _last_caught)
	_last_caught = options[randi() % options.size()] as StringName
	play(_last_caught)
