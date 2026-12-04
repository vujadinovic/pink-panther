@tool
class_name GemPickup
extends Pickup
## A small optional gem (area A), for the end-of-level rating. Walk over it:
## emits Events.gem_collected (GameState counts it). Origin = floor point.

@export var gem_color: Color = Color("5ef2b4"):
	set(value):
		gem_color = value
		queue_redraw()


func _ready() -> void:
	burst_color = gem_color
	super()


func _apply() -> void:
	Events.gem_collected.emit()


func _burst_text() -> String:
	return "GEM"


func _draw() -> void:
	var c := Vector2(0.0, -32.0 + bob())
	var outline: Color = gem_color.darkened(0.65)
	draw_colored_polygon(DrawUtil.ellipse(Vector2.ZERO, Vector2(12.0, 5.0), 12), Color(0, 0, 0, 0.35))
	draw_colored_polygon(DrawUtil.ellipse(c, Vector2(22.0, 22.0), 16), Color(gem_color, 0.16))
	# A small cut gem: outline, body, a dark right facet and a light top facet.
	var gem := PackedVector2Array([
		c + Vector2(-11.0, -3.0), c + Vector2(-6.0, -9.0), c + Vector2(6.0, -9.0),
		c + Vector2(11.0, -3.0), c + Vector2(0.0, 11.0),
	])
	var rim := PackedVector2Array(gem)
	rim.append(gem[0])
	draw_polyline(rim, outline, 5.0)
	draw_colored_polygon(gem, gem_color)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(2.0, -3.0), c + Vector2(11.0, -3.0), c + Vector2(0.0, 11.0),
	]), gem_color.darkened(0.3))
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-6.0, -9.0), c + Vector2(6.0, -9.0), c + Vector2(3.0, -3.0), c + Vector2(-3.0, -3.0),
	]), gem_color.lightened(0.4))
	# A twinkle that comes and goes.
	var twinkle: float = maxf(sin(_clock * 2.3), 0.0)
	if twinkle > 0.6:
		var size: float = (twinkle - 0.6) * 25.0
		var spot: Vector2 = c + Vector2(-5.0, -7.0)
		draw_line(spot - Vector2(size, 0.0), spot + Vector2(size, 0.0), Color.WHITE, 2.0)
		draw_line(spot - Vector2(0.0, size), spot + Vector2(0.0, size), Color.WHITE, 2.0)
