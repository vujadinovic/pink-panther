@tool
extends Node2D
## Flat elliptical shadow drawn at the node origin (put it at the character's feet,
## as the FIRST child so it draws under the body). Shared by all areas.

@export var radii: Vector2 = Vector2(6.0, 2.5):
	set(value):
		radii = value
		queue_redraw()

@export var color: Color = Color(0.0, 0.0, 0.0, 0.35):
	set(value):
		color = value
		queue_redraw()


func _draw() -> void:
	draw_colored_polygon(DrawUtil.ellipse(Vector2.ZERO, radii, 12), color)
