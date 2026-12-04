@tool
extends Node2D
## Placeholder art for the inspector: beige trench coat, grey hat. Origin = feet.

@export var coat_color: Color = Color("c2b28f"):
	set(value):
		coat_color = value
		queue_redraw()
@export var hat_color: Color = Color("5d5d6b"):
	set(value):
		hat_color = value
		queue_redraw()
@export var outline_color: Color = Color("2a2530"):
	set(value):
		outline_color = value
		queue_redraw()


func _draw() -> void:
	# Coat (slightly wider at the bottom).
	var coat := PackedVector2Array([
		Vector2(-6.0, 0.0), Vector2(6.0, 0.0), Vector2(5.0, -11.0), Vector2(-5.0, -11.0),
	])
	var coat_outline := PackedVector2Array([
		Vector2(-7.0, 1.0), Vector2(7.0, 1.0), Vector2(6.0, -12.0), Vector2(-6.0, -12.0),
	])
	draw_colored_polygon(coat_outline, outline_color)
	draw_colored_polygon(coat, coat_color)
	draw_line(Vector2(0.0, -11.0), Vector2(0.0, 0.0), coat_color.darkened(0.25), 1.0)
	# Head.
	draw_colored_polygon(DrawUtil.ellipse(Vector2(0.0, -14.0), Vector2(4.0, 3.5), 12), outline_color)
	draw_colored_polygon(DrawUtil.ellipse(Vector2(0.0, -14.0), Vector2(3.0, 2.5), 12), Color("e8c4a0"))
	# Moustache.
	draw_rect(Rect2(-2.0, -13.0, 4.0, 1.0), Color("4a3828"))
	# Hat: brim + crown.
	draw_rect(Rect2(-6.0, -17.0, 12.0, 2.0), hat_color.darkened(0.3))
	draw_rect(Rect2(-4.0, -21.0, 8.0, 4.0), hat_color)
	draw_rect(Rect2(-4.0, -18.0, 8.0, 1.0), hat_color.darkened(0.5))
