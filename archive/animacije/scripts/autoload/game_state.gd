extends Node
## Global run state (autoload "GameState"). Owned by area A.
##
## Other systems READ these variables and LISTEN to Events. They do not write them.
## GameState listens to the "fact" signals on Events and emits the derived ones
## (alarm_changed, lockdown_started, game_won, game_lost, game_reset).

const MAX_ALARM: int = 3

var alarm_level: int = 0
var is_lockdown: bool = false
var collected_keys: Array[StringName] = []
var has_diamond: bool = false
var is_player_hidden: bool = false
var are_cameras_disabled: bool = false
var is_game_over: bool = false
## Total worth of the loot collected this run (dollars) and how many pieces.
var loot_value: int = 0
var loot_count: int = 0


func _ready() -> void:
	# Keep working while the tree is paused (pause menus, game-over screens).
	process_mode = Node.PROCESS_MODE_ALWAYS
	Events.player_hit.connect(_on_player_hit)
	Events.player_caught.connect(_on_player_caught)
	Events.player_reached_exit.connect(_on_player_reached_exit)
	Events.player_hidden.connect(_on_player_hidden)
	Events.player_unhidden.connect(_on_player_unhidden)
	Events.key_collected.connect(_on_key_collected)
	Events.diamond_stolen.connect(_on_diamond_stolen)
	Events.cameras_disabled.connect(_on_cameras_disabled)
	Events.loot_collected.connect(_on_loot_collected)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		restart_level()


func has_key(color: StringName) -> bool:
	return collected_keys.has(color)


## Raise the alarm by amount (clamped to MAX_ALARM). Starts the lockdown at max.
func raise_alarm(amount: int = 1) -> void:
	var new_level: int = clampi(alarm_level + amount, 0, MAX_ALARM)
	if new_level == alarm_level:
		return
	alarm_level = new_level
	Events.alarm_changed.emit(alarm_level)
	if alarm_level >= MAX_ALARM and not is_lockdown:
		is_lockdown = true
		Events.lockdown_started.emit()


## Clear all run state (new attempt). Does not reload the scene.
func reset() -> void:
	alarm_level = 0
	is_lockdown = false
	collected_keys.clear()
	has_diamond = false
	is_player_hidden = false
	are_cameras_disabled = false
	is_game_over = false
	loot_value = 0
	loot_count = 0
	Events.game_reset.emit()
	Events.alarm_changed.emit(alarm_level)


## Reset the state and reload the current scene. Bound to the "restart" action (R).
func restart_level() -> void:
	reset()
	get_tree().reload_current_scene()


func _on_player_hit(hit_position: Vector2, _source: Node) -> void:
	if is_game_over:
		return
	raise_alarm(1)
	# Every hit gives the player's position away to the inspector.
	Events.player_spotted.emit(hit_position)


func _on_player_caught() -> void:
	if is_game_over:
		return
	is_game_over = true
	Events.game_lost.emit(&"caught")


func _on_player_reached_exit() -> void:
	if is_game_over or not has_diamond:
		return
	is_game_over = true
	Events.game_won.emit()


func _on_player_hidden(_hide_spot: Node) -> void:
	is_player_hidden = true


func _on_player_unhidden() -> void:
	is_player_hidden = false


func _on_key_collected(color: StringName) -> void:
	if not collected_keys.has(color):
		collected_keys.append(color)


func _on_diamond_stolen() -> void:
	has_diamond = true


func _on_loot_collected(_kind: StringName, value: int) -> void:
	loot_value += value
	loot_count += 1


func _on_cameras_disabled() -> void:
	are_cameras_disabled = true
