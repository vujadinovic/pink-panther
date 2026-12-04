class_name Inspector
extends CharacterBody2D
## Inspector STUB (owned by area C). No AI yet: he just stands still.
##
## Interface already wired:
##  - listens to Events.player_spotted -> remembers last_known_player_position;
##  - speed tier grows with GameState.detections (current_speed()): tiers for
##    0, 1 and 2 detections. 3 detections end the run, so there is no tier for it;
##  - CatchArea touching the player -> Events.player_caught (GameState -> game_lost).
## Origin = feet. Collision layer "inspector", collides with "world".

@export_group("Speed")
## Chase speed with 0 detections (px/s). 220 = about 3.4 tiles per second.
@export var base_speed: float = 220.0
## Extra speed per detection (px/s): tier 1 and tier 2.
@export var speed_per_alarm_level: float = 48.0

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


## Speed of the current tier: base_speed, +1 step at 1 detection, +2 at 2.
func current_speed() -> float:
	var tier: int = clampi(GameState.detections, 0, GameState.max_detections - 1)
	return base_speed + speed_per_alarm_level * tier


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
