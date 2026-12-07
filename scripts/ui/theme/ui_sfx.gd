class_name UiSfx
extends Node
## UI sounds: hover (a soft tick), confirm, back, error. Our own synthesized sounds
## (tools/generate_ui_assets.py, CC0). One node on the tree root (like the game's Sfx), made on the
## first play, kept across scenes, plays during a pause. Hover is the quietest; it is rate limited
## and muted for a moment after a screen opens (the first focus is not a "hover").

const NODE_NAME: StringName = &"UiSfx"
const SOUNDS: Dictionary = {
	&"hover": [preload("res://assets/audio/ui/hover.wav"), -22.0],
	&"confirm": [preload("res://assets/audio/ui/confirm.wav"), -12.0],
	&"back": [preload("res://assets/audio/ui/back.wav"), -14.0],
	&"error": [preload("res://assets/audio/ui/error.wav"), -12.0],
}
## The same sound again within this time is dropped (ms).
const MIN_GAP_MS: int = 60

static var _mute_until_msec: int = 0

var _players: Dictionary = {}
var _last_msec: Dictionary = {}


static func play(id: StringName) -> void:
	if Time.get_ticks_msec() < _mute_until_msec and id == &"hover":
		return
	var node := ensure()
	if node != null:
		node._play(id)


## No hover sounds for `seconds` (a screen opening gives its first button the focus).
static func mute_hover(seconds: float = 0.25) -> void:
	_mute_until_msec = Time.get_ticks_msec() + int(seconds * 1000.0)


static func ensure() -> UiSfx:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	var existing := tree.root.get_node_or_null(NodePath(String(NODE_NAME))) as UiSfx
	if existing != null:
		return existing
	var node := UiSfx.new()
	node.name = NODE_NAME
	node.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child.call_deferred(node)
	return node


func _play(id: StringName) -> void:
	if not SOUNDS.has(id) or not is_inside_tree():
		return  # the node is added deferred: the very first sound is skipped
	var now: int = Time.get_ticks_msec()
	if now - int(_last_msec.get(id, -100000)) < MIN_GAP_MS:
		return
	_last_msec[id] = now
	var player := _players.get(id) as AudioStreamPlayer
	if player == null:
		player = AudioStreamPlayer.new()
		player.stream = SOUNDS[id][0]
		player.volume_db = float(SOUNDS[id][1])
		add_child(player)
		_players[id] = player
	player.pitch_scale = randf_range(0.97, 1.03)
	player.play()
