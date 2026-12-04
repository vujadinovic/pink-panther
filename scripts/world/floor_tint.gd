@tool
class_name FloorTint
extends Node2D
## Washes the floor of one room with a color, so rooms look different without
## new tiles (owned by area C). Place it between the Floor layer and World.
## Only cells that have a floor tile are tinted.

## The floor layer to tint.
@export var floor_layer: TileMapLayer:
	set(value):
		floor_layer = value
		queue_redraw()
## Wash color; keep the alpha low.
@export var color: Color = Color(0.4, 0.6, 1.0, 0.1):
	set(value):
		color = value
		queue_redraw()
## Only tint cells inside this rectangle (in tiles). Size 0 = the whole floor.
@export var region: Rect2i = Rect2i():
	set(value):
		region = value
		queue_redraw()


func _draw() -> void:
	if floor_layer == null or floor_layer.tile_set == null:
		return
	var tile: Vector2 = Vector2(floor_layer.tile_set.tile_size)
	for cell: Vector2i in floor_layer.get_used_cells():
		if region.has_area() and not region.has_point(cell):
			continue
		draw_rect(Rect2(Vector2(cell) * tile, tile), color)
