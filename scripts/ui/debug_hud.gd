extends CanvasLayer
## Minimal debug HUD (owned by area D): detections (eye meter + text), keys,
## diamond, hidden state, win/lose message. It only reads GameState and listens
## to Events.

@onready var _status: Label = %Status
@onready var _message: Label = %Message
@onready var _time: Label = %Time


func _ready() -> void:
	Events.alarm_changed.connect(_refresh.unbind(1))
	Events.lockdown_started.connect(_refresh)
	Events.paint_changed.connect(_refresh.unbind(1))
	Events.gem_collected.connect(_refresh)
	Events.player_blended.connect(_refresh)
	Events.player_unblended.connect(_refresh)
	Events.key_collected.connect(_refresh.unbind(1))
	Events.diamond_stolen.connect(_refresh)
	Events.player_hidden.connect(_refresh.unbind(1))
	Events.player_unhidden.connect(_refresh)
	Events.cameras_disabled.connect(_refresh)
	Events.game_reset.connect(_on_game_reset)
	Events.game_won.connect(_on_game_won)
	Events.game_lost.connect(_on_game_lost)
	_message.text = ""
	_refresh()


func _refresh() -> void:
	var keys: String = "none"
	if not GameState.collected_keys.is_empty():
		keys = " ".join(PackedStringArray(GameState.collected_keys))
	var lines: PackedStringArray = [
		"DETECTED %d/%d%s" % [GameState.detections, GameState.MAX_DETECTIONS,
			"  LOCKDOWN: EVERYONE HUNTS YOU" if GameState.is_lockdown else ""],
		"PAINT %d   GEMS %d" % [GameState.paint, GameState.gems],
		"KEYS: %s" % keys,
		"DIAMOND: %s" % ("yes" if GameState.has_diamond else "no"),
	]
	if GameState.is_player_hidden:
		lines.append("HIDDEN")
	if GameState.are_cameras_disabled:
		lines.append("CAMERAS OFF")
	_status.text = "\n".join(lines)


func _on_game_reset() -> void:
	_message.text = ""
	_refresh()


func _process(_delta: float) -> void:
	var seconds: int = floori(GameState.level_time)
	_time.text = "%d:%02d" % [floori(GameState.level_time / 60.0), seconds % 60]


func _on_game_won() -> void:
	var stats: Dictionary = GameState.get_level_stats()
	# TODO(D): 1-3 stars from time, detections and gems (level_finished).
	_message.text = "ESCAPED WITH THE DIAMOND!\n%.0f s, %d detections, %d gems\nPress R to restart" % [
		stats["time"], stats["detections"], stats["gems"]]


func _on_game_lost(reason: StringName) -> void:
	var text: String = String(reason).to_upper()
	_message.text = "%s!\nPress R to restart" % text
