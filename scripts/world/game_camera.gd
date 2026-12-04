class_name GameCamera
extends Camera2D
## Follows a target with smoothing, stays inside the level, shakes on hits.
## (Smoothing itself = Camera2D position_smoothing_* properties.)

## Node to follow (usually the player).
@export var target: Node2D
## If set, the camera limits are fitted to this layer's used tiles.
@export var bounds_layer: TileMapLayer
## Screen shake strength on Events.player_hit (px). 12 = 3/16 of a tile.
@export var hit_shake: float = 12.0
## How fast the shake fades (px/s).
@export var shake_decay: float = 56.0

var _shake: float = 0.0


func _ready() -> void:
	if bounds_layer != null:
		_fit_limits(bounds_layer)
	if target != null:
		global_position = target.global_position
		reset_smoothing()
	Events.player_hit.connect(_on_player_hit)


func _process(delta: float) -> void:
	if target != null:
		global_position = target.global_position
	if _shake > 0.0:
		_shake = maxf(_shake - shake_decay * delta, 0.0)
		offset = Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake)).round()
	else:
		offset = Vector2.ZERO


## Add screen shake (px). Anyone can call this through a reference to the camera.
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func _fit_limits(layer: TileMapLayer) -> void:
	var used: Rect2i = layer.get_used_rect()
	if used.size == Vector2i.ZERO or layer.tile_set == null:
		return
	var tile_size: Vector2 = Vector2(layer.tile_set.tile_size)
	var top_left: Vector2 = layer.to_global(Vector2(used.position) * tile_size)
	var bottom_right: Vector2 = layer.to_global(Vector2(used.end) * tile_size)
	limit_left = int(top_left.x)
	limit_top = int(top_left.y)
	limit_right = int(bottom_right.x)
	limit_bottom = int(bottom_right.y)


func _on_player_hit(_hit_position: Vector2, _source: Node) -> void:
	shake(hit_shake)
