@tool
class_name ExitZone
extends Area2D
## The way out (owned by area A): a green mat at the entrance. Standing on it emits
## Events.player_reached_exit; GameState turns that into game_won if the diamond is stolen.

const MAT: Texture2D = preload("res://assets/props/exit_mat.png")
const HD: float = 2.0

## Size of the zone in world units. The mat (32x16 units) is tiled across its width.
@export var size: Vector2 = Vector2(64.0, 16.0):
	set(value):
		size = value
		_update_shape()
		queue_redraw()

var _shape: CollisionShape2D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2  # the player
	monitorable = false
	_shape = CollisionShape2D.new()
	_shape.shape = RectangleShape2D.new()
	add_child(_shape)
	_update_shape()
	if not Engine.is_editor_hint():
		body_entered.connect(_on_body_entered)


func _update_shape() -> void:
	if _shape == null:
		return
	(_shape.shape as RectangleShape2D).size = size
	_shape.position = Vector2(0.0, -size.y * 0.5)


func _draw() -> void:
	var count: int = maxi(int(size.x / 32.0), 1)
	var mat_size: Vector2 = Vector2(32.0, 16.0)
	for i in count:
		var x: float = -size.x * 0.5 + i * (size.x / count)
		draw_texture_rect(MAT, Rect2(Vector2(x, -size.y), mat_size), false)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		Events.player_reached_exit.emit()
