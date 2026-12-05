class_name LassoAbility
extends Ability
## Clouseau's Lasso ability. It only starts the throw: the world object `lasso_projectile.tscn` plays the
## animation on every peer and the authority judges the hit (see ClouseauThrow).

## Range of the throw (tiles).
@export var range_tiles: float = 8.0
## The held Panther cannot get farther than this from Clouseau (tiles).
@export var leash_tiles: float = 10.0
## Seconds the rope holds.
@export var hold_time: float = 2.0
## Speed multiplier of the held Panther (0.9 = 10% slower).
@export_range(0.1, 1.0) var slow_mult: float = 0.9
## When the rope lets go it pulls the Panther this far toward Clouseau (tiles).
@export var pull_tiles: float = 1.0

func _init() -> void:
	ability_id = &"lasso"
	display_name = "Lasso"
	description = "Throw a lasso 8 tiles ahead. It holds the Panther for 2 s: 10% slower, not farther than 10 tiles from Clouseau. Then it pulls him 1 tile closer."
	cooldown = 20.0
	hud_color = Color("d9b878")


func _activate() -> void:
	# The throw goes where he looks (the last move direction).
	spawn_world_object("res://scenes/abilities/clouseau/lasso_projectile.tscn", character.global_position, {
		"dir": character.facing,
		"range": range_tiles * Character.TILE, "leash": leash_tiles * Character.TILE,
		"hold_time": hold_time, "slow_mult": slow_mult, "pull": pull_tiles * Character.TILE,
	})
