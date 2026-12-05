class_name NetAbility
extends Ability
## Clouseau's Net ability. It only starts the throw: the world object `net_projectile.tscn` plays the
## animation on every peer and the authority judges the hit (see ClouseauThrow).

## Range of the throw (tiles).
@export var range_tiles: float = 6.0
## The net has reached the Panther when its center is this close to him (tiles). The Panther's
## Scissors cut it if pressed up to 0.5 s before or after that moment.
@export var contact_tiles: float = 0.5
## Speed of the net in flight (px/s).
@export var net_speed: float = 700.0

func _init() -> void:
	ability_id = &"net"
	display_name = "Net"
	description = "Throw a net (like a lasso) 6 tiles ahead (he keeps walking while he throws). If it reaches the Panther he is caught (Clouseau wins), unless he cuts it with his Scissors within 0.5 s before or after."
	cooldown = 7.5
	hud_color = Color("efe3c4")


func _activate() -> void:
	# The throw goes where he looks (the last move direction).
	spawn_world_object("res://scenes/abilities/clouseau/net_projectile.tscn", character.global_position, {
		"dir": character.facing,
		"range": range_tiles * Character.TILE, "speed": net_speed, "contact": contact_tiles * Character.TILE,
	})
