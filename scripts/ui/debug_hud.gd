extends CanvasLayer
## Minimal debug HUD (owned by area D): alarm level, keys, diamond, hidden state,
## win/lose message. It only reads GameState and listens to Events.

@onready var _status: Label = %Status
@onready var _message: Label = %Message


func _ready() -> void:
	Events.alarm_changed.connect(_refresh.unbind(1))
	Events.lockdown_started.connect(_refresh)
	Events.key_collected.connect(_refresh.unbind(1))
	Events.diamond_stolen.connect(_refresh)
	Events.loot_collected.connect(_refresh.unbind(2))
	Events.player_hidden.connect(_refresh.unbind(1))
	Events.player_unhidden.connect(_refresh)
	Events.cameras_disabled.connect(_refresh)
	Events.game_reset.connect(_on_game_reset)
	Events.game_won.connect(_on_game_won)
	Events.game_lost.connect(_on_game_lost)
	_message.text = ""
	_refresh()


func _refresh() -> void:
	var meter: String = ""
	for i in GameState.MAX_ALARM:
		meter += "#" if i < GameState.alarm_level else "-"
	var keys: String = "none"
	if not GameState.collected_keys.is_empty():
		keys = " ".join(PackedStringArray(GameState.collected_keys))
	var lines: PackedStringArray = [
		"ALARM [%s] %d/%d%s" % [meter, GameState.alarm_level, GameState.MAX_ALARM,
			"  LOCKDOWN!" if GameState.is_lockdown else ""],
		"KEYS: %s" % keys,
		"DIAMOND: %s" % ("yes" if GameState.has_diamond else "no"),
		"LOOT: $%d (%d)" % [GameState.loot_value, GameState.loot_count],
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
	_message.text = "ESCAPED WITH THE DIAMOND!\nLOOT: $%d\nPress R to restart" % GameState.loot_value


func _on_game_lost(reason: StringName) -> void:
	_message.text = "%s!\nPress R to restart" % String(reason).to_upper()
