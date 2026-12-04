@tool
class_name PaintCanPickup
extends Pickup
## A can of pink paint (area A). Walk over it: GameState.add_paint(amount).
## Origin = floor point. In group "pickups".

## Paint it gives.
@export_range(1, 10) var amount: int = 1
@export var paint_color: Color = Color("ff6fb5"):
	set(value):
		paint_color = value
		queue_redraw()
@export var can_color: Color = Color("b9bfd0"):
	set(value):
		can_color = value
		queue_redraw()


func _ready() -> void:
	burst_color = paint_color
	super()


func _apply() -> void:
	GameState.add_paint(amount)


func _burst_text() -> String:
	return "+%d" % amount


func _draw() -> void:
	var outline: Color = can_color.darkened(0.7)
	var base := Vector2(0.0, -14.0 + bob())
	var body := Rect2(base + Vector2(-14.0, -30.0), Vector2(28.0, 30.0))
	draw_colored_polygon(DrawUtil.ellipse(Vector2.ZERO, Vector2(20.0, 8.0), 14), Color(0, 0, 0, 0.35))
	draw_colored_polygon(DrawUtil.ellipse(base + Vector2(0.0, -15.0), Vector2(30.0, 26.0), 18), Color(paint_color, 0.16))
	# Can: outline, metal body with a lit left side, pink label, lid with paint on it.
	draw_rect(body.grow(3.0), outline)
	draw_colored_polygon(DrawUtil.ellipse(base, Vector2(17.0, 6.0), 16), outline)
	draw_rect(body, can_color)
	draw_colored_polygon(DrawUtil.ellipse(base, Vector2(14.0, 4.0), 16), can_color.darkened(0.2))
	draw_rect(Rect2(body.position, Vector2(5.0, body.size.y)), can_color.lightened(0.3))
	draw_rect(Rect2(body.position + Vector2(body.size.x - 6.0, 0.0), Vector2(6.0, body.size.y)), can_color.darkened(0.25))
	draw_rect(Rect2(body.position + Vector2(0.0, 9.0), Vector2(body.size.x, 13.0)), paint_color)
	draw_rect(Rect2(body.position + Vector2(0.0, 9.0), Vector2(body.size.x, 3.0)), paint_color.lightened(0.35))
	var lid: Vector2 = body.position + Vector2(body.size.x * 0.5, 0.0)
	draw_colored_polygon(DrawUtil.ellipse(lid, Vector2(17.0, 6.0), 16), outline)
	draw_colored_polygon(DrawUtil.ellipse(lid, Vector2(14.0, 4.5), 16), paint_color)
	draw_colored_polygon(DrawUtil.ellipse(lid + Vector2(-4.0, -1.0), Vector2(5.0, 1.5), 10), paint_color.lightened(0.45))
	# A drip that grows and drops.
	var drip: float = fposmod(_clock * 0.8, 1.0)
	draw_rect(Rect2(lid + Vector2(8.0, 2.0), Vector2(4.0, 4.0 + 10.0 * drip)), paint_color)
	# A glint that sweeps across the can now and then.
	var sweep: float = fposmod(_clock * 0.6, 1.6)
	if sweep < 1.0:
		var x: float = body.position.x + sweep * body.size.x
		draw_line(Vector2(x, body.position.y + 2.0), Vector2(x - 6.0, body.end.y - 2.0), Color(1, 1, 1, 0.55), 3.0)
