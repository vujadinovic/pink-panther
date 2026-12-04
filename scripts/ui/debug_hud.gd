extends CanvasLayer
## Minimal debug HUD (owned by area D): detections (eye meter + text), keys,
## diamond, hidden state, win/lose message. It only reads GameState and listens
## to Events.

@onready var _status: Label = %Status
@onready var _message: Label = %Message


func _ready() -> void:
	Events.alarm_changed.connect(_refresh.unbind(1))
	Events.lockdown_started.connect(_refresh)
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
		"DETECTED %d/%d%s" % [GameState.detections, GameState.max_detections,
			"  LOCKDOWN!" if GameState.is_lockdown else ""],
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


func _on_game_won() -> void:
	_message.text = "ESCAPED WITH THE DIAMOND!\nPress R to restart"


func _on_game_lost(reason: StringName) -> void:
	var text: String = String(reason).to_upper()
	if reason == &"detected":
		text = "DETECTED %d TIMES" % GameState.max_detections
	_message.text = "%s!\nPress R to restart" % text
