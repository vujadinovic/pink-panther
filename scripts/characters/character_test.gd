extends Node2D
## Quick movement test room: 20 x 12 tiles, walls around it and two blocks inside.
## Run:  godot res://scenes/characters/character_test.tscn   (WASD + Space = Panther, arrows + Enter = Clouseau)

const TILE: float = 64.0
const ROOM := Rect2(0.0, 0.0, 20.0 * TILE, 12.0 * TILE)
const BLOCKS: Array[Rect2] = [
	Rect2(9.5 * TILE, 2.0 * TILE, TILE, 2.0 * TILE),
	Rect2(9.5 * TILE, 8.0 * TILE, TILE, 2.0 * TILE),
]
const FLOOR_COLOR := Color("323750")
const WALL_COLOR := Color("5b4580")


func _ready() -> void:
	for rect: Rect2 in _wall_rects():
		_add_wall(rect)


func _draw() -> void:
	draw_rect(ROOM, FLOOR_COLOR)
	for rect: Rect2 in _wall_rects():
		draw_rect(rect, WALL_COLOR)


func _wall_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = [
		Rect2(ROOM.position.x - TILE, ROOM.position.y - TILE, ROOM.size.x + 2.0 * TILE, TILE),
		Rect2(ROOM.position.x - TILE, ROOM.end.y, ROOM.size.x + 2.0 * TILE, TILE),
		Rect2(ROOM.position.x - TILE, ROOM.position.y, TILE, ROOM.size.y),
		Rect2(ROOM.end.x, ROOM.position.y, TILE, ROOM.size.y),
	]
	rects.append_array(BLOCKS)
	return rects


func _add_wall(rect: Rect2) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = rect.size
	shape.shape = rectangle
	body.position = rect.get_center()
	body.add_child(shape)
	add_child(body)
