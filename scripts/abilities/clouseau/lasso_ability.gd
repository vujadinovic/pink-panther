class_name LassoAbility
extends Ability
## Clouseau's Lasso ability. It only starts the throw: the world object `lasso_projectile.tscn` plays the
## animation on every peer and the authority judges the hit (see ClouseauThrow).

## Range of the throw (tiles).
@export var range_tiles: float = 8.0
## Seconds the rope pulls the Panther toward Clouseau.
@export var hold_time: float = 1.2
## Speed of the pulled Panther as a part of his own (0.35 x 380 px/s = about 2 tiles/s, so about
## 2.5 tiles in 1.2 s).
@export_range(0.1, 1.0) var pull_mult: float = 0.35
## The pull stops this close to Clouseau (tiles), outside his catch reach: the lasso alone never catches.
@export var stop_tiles: float = 1.5

func _init() -> void:
	ability_id = &"lasso"
	display_name = "Lasso"
	description = "Throw a lasso 8 tiles ahead. A hit Panther is pulled toward Clouseau for 1.2 s (about 2.5 tiles) and cannot use abilities; Clouseau stands still and hauls. The Panther's Scissors cut it (0.5 s before or after the hit)."
	cooldown = 10.0
	hud_color = Color("d9b878")


func _activate() -> void:
	# The throw goes where he looks (the last move direction).
	spawn_world_object("res://scenes/abilities/clouseau/lasso_projectile.tscn", character.global_position, {
		"dir": character.facing,
		"range": range_tiles * Character.TILE,
		"hold_time": hold_time, "pull_mult": pull_mult, "stop": stop_tiles * Character.TILE,
	})
