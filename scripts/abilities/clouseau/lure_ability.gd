class_name LureAbility
extends Ability
## Clouseau's Fake diamond ability. It only starts the throw: the world object `lure_projectile.tscn` plays the
## animation on every peer and the authority judges the hit (see ClouseauThrow).

## Range of the glint (tiles).
@export var range_tiles: float = 6.0
## Seconds the Panther walks toward Clouseau (and Clouseau stands still).
@export var charm_time: float = 3.0
## Speed multiplier of the charmed Panther (0.2 = 20% of his speed).
@export_range(0.1, 1.0) var charm_slow: float = 0.2

func _init() -> void:
	ability_id = &"lure"
	display_name = "Fake diamond"
	description = "Take out a fake diamond and send a glint 6 tiles ahead (like Ahri's Charm). A hit Panther walks toward Clouseau at 20% speed for 3 s while Clouseau stands still and waves it."
	cooldown = 45.0
	hud_color = Color("ff6fa5")


func _activate() -> void:
	# The throw goes where he looks (the last move direction).
	spawn_world_object("res://scenes/abilities/clouseau/lure_projectile.tscn", character.global_position, {
		"dir": character.facing,
		"range": range_tiles * Character.TILE, "charm_time": charm_time, "charm_slow": charm_slow,
	})
