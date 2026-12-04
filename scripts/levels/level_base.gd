class_name LevelBase
extends Node2D
## Base script of the first-level prototypes: Esc to the level select, level HUD
## text, and the "lockdown restarts the attempt" tutorial rule.
## R (restart) is handled by GameState.

const LEVEL_SELECT_PATH: String = "res://scenes/ui/level_select.tscn"

@export var level_title: String = "Prototype"
## One short line shown at the top of the screen.
@export var objective: String = "E: steal the diamond, then reach the exit"
## Shown instead of `objective` after the theft.
@export var escape_objective: String = "Reach the exit!"

@export_group("Rules")
## These prototypes have no inspector (except level 5), so a full alarm
## restarts the attempt to give the cameras and lasers some bite.
@export var restart_on_lockdown: bool = true
## How long the "LOCKDOWN" message stays before the restart.
@export_range(0.5, 10.0, 0.1, "suffix:s") var lockdown_restart_delay: float = 2.0

@onready var hud: LevelHud = $LevelHud


func _ready() -> void:
	hud.set_title(level_title)
	hud.set_objective(objective)
	Events.diamond_stolen.connect(_on_diamond_stolen)
	Events.lockdown_started.connect(_on_lockdown_started)
	Events.game_won.connect(_on_game_won)
	Events.game_lost.connect(_on_game_lost)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		open_level_select()


func open_level_select() -> void:
	GameState.reset()
	get_tree().change_scene_to_file(LEVEL_SELECT_PATH)


## Override in a level to change the rules after the theft (call super()).
func _on_diamond_stolen() -> void:
	hud.set_objective(escape_objective)


func _on_lockdown_started() -> void:
	if not restart_on_lockdown:
		return
	hud.show_banner("LOCKDOWN!  Restarting...")
	# A child timer: it dies with the level if the player leaves or presses R.
	var timer := Timer.new()
	timer.one_shot = true
	add_child(timer)
	timer.timeout.connect(_on_lockdown_timeout)
	timer.start(lockdown_restart_delay)


func _on_lockdown_timeout() -> void:
	if not GameState.is_game_over:
		GameState.restart_level()


func _on_game_won() -> void:
	hud.show_banner("R: play again    Esc: level select")


func _on_game_lost(_reason: StringName) -> void:
	hud.show_banner("R: retry    Esc: level select")
