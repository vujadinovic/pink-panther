class_name Character
extends CharacterBody2D
## Base of Panther and Clouseau. Origin = feet. (Phase 1 skeleton; Phase 3 adds movement.)

## Role of this character: &"panther" or &"clouseau" (see Roles).
@export var role: StringName = &""
## Last non-zero move direction (normalized). Synced over the network later.
var facing: Vector2 = Vector2.DOWN
## Current speed in px/s. Drives the walk animation. Synced over the network later.
var move_speed: float = 0.0
## Special animation (&"" = normal, &"roll", &"slide", ...). Synced over the network later.
var anim: StringName = &""
## Progress of `anim`, 0..1 (-1 = none). Synced over the network later.
var anim_phase: float = -1.0

@onready var _visual: Node2D = $Visual


func _process(_delta: float) -> void:
	_apply_visual()


func get_visual() -> Node2D:
	return _visual


func _apply_visual() -> void:
	_visual.set("look_dir", facing)
	_visual.set("move_speed", move_speed)
	_visual.set("anim", anim)
	_visual.set("anim_phase", anim_phase)
