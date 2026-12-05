class_name NetInterpolator
extends Node
## Smooth movement of the other player's character (child "NetInterpolator" of a Character).
## On the owner's computer it copies the character's position into `net_position` every physics
## frame; the synchronizer sends that. On the other computer it slides the character toward the
## received `net_position` instead of jumping, so small network hiccups do not look jerky.

## How fast the remote copy catches up (1/s). 25 = most of the gap is gone in about 40 ms.
@export var smoothing: float = 25.0
## Gap above which the remote copy jumps instead of sliding (px). 256 = 4 tiles.
@export var snap_distance: float = 256.0

## The owner's latest position (synced).
var net_position: Vector2 = Vector2.ZERO

var _character: Character


func _ready() -> void:
	_character = get_parent() as Character


func _physics_process(delta: float) -> void:
	if _character == null:
		return
	if _character.is_locally_controlled():
		net_position = _character.position
		return
	var current: Vector2 = _character.position
	if current.distance_to(net_position) > snap_distance:
		_character.position = net_position
	else:
		_character.position = current.lerp(net_position, 1.0 - exp(-smoothing * delta))
