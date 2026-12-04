@tool
extends Node2D
## Flat elliptical shadow drawn at the node origin (put it at the character's feet,
## as the FIRST child so it draws under the body). Shared by all areas.

## Half width and half height of the shadow (px). 24 x 10 fits a one-tile character.
@export var radii: Vector2 = Vector2(24.0, 10.0):
	set(value):
		radii = value
		queue_redraw()

@export var color: Color = Color(0.0, 0.0, 0.0, 0.35):
	set(value):
		color = value
		queue_redraw()


func _draw() -> void:
	draw_colored_polygon(DrawUtil.ellipse(Vector2.ZERO, radii, 12), color)
