extends Node
## Global run state (autoload "GameState"). FROZEN shared file: see CLAUDE.md
## "Shared autoloads are frozen" before you change anything here.
##
## Other systems READ these variables and LISTEN to Events. They change them only
## through the fact signals on Events or the helpers below (add_*/remove_*/use_*).
## GameState emits the derived signals (detections_changed, paint_changed,
## game_won, game_lost, game_reset, level_finished, ...).
##
## DETECTIONS: 0 .. MAX_DETECTIONS (3). A camera spotting the player, a laser /
## signal hitting them or a guard seeing them is one detection
## (Events.player_detected). The first wakes Clouseau up, and every one makes
## him clearly faster. The THIRD is final: LOCKDOWN (Events.lockdown_started,
## is_lockdown). From then on every guard knows where the player is and chases
## them, until the run ends. Detections NEVER lose the game by themselves: only
## a guard or Clouseau touching the player does (player_caught -> game_lost).

## Detections that start the lockdown (the final stage). The count stops here.
const MAX_DETECTIONS: int = 3
## Old name of MAX_DETECTIONS.
const MAX_ALARM: int = MAX_DETECTIONS

## Paint the player starts each run with (one shared resource for F and Q).
@export var start_paint: int = 3

## Detections in this run, 0 .. MAX_DETECTIONS.
var detections: int = 0
## Paint the player has now.
var paint: int = 0
## Small optional gems collected in this run (for the star rating).
var gems: int = 0
## Seconds since the run started. Stops when the run ends or the tree is paused.
var level_time: float = 0.0
var collected_keys: Array[StringName] = []
var has_diamond: bool = false
var is_player_hidden: bool = false
var are_cameras_disabled: bool = false
var is_game_over: bool = false
## True from the third detection to the end of the run: every guard hunts the
## player. An extra life lowers the count, but the lockdown stays.
var is_lockdown: bool = false

## DEPRECATED: old name of `detections`.
var alarm_level: int:
	get:
		return detections


func _ready() -> void:
	# Keep working while the tree is paused (pause menus, game-over screens).
	process_mode = Node.PROCESS_MODE_ALWAYS
	paint = start_paint
	Events.player_detected.connect(_on_player_detected)
	Events.player_caught.connect(_on_player_caught)
	Events.player_reached_exit.connect(_on_player_reached_exit)
	Events.player_hidden.connect(_on_player_hidden)
	Events.player_unhidden.connect(_on_player_unhidden)
	Events.player_blended.connect(_on_player_hidden.bind(null))
	Events.player_unblended.connect(_on_player_unhidden)
	Events.key_collected.connect(_on_key_collected)
	Events.diamond_stolen.connect(_on_diamond_stolen)
	Events.cameras_disabled.connect(_on_cameras_disabled)
	Events.extra_life_collected.connect(_on_extra_life_collected)
	Events.gem_collected.connect(_on_gem_collected)


func _process(delta: float) -> void:
	if not is_game_over and not get_tree().paused:
		level_time += delta


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		restart_level()


func has_key(color: StringName) -> bool:
	return collected_keys.has(color)


# --- Detections -------------------------------------------------------------

## Add detections. Prefer emitting Events.player_detected (it also reveals the
## position); this is for level scripts and tests.
func add_detections(amount: int = 1) -> void:
	_set_detections(detections + amount)


## Take detections away (extra life). Never below 0. Nothing after the run ends.
## It does not end a lockdown.
func remove_detections(amount: int = 1) -> void:
	if is_game_over:
		return
	_set_detections(detections - amount)


## DEPRECATED: old name of add_detections().
func raise_alarm(amount: int = 1) -> void:
	add_detections(amount)


## Detections left before the lockdown.
func detections_left() -> int:
	return maxi(MAX_DETECTIONS - detections, 0)


func _set_detections(value: int) -> void:
	var new_count: int = clampi(value, 0, MAX_DETECTIONS)
	if new_count == detections:
		return
	detections = new_count
	Events.detections_changed.emit(detections)
	Events.alarm_changed.emit(detections)
	if detections >= MAX_DETECTIONS and not is_lockdown:
		is_lockdown = true
		Events.lockdown_started.emit()


# --- Paint ------------------------------------------------------------------

## Add paint (a paint can). Emits paint_changed.
func add_paint(amount: int = 1) -> void:
	_set_paint(paint + amount)


## Spend paint for a wall, a lens or a ball. Returns false (and spends nothing)
## if there is not enough.
func use_paint(amount: int = 1) -> bool:
	if paint < amount or is_game_over:
		return false
	_set_paint(paint - amount)
	return true


func _set_paint(value: int) -> void:
	var new_amount: int = maxi(value, 0)
	if new_amount == paint:
		return
	paint = new_amount
	Events.paint_changed.emit(paint)


# --- Run --------------------------------------------------------------------

## What the end-of-level rating is made from. Keys: "time" (s), "detections",
## "gems", "paint", "won". Stars are given by the level / UI (area D), which knows
## its par time and gem count.
func get_level_stats() -> Dictionary:
	return {
		"time": level_time,
		"detections": detections,
		"gems": gems,
		"paint": paint,
		"won": has_diamond and is_game_over,
	}


## Clear all run state (new attempt). Does not reload the scene.
func reset() -> void:
	detections = 0
	paint = start_paint
	gems = 0
	level_time = 0.0
	is_lockdown = false
	collected_keys.clear()
	has_diamond = false
	is_player_hidden = false
	are_cameras_disabled = false
	is_game_over = false
	Events.game_reset.emit()
	Events.detections_changed.emit(detections)
	Events.alarm_changed.emit(detections)
	Events.paint_changed.emit(paint)


## Reset the state and reload the current scene. Bound to the "restart" action (R).
func restart_level() -> void:
	reset()
	get_tree().reload_current_scene()


# --- Fact signal handlers ---------------------------------------------------

func _on_player_detected(_source: Node, detected_position: Vector2) -> void:
	if is_game_over:
		return
	add_detections(1)
	# Every detection gives the player's position away.
	Events.player_spotted.emit(detected_position)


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
	Events.level_finished.emit(get_level_stats())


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


func _on_gem_collected() -> void:
	if not is_game_over:
		gems += 1
