class_name Inspector
extends CharacterBody2D
## Inspector STUB (owned by area C). No AI yet: he just stands still.
##
## Interface already wired:
##  - listens to Events.player_spotted -> remembers last_known_player_position;
##  - speed grows with GameState.alarm_level (current_speed());
##  - CatchArea touching the player -> Events.player_caught (GameState -> game_lost).
## Origin = feet. Collision layer "inspector", collides with "world".

@export_group("Speed")
## Chase speed at alarm level 0 (px/s).
@export var base_speed: float = 55.0
## Extra speed per alarm level (px/s).
@export var speed_per_alarm_level: float = 12.0

## Where the player was last seen / hit. Valid if has_lead is true.
var last_known_player_position: Vector2 = Vector2.ZERO
var has_lead: bool = false

@onready var _catch_area: Area2D = $CatchArea


func _ready() -> void:
	Events.player_spotted.connect(_on_player_spotted)
	_catch_area.body_entered.connect(_on_catch_area_body_entered)


func _physics_process(_delta: float) -> void:
	# TODO(C): real chase / patrol AI. Use current_speed() and last_known_player_position.
	velocity = Vector2.ZERO
	move_and_slide()


func current_speed() -> float:
	return base_speed + speed_per_alarm_level * GameState.alarm_level


func _on_player_spotted(spotted_position: Vector2) -> void:
	last_known_player_position = spotted_position
	has_lead = true


func _on_catch_area_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	# TODO(C): decide if a hidden player can be caught (e.g. he saw them hide).
	if GameState.is_player_hidden:
		return
	Events.player_caught.emit()
