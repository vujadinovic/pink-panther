extends Node
## Global run state (autoload "GameState"). Owned by area A.
##
## Other systems READ these variables and LISTEN to Events. They do not write them.
## GameState listens to the "fact" signals on Events and emits the derived ones
## (alarm_changed, detections_changed, lockdown_started, game_won, game_lost, game_reset).
##
## DETECTIONS ARE LIVES. Every hit (laser, pulse, camera) is one detection.
## Reaching max_detections (3) = lockdown and game_lost(&"detected").
## An extra life pickup (Events.extra_life_collected) takes one detection away.
## `detections` and `alarm_level` are the same counter (alarm_level is the old name).

## Detections that lose the run.
const MAX_DETECTIONS: int = 3
## Old name of MAX_DETECTIONS, kept for existing code.
const MAX_ALARM: int = MAX_DETECTIONS

## Detections that lose the run (read-only for other areas; defaults to MAX_DETECTIONS).
@export var max_detections: int = MAX_DETECTIONS

## Detections so far, 0 .. max_detections. Same value as `detections`.
var alarm_level: int = 0
## Detections so far (the lives counter). Read-only alias of alarm_level.
var detections: int:
	get:
		return alarm_level
var is_lockdown: bool = false
var collected_keys: Array[StringName] = []
var has_diamond: bool = false
var is_player_hidden: bool = false
var are_cameras_disabled: bool = false
var is_game_over: bool = false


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
	Events.extra_life_collected.connect(_on_extra_life_collected)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		restart_level()


func has_key(color: StringName) -> bool:
	return collected_keys.has(color)


## Detections left before the run is lost.
func lives_left() -> int:
	return maxi(max_detections - alarm_level, 0)


## Add `amount` detections (clamped to max_detections). At the max: lockdown,
## then game_lost(&"detected").
func raise_alarm(amount: int = 1) -> void:
	_set_detections(alarm_level + amount)


## Take `amount` detections away (an extra life). Never below 0; does nothing
## once the run is over.
func remove_detections(amount: int = 1) -> void:
	if is_game_over:
		return
	_set_detections(alarm_level - amount)


func _set_detections(value: int) -> void:
	var new_level: int = clampi(value, 0, max_detections)
	if new_level == alarm_level:
		return
	alarm_level = new_level
	Events.alarm_changed.emit(alarm_level)
	Events.detections_changed.emit(alarm_level)
	if alarm_level >= max_detections and not is_lockdown:
		is_lockdown = true
		Events.lockdown_started.emit()
		if not is_game_over:
			is_game_over = true
			Events.game_lost.emit(&"detected")


## Clear all run state (new attempt). Does not reload the scene.
func reset() -> void:
	alarm_level = 0
	is_lockdown = false
	collected_keys.clear()
	has_diamond = false
	is_player_hidden = false
	are_cameras_disabled = false
	is_game_over = false
	Events.game_reset.emit()
	Events.alarm_changed.emit(alarm_level)
	Events.detections_changed.emit(alarm_level)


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


func _on_cameras_disabled() -> void:
	are_cameras_disabled = true


func _on_extra_life_collected() -> void:
	remove_detections(1)
