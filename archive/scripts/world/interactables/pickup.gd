@tool
class_name Pickup
extends Node2D
## Base of the walk-over pickups (area A): extra life, paint can, gem.
## Needs an "Area" child (Area2D, mask player). Bobs while it waits; when the
## player walks over it and can_take() is true: _apply(), a PickupBurst, then it
## frees itself. Origin = floor point. In group "pickups".

## Emitted when the player takes it (local; for SFX).
signal taken

## Bob height while idle (px).
@export var bob_height: float = 6.0
## Bob speed (radians per second).
@export var bob_speed: float = 3.5
## Color of the pickup burst.
@export var burst_color: Color = Color.WHITE

var _clock: float = 0.0
var _taken: bool = false

@onready var _area: Area2D = $Area


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_area.body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_clock += delta
	queue_redraw()


## True when walking over it now would take it.
func is_available() -> bool:
	return not _taken and can_take()


## Override: false keeps the pickup on the floor for now.
func can_take() -> bool:
	return true


## Override: what taking it does.
func _apply() -> void:
	pass


## Override: the label of the burst ("+1", ...).
func _burst_text() -> String:
	return ""


## Take it now if possible (also used when the player already stands on it).
func try_take() -> void:
	if not is_available() or GameState.is_game_over:
		return
	_taken = true
	_apply()
	PickupBurst.spawn(self, burst_color, _burst_text())
	taken.emit()
	visible = false
	queue_free()


## Is the player standing on it right now?
func is_player_on() -> bool:
	for body: Node2D in _area.get_overlapping_bodies():
		if body.is_in_group("player"):
			return true
	return false


## Idle bob offset (px), whole pixels.
func bob() -> float:
	return roundf(sin(_clock * bob_speed) * bob_height)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		try_take()
