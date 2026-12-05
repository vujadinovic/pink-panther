class_name LassoAbility
extends Ability
## Clouseau's Lasso ability. It only starts the throw: the world object `lasso_projectile.tscn` plays the
## animation on every peer and the authority judges the hit (see ClouseauThrow).

## Range of the throw (tiles).
@export var range_tiles: float = 8.0
## Seconds the rope pulls the Panther toward Clouseau.
@export var hold_time: float = 1.2
## Speed of the pulled Panther as a part of his own (0.7 x 342 px/s = about 3.7 tiles/s). The pull winds
## from side to side (see the wave below), so he comes about 3.5 tiles closer in 1.2 s (unless he gets to
## `stop_tiles` first).
@export_range(0.1, 1.0) var pull_mult: float = 0.7
## The pull stops this close to Clouseau (tiles), outside his catch reach (0.8 tile): the lasso alone never catches.
@export var stop_tiles: float = 1.1
@export_group("Wave")
## The pull winds along a smooth random wave, new for every hit. Largest angle between his walk and the rope
## (degrees, at most 85 so he always comes closer), random between these two.
@export var wave_deg_min: float = 65.0
@export var wave_deg_max: float = 85.0
## Speed of the main swing (full swings per second), random between these two. Slower = he ends up farther
## to the side.
@export var wave_hz_min: float = 0.3
@export var wave_hz_max: float = 0.6

func _init() -> void:
	ability_id = &"lasso"
	display_name = "Lasso"
	description = "Throw a lasso 8 tiles ahead. A hit Panther is pulled toward Clouseau for 1.2 s (about 3.5 tiles, up to 1.1 tiles from Clouseau, winding from side to side at random) and cannot use abilities; Clouseau stands still and hauls. The Panther's Scissors cut it (up to 0.2 s before or 0.4 s after the hit)."
	cooldown = 10.0
	hud_color = Color("d9b878")


func _activate() -> void:
	# The throw goes where he looks (the last move direction).
	spawn_world_object("res://scenes/abilities/clouseau/lasso_projectile.tscn", character.global_position, {
		"dir": character.facing,
		"range": range_tiles * Character.TILE,
		"hold_time": hold_time, "pull_mult": pull_mult, "stop": stop_tiles * Character.TILE,
		"wave_deg_min": wave_deg_min, "wave_deg_max": wave_deg_max,
		"wave_hz_min": wave_hz_min, "wave_hz_max": wave_hz_max,
	})
