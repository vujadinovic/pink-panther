class_name MusicPlayer
extends AudioStreamPlayer
## The Pink Panther theme, quiet and in the background for as long as a match is on. One player lives on the scene
## tree's root, so the music keeps going across the rounds of a series (every round is a new match scene) instead of
## restarting. `Match` calls `MusicPlayer.ensure(tree)` when it starts; when no match exists any more (the player went
## back to the menu) the music fades out by itself.
##
## The file is a seamless loop (`tools/make_theme_loop.sh` cross-fades the end of the song into its beginning, so there
## is no audible end or restart) and `loop` is on, so it never stops by itself.

const STREAM_PATH: String = "res://assets/audio/pink_panther_theme_loop.ogg"
const NODE_NAME: String = "Music"
## Quiet background level (dB). The file itself is not loud (about -23 dB mean).
const VOLUME_DB: float = -9.0
const SILENT_DB: float = -60.0
## Seconds without a match before the music fades out, and the length of the fade-in / fade-out.
const GRACE_TIME: float = 2.5
const FADE_TIME: float = 1.5
## Level (dB) while a victory jingle plays over it (`duck`), and how fast it goes down and back up (seconds).
const DUCK_DB: float = -24.0
const DUCK_FADE_TIME: float = 0.25

var _no_match_time: float = 0.0
var _fading_out: bool = false
var _duck_left: float = 0.0


## Start the music if it is not playing yet (safe to call for every match).
static func ensure(tree: SceneTree) -> void:
	var existing: MusicPlayer = tree.root.get_node_or_null(NODE_NAME) as MusicPlayer
	if existing != null:
		existing.resume()
		return
	var loop_stream := load(STREAM_PATH) as AudioStreamOggVorbis
	if loop_stream == null:
		return
	loop_stream.loop = true
	var player := MusicPlayer.new()
	player.name = NODE_NAME
	player.stream = loop_stream
	player.volume_db = SILENT_DB
	tree.root.add_child.call_deferred(player)
	player.ready.connect(player.resume, CONNECT_ONE_SHOT)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## Make the music quieter for `seconds` (a victory jingle plays over it), then bring it back.
static func duck(tree: SceneTree, seconds: float) -> void:
	var existing: MusicPlayer = tree.root.get_node_or_null(NODE_NAME) as MusicPlayer
	if existing != null:
		existing._duck_left = maxf(existing._duck_left, seconds)


## Play (from the start when stopped) and fade in.
func resume() -> void:
	_no_match_time = 0.0
	_fading_out = false
	if not playing:
		volume_db = SILENT_DB
		play()


func _process(delta: float) -> void:
	if not playing:
		return
	if MatchState.get_match() == null:
		_no_match_time += delta
	else:
		_no_match_time = 0.0
		_fading_out = false
	if _no_match_time > GRACE_TIME:
		_fading_out = true
	_duck_left = maxf(_duck_left - delta, 0.0)
	var ducked: bool = _duck_left > 0.0
	var target: float = SILENT_DB if _fading_out else (DUCK_DB if ducked else VOLUME_DB)
	var rate: float = (VOLUME_DB - SILENT_DB) / FADE_TIME
	if not _fading_out and volume_db >= DUCK_DB - 0.5:
		rate = (VOLUME_DB - DUCK_DB) / DUCK_FADE_TIME  # ducking and coming back are quick
	volume_db = move_toward(volume_db, target, delta * rate)
	if _fading_out and volume_db <= SILENT_DB + 0.1:
		stop()
