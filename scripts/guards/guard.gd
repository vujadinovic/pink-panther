class_name Guard
extends CharacterBody2D
## Guard STUB (owned by area C). No AI yet: he stands still.
##
## Contract (core mechanics):
##  - In group "guards". Origin = feet. Collision layer "guards", collides with "world".
##  - Seeing the player (vision cone, walls block it) = one detection: emit
##    Events.player_detected(self, player_position), with a cooldown so one
##    sighting counts once. A hidden player (player.is_hidden()) is not seen,
##    unless this guard SAW them blend into the wall.
##  - While Clouseau sees the player (Events.clouseau_sees_player), a guard within
##    join_chase_radius of the player chases too; on clouseau_lost_player he stops.
##  - LOCKDOWN (third detection, Events.lockdown_started / GameState.is_lockdown):
##    EVERY guard knows where the player is (read the "player" group) and chases
##    them until the run ends. is_hunting is true then.
##  - on_noise(position): a paint ball landed within its radius -> investigate.
##    slip(seconds): stepped on a paint puddle -> stunned.
##  - CatchArea touching the player -> Events.player_caught (GameState -> game_lost).

@export_group("Senses")
## How far he sees (px). 384 = 6 tiles.
@export var vision_range: float = 384.0
## Full opening angle of his view (degrees).
@export var vision_angle: float = 70.0
## He joins Clouseau's chase if the player is closer than this (px). 640 = 10 tiles.
@export var join_chase_radius: float = 640.0

@export_group("Speed")
## Patrol speed (px/s). 160 = 2.5 tiles/s.
@export var walk_speed: float = 160.0
## Chase speed (px/s). 300 = ~4.7 tiles/s (the player walks 380).
@export var chase_speed: float = 300.0

## Where he was last told to look (noise, Clouseau's sighting).
var target_position: Vector2 = Vector2.ZERO
var has_target: bool = false
## Seconds left of a slip stun.
var stun_left: float = 0.0
## True during the lockdown: he always knows where the player is.
var is_hunting: bool = false

@onready var _catch_area: Area2D = $CatchArea


func _ready() -> void:
	Events.noise_made.connect(_on_noise_made)
	Events.lockdown_started.connect(_on_lockdown_started)
	is_hunting = GameState.is_lockdown
	_catch_area.body_entered.connect(_on_catch_area_body_entered)


func _physics_process(delta: float) -> void:
	stun_left = maxf(stun_left - delta, 0.0)
	# TODO(C): patrol, vision cone -> Events.player_detected, join Clouseau's chase,
	# and while is_hunting: chase the player's position at chase_speed.
	velocity = Vector2.ZERO
	move_and_slide()


## A noise (paint ball) at world position. STUB: remembers it.
func on_noise(noise_position: Vector2) -> void:
	target_position = noise_position
	has_target = true


## Stepped on a paint puddle: stunned for `seconds`.
func slip(seconds: float) -> void:
	stun_left = maxf(stun_left, seconds)


func is_stunned() -> bool:
	return stun_left > 0.0


func _on_lockdown_started() -> void:
	is_hunting = true


func _on_noise_made(noise_position: Vector2, radius: float) -> void:
	if global_position.distance_to(noise_position) <= radius:
		on_noise(noise_position)


func _on_catch_area_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	# TODO(C): a blended player he saw blend can be caught.
	if GameState.is_player_hidden:
		return
	Events.player_caught.emit()
