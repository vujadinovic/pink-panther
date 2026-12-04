class_name Inspector
extends CharacterBody2D
## Inspector Clouseau STUB (owned by area C). No AI yet.
##
## Contract (core mechanics):
##  - In groups "inspector" and "clouseau". Origin = feet. Collision layer
##    "inspector", collides with "world".
##  - DORMANT until the first detection. Then is_active is true, he emits
##    Events.clouseau_activated and walks to the player at current_speed():
##    one speed per detection count (speed_tiers), each clearly faster.
##  - At the third detection (Events.lockdown_started) the guards hunt too.
##  - When he sees the player: Events.clouseau_sees_player(position) every
##    sighting; when he loses them: Events.clouseau_lost_player. Guards within
##    their radius chase while he keeps line of sight.
##  - A blended player (painted wall) is hidden, unless he SAW them blend.
##  - on_noise(position): a paint ball landed near him. slip(seconds): he stepped
##    on a paint puddle and is stunned.
##  - CatchArea touching the player -> Events.player_caught (GameState -> game_lost).

@export_group("Speed")
## Walking speed (px/s) for 0, 1, 2 and 3 detections. He sleeps at 0, so the first
## entry is only used if a level wakes him up early. Defaults: 3.4, 4.5 and
## 5.6 tiles/s; the player walks 380 px/s (5.9 tiles/s).
@export var speed_tiers: Array[float] = [220.0, 220.0, 290.0, 360.0]

## True once the first detection woke him up.
var is_active: bool = false
## Where the player was last seen / detected. Valid if has_lead is true.
var last_known_player_position: Vector2 = Vector2.ZERO
var has_lead: bool = false
## Seconds left of a slip stun.
var stun_left: float = 0.0

@onready var _catch_area: Area2D = $CatchArea


func _ready() -> void:
	Events.player_spotted.connect(_on_player_spotted)
	Events.detections_changed.connect(_on_detections_changed)
	Events.noise_made.connect(_on_noise_made)
	_catch_area.body_entered.connect(_on_catch_area_body_entered)
	if GameState.detections > 0:
		activate()


func _physics_process(delta: float) -> void:
	stun_left = maxf(stun_left - delta, 0.0)
	# TODO(C): real AI: dormant -> walk to last_known_player_position at
	# current_speed(), line of sight, clouseau_sees_player / clouseau_lost_player.
	velocity = Vector2.ZERO
	move_and_slide()


## The speed tier of the current detection count.
func current_speed() -> float:
	if speed_tiers.is_empty():
		return 0.0
	return speed_tiers[clampi(GameState.detections, 0, speed_tiers.size() - 1)]


## Wake up (first detection). Safe to call more than once.
func activate() -> void:
	if is_active:
		return
	is_active = true
	Events.clouseau_activated.emit()


## A noise (paint ball) at world position. STUB: just remembers it.
## TODO(C): go and look if he is not chasing the player.
func on_noise(noise_position: Vector2) -> void:
	if not has_lead:
		last_known_player_position = noise_position


## Stepped on a paint puddle: stunned for `seconds`. TODO(C): slip animation.
func slip(seconds: float) -> void:
	stun_left = maxf(stun_left, seconds)


func is_stunned() -> bool:
	return stun_left > 0.0


func _on_detections_changed(count: int) -> void:
	if count > 0:
		activate()


func _on_noise_made(noise_position: Vector2, radius: float) -> void:
	if global_position.distance_to(noise_position) <= radius:
		on_noise(noise_position)


func _on_player_spotted(spotted_position: Vector2) -> void:
	last_known_player_position = spotted_position
	has_lead = true


func _on_catch_area_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	# TODO(C): a blended player he saw blend can be caught; a hidden one he did not see cannot.
	if GameState.is_player_hidden:
		return
	Events.player_caught.emit()
