class_name HazardArea
extends Area2D
## Reusable "hurts the player" zone for traps (owned by area B).
##
## Put it inside a trap scene, give it a CollisionShape2D, and switch `active`
## from the trap script. While active, every physics frame it checks the
## overlapping player and, if player.is_hittable(), emits Events.player_hit and
## then Events.player_detected (one detection).
## Checking every frame (not only on body_entered) means a player who rolls INTO
## a beam with i-frames still gets hit if they stay in it after the i-frames end.
## The player's post-hit grace time stops it from hitting every frame.

## Emitted (locally) when this hazard hits the player, e.g. for a projectile to despawn.
signal hit_player(player: Node2D)

const LAYER_HAZARDS: int = 1 << 3
const LAYER_PLAYER: int = 1 << 1

## Only deals hits while true. The trap script toggles this.
@export var active: bool = true
## Reported as the `source` of Events.player_hit. Defaults to the trap scene root.
@export var source: Node


func _ready() -> void:
	collision_layer = LAYER_HAZARDS
	collision_mask = LAYER_PLAYER
	monitorable = false
	if source == null:
		source = owner if owner != null else self


func _physics_process(_delta: float) -> void:
	if not active:
		return
	for body: Node2D in get_overlapping_bodies():
		if body.is_in_group("player") and body.has_method("is_hittable") and body.call("is_hittable"):
			Events.player_hit.emit(body.global_position, source)
			# One hit = one detection (the hit grace time stops repeats).
			Events.player_detected.emit(source, body.global_position)
			hit_player.emit(body)
