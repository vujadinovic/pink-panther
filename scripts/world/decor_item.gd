class_name DecorItem
extends Node2D
## One piece of museum decoration (placeholder _draw() art, no collision, no gameplay effect).
## Placed by MuseumDecor. Origin = the base: for wall pieces (painting, sconce) the bottom edge
## of the wall face they hang on; for floor pieces (table, lamp, pedestal) their feet.

enum Kind { PAINTING, SCONCE, TABLE, FLOOR_LAMP, PEDESTAL }
## What sits on a console table.
enum Ornament { VASE, BUST, CANDELABRA }

const OUTLINE := Color("1b1614")
const GILT := Color("c9ae6a")
const GILT_DARK := Color("8a7240")
const GILT_LIGHT := Color("ecdca6")
const WOOD := Color("3b2a20")
const WOOD_LIGHT := Color("5a4232")
const MARBLE := Color("e8e4dc")
const MARBLE_SHADE := Color("bdb7ac")
const GLOW := Color(1.0, 0.86, 0.55)
const FLAME := Color("fff1c2")
const SHADOW := Color(0.0, 0.0, 0.0, 0.35)

## Muted oil-paint palettes: [background, middle, accent].
const PALETTES: Array = [
	[Color("6d7f86"), Color("4f5b3f"), Color("c9b68a")],
	[Color("2c2420"), Color("6b4a35"), Color("d8b48a")],
	[Color("8a8f8c"), Color("5d6a72"), Color("e3dccb")],
	[Color("3e3a4a"), Color("7a6a58"), Color("c0a070")],
	[Color("b7a888"), Color("6f6a4c"), Color("4a4136")],
]

var kind: Kind = Kind.PAINTING
## Width in px (painting, table).
var width: float = 64.0
## Picks the painting's palette and subject, and the table's ornament.
var variant: int = 0


func setup(item_kind: Kind, item_width: float, item_variant: int) -> void:
	kind = item_kind
	width = item_width
	variant = item_variant
	queue_redraw()


func _draw() -> void:
	match kind:
		Kind.PAINTING:
			_draw_painting()
		Kind.SCONCE:
			_draw_sconce()
		Kind.TABLE:
			_draw_table()
		Kind.FLOOR_LAMP:
			_draw_floor_lamp()
		Kind.PEDESTAL:
			_draw_pedestal()


func _glow(center: Vector2, radius: float, strength: float) -> void:
	for i in 4:
		var t: float = float(i) / 4.0
		draw_circle(center, radius * (1.0 - t * 0.6), Color(GLOW, strength * (0.25 + t * 0.35)))


func _box(rect: Rect2, fill: Color) -> void:
	draw_rect(rect.grow(1.0), OUTLINE)
	draw_rect(rect, fill)


func _draw_painting() -> void:
	# Hangs between the cornice and the skirting of a 64 px wall face.
	var frame := Rect2(-width / 2.0, -56.0, width, 42.0)
	draw_rect(Rect2(frame.position + Vector2(2.0, 3.0), frame.size), Color(0, 0, 0, 0.25))
	_box(frame, GILT)
	draw_rect(Rect2(frame.position, Vector2(frame.size.x, 1.0)), GILT_LIGHT)
	draw_rect(Rect2(frame.position + Vector2(0, frame.size.y - 1.0), Vector2(frame.size.x, 1.0)), GILT_DARK)
	var canvas: Rect2 = frame.grow(-4.0)
	draw_rect(canvas.grow(1.0), GILT_DARK)
	var palette: Array = PALETTES[variant % PALETTES.size()]
	var bg: Color = palette[0]
	var mid: Color = palette[1]
	var accent: Color = palette[2]
	draw_rect(canvas, bg)
	var subject: int = floori(float(variant) / float(PALETTES.size())) % 3
	if canvas.size.x < 34.0:
		subject = 1
	match subject:
		0:  # Landscape: sky, hills, a pale sun.
			draw_rect(Rect2(canvas.position, Vector2(canvas.size.x, canvas.size.y * 0.45)), bg.lightened(0.18))
			var hills := PackedVector2Array([
				Vector2(canvas.position.x, canvas.end.y),
				Vector2(canvas.position.x, canvas.position.y + canvas.size.y * 0.6),
				Vector2(canvas.position.x + canvas.size.x * 0.3, canvas.position.y + canvas.size.y * 0.42),
				Vector2(canvas.position.x + canvas.size.x * 0.6, canvas.position.y + canvas.size.y * 0.62),
				Vector2(canvas.end.x, canvas.position.y + canvas.size.y * 0.5),
				canvas.end,
			])
			draw_colored_polygon(hills, mid)
			draw_circle(canvas.position + canvas.size * Vector2(0.75, 0.25), 3.0, accent)
		1:  # Portrait: dark ground, a figure with a pale face.
			draw_rect(canvas, bg.darkened(0.3))
			var c: Vector2 = canvas.get_center()
			draw_colored_polygon(DrawUtil.ellipse(c + Vector2(0, canvas.size.y * 0.42), Vector2(canvas.size.x * 0.32, canvas.size.y * 0.36), 12), mid)
			draw_colored_polygon(DrawUtil.ellipse(c + Vector2(0, -canvas.size.y * 0.08), Vector2(4.5, 6.0), 10), accent)
		_:  # Still life: a table edge and a bowl.
			draw_rect(Rect2(canvas.position + Vector2(0, canvas.size.y * 0.65), Vector2(canvas.size.x, canvas.size.y * 0.35)), mid)
			var bowl: Vector2 = canvas.position + canvas.size * Vector2(0.5, 0.62)
			draw_colored_polygon(DrawUtil.ellipse(bowl, Vector2(canvas.size.x * 0.18, 5.0), 12), accent)
			draw_circle(bowl + Vector2(-4, -5), 3.0, accent.darkened(0.3))
			draw_circle(bowl + Vector2(3, -6), 3.0, mid.lightened(0.3))
	# A little brass name plate under the frame.
	draw_rect(Rect2(-5.0, -12.0, 10.0, 3.0), GILT_DARK)


func _draw_sconce() -> void:
	_glow(Vector2(0, -44.0), 30.0, 0.22)
	# Back plate, two curved arms and two candles.
	draw_colored_polygon(DrawUtil.ellipse(Vector2(0, -32.0), Vector2(4.0, 7.0), 10), GILT_DARK)
	draw_colored_polygon(DrawUtil.ellipse(Vector2(0, -32.0), Vector2(3.0, 6.0), 10), GILT)
	for side: float in [-1.0, 1.0]:
		draw_polyline(PackedVector2Array([Vector2(0, -30.0), Vector2(side * 6.0, -30.0), Vector2(side * 9.0, -36.0)]), GILT_DARK, 3.0)
		draw_polyline(PackedVector2Array([Vector2(0, -30.0), Vector2(side * 6.0, -30.0), Vector2(side * 9.0, -36.0)]), GILT, 1.5)
		_box(Rect2(side * 9.0 - 2.0, -44.0, 4.0, 8.0), Color("f2ede0"))
		draw_colored_polygon(DrawUtil.ellipse(Vector2(side * 9.0, -47.0), Vector2(2.0, 3.5), 8), FLAME)


func _draw_table() -> void:
	# A console table against the wall: walnut with gilt edges, curved legs.
	var half: float = width / 2.0
	draw_colored_polygon(DrawUtil.ellipse(Vector2(0, 0), Vector2(half + 4.0, 6.0), 16), SHADOW)
	for side: float in [-1.0, 1.0]:
		var leg := PackedVector2Array([
			Vector2(side * (half - 6.0), -20.0), Vector2(side * (half - 2.0), -12.0), Vector2(side * (half - 6.0), -2.0),
		])
		draw_polyline(leg, OUTLINE, 5.0)
		draw_polyline(leg, WOOD_LIGHT, 3.0)
		draw_circle(Vector2(side * (half - 6.0), -1.0), 2.0, GILT)
	# Apron with a gilt line and a small medallion.
	_box(Rect2(-half + 2.0, -24.0, width - 4.0, 6.0), WOOD)
	draw_rect(Rect2(-half + 4.0, -21.0, width - 8.0, 1.0), GILT)
	draw_circle(Vector2(0, -21.0), 2.5, GILT)
	# Top: seen a little from above (light surface) with a dark front edge.
	_box(Rect2(-half, -36.0, width, 10.0), MARBLE_SHADE)
	draw_rect(Rect2(-half, -36.0, width, 8.0), MARBLE)
	draw_rect(Rect2(-half, -28.0, width, 3.0), GILT_DARK)
	_draw_ornament(Vector2(0, -32.0))


func _draw_ornament(base: Vector2) -> void:
	match variant % 3:
		Ornament.VASE:
			var body := PackedVector2Array([
				base + Vector2(-4, 0), base + Vector2(-8, -8), base + Vector2(-6, -16), base + Vector2(-3, -19),
				base + Vector2(3, -19), base + Vector2(6, -16), base + Vector2(8, -8), base + Vector2(4, 0),
			])
			draw_polyline(body + PackedVector2Array([body[0]]), OUTLINE, 2.0)
			draw_colored_polygon(body, Color("f4f1ea"))
			draw_line(base + Vector2(-7, -10), base + Vector2(7, -10), Color("6f7f8f"), 2.0)
			draw_line(base + Vector2(-2, -19), base + Vector2(-6, -28), Color("5d6b4a"), 1.5)
			draw_line(base + Vector2(1, -19), base + Vector2(4, -30), Color("5d6b4a"), 1.5)
			draw_circle(base + Vector2(-6, -29), 3.0, Color("e8d9c8"))
			draw_circle(base + Vector2(4, -31), 3.0, Color("d9c2b0"))
			draw_circle(base + Vector2(0, -26), 2.5, Color("f2ede0"))
		Ornament.BUST:
			_draw_bust(base, 1.0)
		_:
			_glow(base + Vector2(0, -22.0), 28.0, 0.25)
			draw_line(base, base + Vector2(0, -16), GILT_DARK, 3.0)
			draw_line(base + Vector2(-8, -12), base + Vector2(8, -12), GILT_DARK, 3.0)
			_box(Rect2(base.x - 4.0, base.y - 2.0, 8.0, 2.0), GILT)
			for dx: float in [-8.0, 0.0, 8.0]:
				var top: float = -22.0 if dx == 0.0 else -18.0
				_box(Rect2(base.x + dx - 1.5, base.y + top, 3.0, 6.0), Color("f2ede0"))
				draw_colored_polygon(DrawUtil.ellipse(base + Vector2(dx, top - 3.0), Vector2(1.5, 3.0), 8), FLAME)


## A small white marble bust whose base sits at `base`.
func _draw_bust(base: Vector2, scale_factor: float) -> void:
	var s: float = scale_factor
	_box(Rect2(base.x - 5.0 * s, base.y - 3.0 * s, 10.0 * s, 3.0 * s), MARBLE_SHADE)
	var chest := PackedVector2Array([
		base + Vector2(-9, -3) * s, base + Vector2(-8, -10) * s, base + Vector2(-3, -13) * s,
		base + Vector2(3, -13) * s, base + Vector2(8, -10) * s, base + Vector2(9, -3) * s,
	])
	draw_polyline(chest + PackedVector2Array([chest[0]]), OUTLINE, 1.5)
	draw_colored_polygon(chest, MARBLE)
	draw_colored_polygon(DrawUtil.ellipse(base + Vector2(0, -19) * s, Vector2(5.5, 7.0) * s, 12), OUTLINE)
	draw_colored_polygon(DrawUtil.ellipse(base + Vector2(0, -19) * s, Vector2(4.5, 6.0) * s, 12), MARBLE)
	draw_colored_polygon(DrawUtil.ellipse(base + Vector2(1.5, -18) * s, Vector2(2.0, 4.0) * s, 8), MARBLE_SHADE)


func _draw_floor_lamp() -> void:
	# A tall standing lamp: gilt pole on a round foot, ivory fabric shade, warm light.
	_glow(Vector2(0, -78.0), 46.0, 0.2)
	draw_colored_polygon(DrawUtil.ellipse(Vector2(0, 0), Vector2(12.0, 4.0), 14), SHADOW)
	draw_colored_polygon(DrawUtil.ellipse(Vector2(0, -2.0), Vector2(8.0, 3.0), 12), OUTLINE)
	draw_colored_polygon(DrawUtil.ellipse(Vector2(0, -2.5), Vector2(7.0, 2.2), 12), GILT)
	draw_line(Vector2(0, -3.0), Vector2(0, -70.0), OUTLINE, 4.0)
	draw_line(Vector2(0, -3.0), Vector2(0, -70.0), GILT, 2.0)
	draw_circle(Vector2(0, -36.0), 2.5, GILT_LIGHT)
	var shade := PackedVector2Array([
		Vector2(-14, -68), Vector2(-8, -88), Vector2(8, -88), Vector2(14, -68),
	])
	draw_polyline(shade + PackedVector2Array([shade[0]]), OUTLINE, 2.0)
	draw_colored_polygon(shade, Color("efe6cf"))
	draw_line(Vector2(-14, -68), Vector2(14, -68), GILT, 2.0)
	draw_colored_polygon(DrawUtil.ellipse(Vector2(0, -67.0), Vector2(10.0, 2.0), 10), Color(GLOW, 0.8))


func _draw_pedestal() -> void:
	# A marble column with a bust on top.
	draw_colored_polygon(DrawUtil.ellipse(Vector2(0, 0), Vector2(14.0, 5.0), 14), SHADOW)
	_box(Rect2(-11.0, -6.0, 22.0, 6.0), MARBLE_SHADE)
	_box(Rect2(-8.0, -36.0, 16.0, 30.0), MARBLE)
	draw_rect(Rect2(3.0, -36.0, 5.0, 30.0), MARBLE_SHADE)
	draw_line(Vector2(-3.0, -34.0), Vector2(-3.0, -8.0), MARBLE_SHADE, 1.0)
	_box(Rect2(-11.0, -42.0, 22.0, 6.0), MARBLE)
	draw_rect(Rect2(-11.0, -37.0, 22.0, 1.0), GILT_DARK)
	_draw_bust(Vector2(0, -42.0), 1.3)
