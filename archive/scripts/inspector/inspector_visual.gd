@tool
extends Node2D
## Placeholder art for the inspector: beige trench coat with a belt, grey hat,
## big nose and moustache. Flat colors, an outline, one shade, one highlight.
## About one tile wide and 1.4 tiles tall. Origin = feet.

## Outline thickness (px).
const OUTLINE: float = 3.0
const SKIN := Color("e8c4a0")
const MOUSTACHE := Color("4a3828")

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
	var shade: Color = coat_color.darkened(0.25)
	var light: Color = coat_color.lightened(0.2)

	# Shoes.
	for side: float in [-1.0, 1.0]:
		draw_rect(Rect2(side * 10.0 - 7.0, -6.0, 14.0, 6.0), outline_color)

	# Coat: wider at the bottom, outlined. Right half in shade.
	var coat := PackedVector2Array([
		Vector2(-24.0, -4.0), Vector2(24.0, -4.0), Vector2(19.0, -44.0), Vector2(-19.0, -44.0),
	])
	var grow := OUTLINE
	draw_colored_polygon(PackedVector2Array([
		coat[0] + Vector2(-grow, grow), coat[1] + Vector2(grow, grow),
		coat[2] + Vector2(grow, -grow), coat[3] + Vector2(-grow, -grow),
	]), outline_color)
	draw_colored_polygon(coat, coat_color)
	draw_colored_polygon(PackedVector2Array([
		Vector2(8.0, -4.0), Vector2(24.0, -4.0), Vector2(19.0, -44.0), Vector2(6.0, -44.0),
	]), shade)
	# Lit edge on the left, center seam, buttons, belt.
	draw_line(Vector2(-21.0, -8.0), Vector2(-17.0, -42.0), light, 3.0)
	draw_line(Vector2(0.0, -44.0), Vector2(0.0, -4.0), shade.darkened(0.2), 2.0)
	for y: float in [-34.0, -14.0]:
		draw_rect(Rect2(-5.0, y, 3.0, 3.0), outline_color)
	draw_rect(Rect2(-22.0, -26.0, 44.0, 5.0), coat_color.darkened(0.45))
	draw_rect(Rect2(-4.0, -27.0, 8.0, 7.0), Color("c9a54a"))
	# Arms: sleeves on both sides.
	for side: float in [-1.0, 1.0]:
		var sleeve := Rect2(side * 22.0 - 5.0, -42.0, 10.0, 24.0)
		draw_rect(sleeve.grow(OUTLINE * 0.5), outline_color)
		draw_rect(sleeve, shade if side > 0.0 else coat_color)
		draw_rect(Rect2(sleeve.position + Vector2(1.0, sleeve.size.y - 4.0), Vector2(8.0, 6.0)), SKIN)
	# Collar.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-14.0, -46.0), Vector2(0.0, -36.0), Vector2(14.0, -46.0), Vector2(0.0, -42.0),
	]), coat_color.darkened(0.35))

	# Head: outlined, shaded on the right.
	var head := Vector2(0.0, -56.0)
	draw_colored_polygon(DrawUtil.ellipse(head, Vector2(16.0, 14.0) + Vector2.ONE * OUTLINE, 20), outline_color)
	draw_colored_polygon(DrawUtil.ellipse(head, Vector2(16.0, 14.0), 20), SKIN.darkened(0.15))
	draw_colored_polygon(DrawUtil.ellipse(head + Vector2(-2.0, -1.0), Vector2(13.0, 12.0), 20), SKIN)
	# Eyes, big nose, moustache.
	for side: float in [-1.0, 1.0]:
		draw_rect(Rect2(head + Vector2(side * 6.0 - 1.5, -4.0), Vector2(3.0, 4.0)), outline_color)
	draw_colored_polygon(DrawUtil.ellipse(head + Vector2(0.0, 2.0), Vector2(4.0, 5.0), 12), SKIN.darkened(0.25))
	draw_colored_polygon(PackedVector2Array([
		head + Vector2(-12.0, 9.0), head + Vector2(-2.0, 5.0), head + Vector2(0.0, 7.0),
		head + Vector2(2.0, 5.0), head + Vector2(12.0, 9.0), head + Vector2(0.0, 11.0),
	]), MOUSTACHE)

	# Hat: brim, crown with a band, a highlight on the crown.
	var brim := Rect2(-24.0, -70.0, 48.0, 8.0)
	draw_rect(brim.grow(OUTLINE * 0.5), outline_color)
	draw_rect(brim, hat_color.darkened(0.3))
	var crown := Rect2(-15.0, -86.0, 30.0, 17.0)
	draw_rect(crown.grow(OUTLINE * 0.5), outline_color)
	draw_rect(crown, hat_color)
	draw_rect(Rect2(crown.position.x, -74.0, crown.size.x, 4.0), hat_color.darkened(0.5))
	draw_rect(Rect2(crown.position + Vector2(3.0, 2.0), Vector2(4.0, 9.0)), hat_color.lightened(0.25))
