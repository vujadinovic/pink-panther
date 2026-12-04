@tool
extends Node2D
## Placeholder art for a guard: navy uniform, cap, a torch. About one tile.
## Origin = feet. TODO(C): facing, walk cycle, alert "!" mark.

const OUTLINE: float = 3.0

@export var uniform_color: Color = Color("3b4f8f"):
	set(value):
		uniform_color = value
		queue_redraw()
@export var outline_color: Color = Color("161a2b"):
	set(value):
		outline_color = value
		queue_redraw()


func _draw() -> void:
	var shade: Color = uniform_color.darkened(0.3)
	for side: float in [-1.0, 1.0]:
		draw_rect(Rect2(side * 9.0 - 6.0, -6.0, 12.0, 6.0), outline_color)
	var body := Rect2(-18.0, -44.0, 36.0, 40.0)
	draw_rect(body.grow(OUTLINE), outline_color)
	draw_rect(body, uniform_color)
	draw_rect(Rect2(6.0, -44.0, 12.0, 40.0), shade)
	draw_rect(Rect2(-18.0, -24.0, 36.0, 5.0), outline_color)
	draw_rect(Rect2(-12.0, -40.0, 7.0, 7.0), Color("e8c44a"))
	var head := Vector2(0.0, -54.0)
	draw_colored_polygon(DrawUtil.ellipse(head, Vector2(13.0, 12.0) + Vector2.ONE * OUTLINE, 18), outline_color)
	draw_colored_polygon(DrawUtil.ellipse(head, Vector2(13.0, 12.0), 18), Color("d9a77e"))
	for side: float in [-1.0, 1.0]:
		draw_rect(Rect2(head + Vector2(side * 5.0 - 1.5, -2.0), Vector2(3.0, 4.0)), outline_color)
	var cap := Rect2(-15.0, -72.0, 30.0, 10.0)
	draw_rect(cap.grow(OUTLINE * 0.5), outline_color)
	draw_rect(cap, shade)
	draw_rect(Rect2(-17.0, -63.0, 34.0, 4.0), outline_color)
	draw_rect(Rect2(-3.0, -70.0, 6.0, 5.0), Color("e8c44a"))
