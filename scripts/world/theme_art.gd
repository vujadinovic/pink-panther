class_name ThemeArt
extends RefCounted
## The props of the map themes (a garden has roses, a casino slot machines ...), drawn into a
## DecorItem with its recorded _d_* helpers, so each row of props is still one draw call.
## MuseumDecor places the pieces the same way for every theme; the theme only changes the art:
##   PAINTING   -> the big wall piece (width = `w` px; hangs on the 64 px wall face, base = its bottom)
##   SCONCE     -> the small wall piece
##   TABLE      -> the piece against the wall under a big wall piece (width `w`, feet at the base)
##   PEDESTAL   -> floor piece A next to a side wall (feet at the base)
##   FLOOR_LAMP -> floor piece B next to a side wall
##   FLOOR_DECAL -> a flat decal on open floor (centred on its cell, drawn under the characters)
## Decoration only: no collision, no gameplay effect. `variant` is a stable hash for variety.
## The tiles of each theme come from tools/maps/themes/theme_tiles.py.

## Every theme that has art here (the map header's `theme:`; empty = the museum look).
const THEMES: Array[StringName] = [&"temple", &"liner", &"garden", &"casino", &"theater", &"funhouse",
		&"greenhouse", &"ice", &"warehouse", &"library", &"pagoda"]

const OUTLINE := Color("1b1614")
const SHADOW := Color(0.0, 0.0, 0.0, 0.35)
const GOLD := Color("c9a24a")
const GOLD_LIGHT := Color("f0d888")
const GOLD_DARK := Color("7a5e24")
const WOOD := Color("5a3a22")
const WOOD_DARK := Color("3a2416")
const WOOD_LIGHT := Color("8a6040")
const LEAF := Color("3f7a35")
const LEAF_DARK := Color("24481f")
const LEAF_LIGHT := Color("6aa94f")
const TERRACOTTA := Color("b0603a")
const ROSE := Color("c62a40")
const ROSE_DARK := Color("7a1424")
const ROSE_LIGHT := Color("f06a7e")
const WARM := Color(1.0, 0.86, 0.55)
const COLD := Color(0.6, 0.85, 1.0)


static func is_theme(theme: StringName) -> bool:
	return THEMES.has(theme)


static func draw(c: DecorItem, theme: StringName, kind: DecorItem.Kind, w: float, v: int) -> void:
	var slot: int = int(kind)
	if kind == DecorItem.Kind.FLOOR_DECAL:
		_floor_decal(c, theme, v)
		return
	match theme:
		&"temple":
			[_temple_wall, _temple_small, _temple_table, _temple_side_a, _temple_side_b][_order(slot)].call(c, w, v)
		&"liner":
			[_liner_wall, _liner_small, _liner_table, _liner_side_a, _liner_side_b][_order(slot)].call(c, w, v)
		&"garden":
			[_garden_wall, _garden_small, _garden_table, _garden_side_a, _garden_side_b][_order(slot)].call(c, w, v)
		&"casino":
			[_casino_wall, _casino_small, _casino_table, _casino_side_a, _casino_side_b][_order(slot)].call(c, w, v)
		&"theater":
			[_theater_wall, _theater_small, _theater_table, _theater_side_a, _theater_side_b][_order(slot)].call(c, w, v)
		&"funhouse":
			[_fun_wall, _fun_small, _fun_table, _fun_side_a, _fun_side_b][_order(slot)].call(c, w, v)
		&"greenhouse":
			[_green_wall, _green_small, _green_table, _green_side_a, _green_side_b][_order(slot)].call(c, w, v)
		&"ice":
			[_ice_wall, _ice_small, _ice_table, _ice_side_a, _ice_side_b][_order(slot)].call(c, w, v)
		&"warehouse":
			[_ware_wall, _ware_small, _ware_table, _ware_side_a, _ware_side_b][_order(slot)].call(c, w, v)
		&"library":
			[_lib_wall, _lib_small, _lib_table, _lib_side_a, _lib_side_b][_order(slot)].call(c, w, v)
		&"pagoda":
			[_pagoda_wall, _pagoda_small, _pagoda_table, _pagoda_side_a, _pagoda_side_b][_order(slot)].call(c, w, v)


## DecorItem.Kind -> index in the [wall, small, table, side A, side B] lists above.
static func _order(kind: int) -> int:
	match kind:
		DecorItem.Kind.PAINTING:
			return 0
		DecorItem.Kind.SCONCE:
			return 1
		DecorItem.Kind.TABLE:
			return 2
		DecorItem.Kind.PEDESTAL:
			return 3
		_:
			return 4


# --- small drawing helpers (all through the DecorItem recorder) ------------------------------------

static func _r(c: DecorItem, x: float, y: float, w: float, h: float, col: Color) -> void:
	c._d_rect(Rect2(x, y, w, h), col)


## A rect with a 1 px dark outline.
static func _b(c: DecorItem, x: float, y: float, w: float, h: float, col: Color) -> void:
	c._d_rect(Rect2(x - 1.0, y - 1.0, w + 2.0, h + 2.0), OUTLINE)
	c._d_rect(Rect2(x, y, w, h), col)


static func _e(c: DecorItem, center: Vector2, radii: Vector2, col: Color, segments: int = 14) -> void:
	c._d_poly(DrawUtil.ellipse(center, radii, segments), col)


## An ellipse with a dark outline.
static func _eo(c: DecorItem, center: Vector2, radii: Vector2, col: Color, segments: int = 14) -> void:
	c._d_poly(DrawUtil.ellipse(center, radii + Vector2(1.2, 1.2), segments), OUTLINE)
	c._d_poly(DrawUtil.ellipse(center, radii, segments), col)


static func _poly(c: DecorItem, points: Array, col: Color, outline: bool = true) -> void:
	var pts := PackedVector2Array(points)
	if outline:
		c._d_polyline(pts + PackedVector2Array([pts[0]]), OUTLINE, 2.0)
	c._d_poly(pts, col)


static func _glow(c: DecorItem, center: Vector2, radius: float, strength: float, col: Color = WARM) -> void:
	for i in 4:
		var t: float = float(i) / 4.0
		c._d_circle(center, radius * (1.0 - t * 0.6), Color(col, strength * (0.25 + t * 0.35)))


static func _shadow(c: DecorItem, half_width: float) -> void:
	_e(c, Vector2(0, -1.0), Vector2(half_width, half_width * 0.3 + 2.0), SHADOW, 16)


## A round leafy bush of radius r around `center`, with flowers of `flower` colour (alpha 0 = none).
static func _bush(c: DecorItem, center: Vector2, r: float, v: int, flower: Color) -> void:
	_e(c, center, Vector2(r + 1.5, r * 0.85 + 1.5), OUTLINE, 18)
	_e(c, center, Vector2(r, r * 0.85), LEAF_DARK, 18)
	for i in 7:
		var a: float = float(i) / 7.0 * TAU + float(v % 5) * 0.4
		var p: Vector2 = center + Vector2(cos(a) * r * 0.5, sin(a) * r * 0.42 - r * 0.08)
		_e(c, p, Vector2(r * 0.45, r * 0.38), LEAF, 10)
	_e(c, center + Vector2(-r * 0.3, -r * 0.35), Vector2(r * 0.35, r * 0.25), LEAF_LIGHT, 10)
	if flower.a > 0.0:
		for i in 5:
			var a: float = float(i) * 2.4 + float(v % 7)
			var p: Vector2 = center + Vector2(cos(a) * r * 0.6, sin(a) * r * 0.5)
			_e(c, p, Vector2(3.2, 3.0), flower.darkened(0.45), 8)
			_e(c, p, Vector2(2.4, 2.2), flower, 8)
			c._d_circle(p + Vector2(-0.6, -0.6), 0.9, flower.lightened(0.45))


## A flower pot (trapezoid) whose base sits at `base`.
static func _pot(c: DecorItem, base: Vector2, top_w: float, h: float, col: Color) -> void:
	var bw: float = top_w * 0.72
	_poly(c, [base + Vector2(-bw / 2, 0), base + Vector2(-top_w / 2, -h), base + Vector2(top_w / 2, -h), base + Vector2(bw / 2, 0)], col)
	_b(c, base.x - top_w / 2 - 2, base.y - h - 3, top_w + 4, 4, col.lightened(0.12))
	_r(c, base.x + bw * 0.1, base.y - h + 2, top_w * 0.22, h - 3, col.darkened(0.15))


static func _how_many(w: float, each: float) -> int:
	return maxi(1, int(round(w / each)))


# --- temple: sandstone, hieroglyphs, torches, a cat statue, braziers ------------------------------

const SAND := Color("c7a26a")
const SAND_DARK := Color("8a6c43")
const LAPIS := Color("2a5c8a")
const OCHRE_RED := Color("a8432a")
const BASALT := Color("2a2a30")


static func _temple_wall(c: DecorItem, w: float, v: int) -> void:
	var x0: float = -w / 2.0
	_b(c, x0, -54, w, 40, SAND_DARK)
	_r(c, x0 + 2, -52, w - 4, 36, Color("b38f58"))
	_r(c, x0 + 2, -52, w - 4, 2, Color("6a5030"))
	_r(c, x0 + 2, -35, w - 4, 1, Color("7a5e38"))
	var cols: int = maxi(1, int((w - 8) / 11.0))
	var step: float = (w - 8) / float(cols)
	for row in 2:
		for i in cols:
			var p := Vector2(x0 + 4 + step * (i + 0.5), -44.0 + row * 17.0)
			var g: int = (v + i * 7 + row * 3) % 6
			var col: Color = [LAPIS, OCHRE_RED, Color("2f6a4a"), BASALT][(v + i + row) % 4]
			match g:
				0:  # eye
					_e(c, p, Vector2(4.5, 2.2), col, 10)
					c._d_circle(p, 1.3, SAND)
					c._d_line(p + Vector2(0, 2), p + Vector2(-2, 6), col, 1.2)
				1:  # bird
					_e(c, p + Vector2(0, 1), Vector2(3.5, 2.5), col, 10)
					c._d_circle(p + Vector2(3, -2), 1.6, col)
					c._d_line(p + Vector2(-1, 3), p + Vector2(-1, 6), col, 1.0)
				2:  # ankh
					_e(c, p + Vector2(0, -3), Vector2(2.2, 2.6), col, 10)
					_e(c, p + Vector2(0, -3), Vector2(1.0, 1.4), Color("b38f58"), 8)
					c._d_line(p + Vector2(-3.5, 0), p + Vector2(3.5, 0), col, 1.4)
					c._d_line(p, p + Vector2(0, 6), col, 1.4)
				3:  # water
					c._d_polyline(PackedVector2Array([p + Vector2(-4, 0), p + Vector2(-2, -2), p + Vector2(0, 0), p + Vector2(2, -2), p + Vector2(4, 0)]), col, 1.2)
					c._d_polyline(PackedVector2Array([p + Vector2(-4, 3), p + Vector2(-2, 1), p + Vector2(0, 3), p + Vector2(2, 1), p + Vector2(4, 3)]), col, 1.2)
				4:  # sun disc
					c._d_circle(p, 3.2, GOLD)
					c._d_circle(p, 3.2 * 0.5, OCHRE_RED)
				_:  # reed
					c._d_line(p + Vector2(0, 5), p + Vector2(0, -4), col, 1.4)
					_e(c, p + Vector2(1.5, -4), Vector2(2, 1.2), col, 8)


static func _temple_small(c: DecorItem, _w: float, v: int) -> void:
	_glow(c, Vector2(0, -48), 32.0, 0.26)
	_b(c, -3, -36, 6, 12, Color("6a4a2a"))
	_poly(c, [Vector2(-6, -38), Vector2(6, -38), Vector2(4, -32), Vector2(-4, -32)], Color("8a6a3a"))
	var flick: float = float(v % 3)
	_poly(c, [Vector2(-5, -39), Vector2(0, -56 - flick), Vector2(5, -39)], Color("e8742a"), false)
	_poly(c, [Vector2(-3, -39), Vector2(0, -50 - flick), Vector2(3, -39)], Color("ffd35a"), false)


static func _temple_table(c: DecorItem, w: float, v: int) -> void:
	var h: float = w / 2.0
	_shadow(c, h + 4)
	_b(c, -h, -26, w, 26, SAND)
	_r(c, -h, -26, w, 3, SAND.lightened(0.2))
	_r(c, -h + 4, -20, w - 8, 14, SAND_DARK.lightened(0.2))
	_r(c, -h + 6, -15, w - 12, 2, LAPIS)
	_b(c, -h - 3, -30, w + 6, 5, SAND.lightened(0.1))
	if v % 2 == 0:  # a golden bowl with incense
		_eo(c, Vector2(0, -33), Vector2(9, 4), GOLD)
		_e(c, Vector2(0, -34), Vector2(7, 2), GOLD_DARK)
		for i in 3:
			c._d_circle(Vector2(sin(i * 1.7) * 3, -40 - i * 6), 2.5 + i, Color(0.9, 0.88, 0.8, 0.25))
	else:  # a jar and a scarab
		_poly(c, [Vector2(-10, -30), Vector2(-14, -40), Vector2(-11, -50), Vector2(-5, -50), Vector2(-2, -40), Vector2(-6, -30)], Color("d8c49a"))
		_e(c, Vector2(-8, -52), Vector2(4, 3), LAPIS)
		_eo(c, Vector2(8, -33), Vector2(5, 3.5), Color("1f6a5a"))
		c._d_line(Vector2(8, -36), Vector2(8, -30), OUTLINE, 1.0)


static func _temple_side_a(c: DecorItem, _w: float, v: int) -> void:
	# A sitting black cat statue (Bastet) on a plinth, with a gold earring and collar.
	_shadow(c, 14)
	_b(c, -12, -10, 24, 10, SAND)
	_r(c, -12, -10, 24, 2, SAND.lightened(0.2))
	_poly(c, [Vector2(-9, -10), Vector2(-10, -26), Vector2(-6, -40), Vector2(6, -40), Vector2(9, -26), Vector2(10, -10)], BASALT)
	_eo(c, Vector2(0, -46), Vector2(7, 7.5), BASALT)
	_poly(c, [Vector2(-6, -50), Vector2(-5, -60), Vector2(-1, -52)], BASALT)
	_poly(c, [Vector2(6, -50), Vector2(5, -60), Vector2(1, -52)], BASALT)
	_r(c, -7, -40, 14, 2, GOLD)
	c._d_circle(Vector2(5, -44), 1.5, GOLD)
	var eye: Color = Color("6ad08a") if v % 2 == 0 else Color("e8c84a")
	_e(c, Vector2(-3, -47), Vector2(1.6, 1.0), eye, 8)
	_e(c, Vector2(3, -47), Vector2(1.6, 1.0), eye, 8)
	c._d_line(Vector2(9, -14), Vector2(13, -24), BASALT, 3.0)


static func _temple_side_b(c: DecorItem, _w: float, v: int) -> void:
	# A bronze brazier on a tripod with a fire.
	_glow(c, Vector2(0, -60), 48.0, 0.24)
	_shadow(c, 12)
	for s: float in [-1.0, 1.0]:
		c._d_line(Vector2(s * 10, 0), Vector2(s * 4, -36), OUTLINE, 4.0)
		c._d_line(Vector2(s * 10, 0), Vector2(s * 4, -36), Color("8a5a2a"), 2.0)
	c._d_line(Vector2(0, 0), Vector2(0, -36), Color("6a4420"), 2.0)
	_poly(c, [Vector2(-14, -44), Vector2(14, -44), Vector2(9, -34), Vector2(-9, -34)], Color("a86a30"))
	_r(c, -14, -45, 28, 2, GOLD)
	var f: float = float(v % 4)
	_poly(c, [Vector2(-11, -45), Vector2(-6, -60 - f), Vector2(-1, -52), Vector2(3, -68 + f), Vector2(7, -54), Vector2(11, -45)], Color("e8742a"), false)
	_poly(c, [Vector2(-6, -45), Vector2(-2, -56), Vector2(2, -60 + f), Vector2(6, -45)], Color("ffd35a"), false)


# --- liner: portholes, brass lamps, deck benches, life rings, luggage -------------------------------

const BRASS := Color("c9a24a")
const SEA := Color("2f6f96")


static func _liner_wall(c: DecorItem, w: float, v: int) -> void:
	var n: int = _how_many(w, 34.0)
	var step: float = w / float(n)
	for i in n:
		var p := Vector2(-w / 2.0 + step * (i + 0.5), -48)
		c._d_circle(p, 12.0, OUTLINE)
		c._d_circle(p, 11.0, BRASS)
		c._d_circle(p, 8.5, GOLD_DARK)
		c._d_circle(p, 7.5, SEA if (v + i) % 3 != 0 else Color("1c3a5a"))
		c._d_line(p + Vector2(-7, 1), p + Vector2(7, 1), Color("7fb8d8"), 1.0)
		c._d_line(p + Vector2(-4, -3), p + Vector2(-1, -6), Color(1, 1, 1, 0.6), 1.5)
		for k in 4:
			var a: float = float(k) * TAU / 4.0 + 0.785
			c._d_circle(p + Vector2(cos(a), sin(a)) * 9.8, 1.0, GOLD_DARK)


static func _liner_small(c: DecorItem, _w: float, _v: int) -> void:
	_glow(c, Vector2(0, -46), 28.0, 0.22)
	_b(c, -4, -40, 8, 6, BRASS)
	_poly(c, [Vector2(-6, -40), Vector2(-4, -52), Vector2(4, -52), Vector2(6, -40)], Color("f2ead2"))
	_r(c, -5, -53, 10, 2, BRASS)


static func _liner_table(c: DecorItem, w: float, v: int) -> void:
	# A teak deck bench with brass feet and a folded tartan blanket.
	var h: float = w / 2.0
	_shadow(c, h)
	for s: float in [-1.0, 1.0]:
		_b(c, s * (h - 6) - 2, -16, 4, 16, BRASS)
	_b(c, -h, -20, w, 5, WOOD_LIGHT)
	_b(c, -h, -36, w, 4, WOOD_LIGHT)
	_b(c, -h, -29, w, 4, WOOD_LIGHT)
	_r(c, -h, -20, w, 1, WOOD_LIGHT.lightened(0.3))
	var blanket: Color = [Color("8a2a2a"), Color("2a4a7a"), Color("3a6a3a")][v % 3]
	_b(c, h * 0.1, -25, minf(24.0, h * 0.8), 6, blanket)
	_r(c, h * 0.1 + 4, -25, 2, 6, Color(1, 1, 1, 0.35))
	_r(c, h * 0.1, -22, minf(24.0, h * 0.8), 1, Color(1, 1, 1, 0.3))


static func _liner_side_a(c: DecorItem, _w: float, _v: int) -> void:
	# A life ring on a post.
	_shadow(c, 8)
	_b(c, -2, -50, 4, 50, Color("e8e2d2"))
	_b(c, -6, -4, 12, 4, Color("8a8a8a"))
	c._d_circle(Vector2(0, -34), 13.0, OUTLINE)
	c._d_circle(Vector2(0, -34), 12.0, Color("e8e2d2"))
	for k in 4:
		var a0: float = float(k) * TAU / 4.0
		var pts: Array = [Vector2(0, -34)]
		for s in 5:
			var a: float = a0 + float(s) / 4.0 * (TAU / 8.0)
			pts.append(Vector2(0, -34) + Vector2(cos(a), sin(a)) * 12.0)
		c._d_poly(PackedVector2Array(pts), Color("c8302a"))
	c._d_circle(Vector2(0, -34), 6.5, OUTLINE)
	c._d_circle(Vector2(0, -34), 5.5, Color("3a4552"))


static func _liner_side_b(c: DecorItem, _w: float, v: int) -> void:
	# A stack of luggage: a trunk, a suitcase and a hat box.
	_shadow(c, 16)
	var trunk: Color = [Color("6a3a22"), Color("2a3a5a"), Color("5a2a3a")][v % 3]
	_b(c, -15, -18, 30, 18, trunk)
	_r(c, -15, -12, 30, 2, BRASS)
	_r(c, -2, -16, 4, 5, BRASS)
	_b(c, -12, -30, 22, 12, Color("b08a5a"))
	_r(c, -12, -26, 22, 1, WOOD_DARK)
	_b(c, -3, -33, 6, 3, WOOD_DARK)
	_eo(c, Vector2(5, -36), Vector2(8, 3), Color("d8c8b0"))
	_r(c, -3, -46, 16, 10, Color("d8c8b0"))
	_eo(c, Vector2(5, -46), Vector2(8, 3), Color("e8dcc8"))
	_r(c, -3, -42, 16, 2, Color("c8302a"))


# --- garden: climbing roses, flower baskets, stone benches, rose bushes, lamp posts -----------------

static func _garden_wall(c: DecorItem, w: float, v: int) -> void:
	var x0: float = -w / 2.0
	# A white wooden trellis with climbing roses.
	for i in int(w / 10.0) + 1:
		var x: float = x0 + i * 10.0
		c._d_line(Vector2(x, -14), Vector2(minf(x + 36, x0 + w), -14 - minf(36, x0 + w - x)), Color("e8e2d0"), 1.6)
		c._d_line(Vector2(x, -14), Vector2(maxf(x - 36, x0), -14 - minf(36, x - x0)), Color("e8e2d0"), 1.6)
	_r(c, x0, -52, w, 2, Color("e8e2d0"))
	_r(c, x0, -15, w, 2, Color("e8e2d0"))
	var n: int = int(w / 9.0) + 2
	for i in n:
		var p := Vector2(x0 + 4 + (w - 8) * float(i) / float(maxi(1, n - 1)), -22 - float((v * 7 + i * 13) % 26))
		_e(c, p + Vector2(0, 3), Vector2(5, 3.5), LEAF_DARK, 8)
		_e(c, p + Vector2(-2, 4), Vector2(3, 2), LEAF, 8)
	for i in maxi(2, int(w / 13.0)):
		var p := Vector2(x0 + 6 + float((i * 37 + v * 11) % maxi(1, int(w - 12))), -20 - float((i * 19 + v * 5) % 30))
		var col: Color = ROSE if (i + v) % 4 != 0 else Color("f2a0b8")
		_e(c, p, Vector2(3.6, 3.2), col.darkened(0.45), 10)
		_e(c, p, Vector2(2.8, 2.5), col, 10)
		c._d_circle(p + Vector2(-0.7, -0.7), 1.0, col.lightened(0.45))


static func _garden_small(c: DecorItem, _w: float, v: int) -> void:
	# A hanging basket of roses on an iron bracket.
	c._d_line(Vector2(0, -56), Vector2(0, -46), OUTLINE, 2.0)
	c._d_line(Vector2(-7, -44), Vector2(0, -56), Color("3a3a3a"), 1.0)
	c._d_line(Vector2(7, -44), Vector2(0, -56), Color("3a3a3a"), 1.0)
	_poly(c, [Vector2(-9, -44), Vector2(9, -44), Vector2(6, -36), Vector2(-6, -36)], Color("8a6a3a"))
	_bush(c, Vector2(0, -46), 7.0, v, ROSE)
	c._d_line(Vector2(-6, -38), Vector2(-8, -28), LEAF, 1.5)
	c._d_line(Vector2(5, -38), Vector2(7, -30), LEAF, 1.5)


static func _garden_table(c: DecorItem, w: float, v: int) -> void:
	# A stone garden bench; sometimes a pot of roses on it.
	var h: float = w / 2.0
	_shadow(c, h)
	var stone := Color("b8b2a4")
	for s: float in [-1.0, 1.0]:
		_b(c, s * (h - 8) - 5, -16, 10, 16, stone.darkened(0.1))
	_b(c, -h, -22, w, 6, stone)
	_r(c, -h, -22, w, 2, stone.lightened(0.25))
	if v % 2 == 0:
		_pot(c, Vector2(h * 0.4, -22), 12, 9, TERRACOTTA)
		_bush(c, Vector2(h * 0.4, -36), 8.0, v, ROSE)


static func _garden_side_a(c: DecorItem, _w: float, v: int) -> void:
	_shadow(c, 14)
	_pot(c, Vector2(0, 0), 20, 14, TERRACOTTA)
	var col: Color = [ROSE, Color("f2a0b8"), Color("f2e8d8"), Color("e8c84a")][v % 4]
	_bush(c, Vector2(0, -28), 14.0, v, col)


static func _garden_side_b(c: DecorItem, _w: float, _v: int) -> void:
	# A black iron garden lamp post.
	_glow(c, Vector2(0, -78), 44.0, 0.22)
	_shadow(c, 9)
	_b(c, -6, -6, 12, 6, Color("2a2a2a"))
	c._d_line(Vector2(0, -6), Vector2(0, -70), OUTLINE, 4.0)
	c._d_line(Vector2(0, -6), Vector2(0, -70), Color("3a3a3a"), 2.0)
	_poly(c, [Vector2(-7, -70), Vector2(-5, -86), Vector2(5, -86), Vector2(7, -70)], Color("fff0b8"))
	c._d_line(Vector2(0, -70), Vector2(0, -86), Color("2a2a2a"), 1.0)
	_poly(c, [Vector2(-9, -86), Vector2(0, -93), Vector2(9, -86)], Color("2a2a2a"))
	_r(c, -8, -71, 16, 2, Color("2a2a2a"))


# --- casino: marquee signs, red lamps, card tables, slot machines, palms ---------------------------

const FELT := Color("1f6a42")
const CASINO_RED := Color("b0202e")


static func _casino_wall(c: DecorItem, w: float, v: int) -> void:
	var x0: float = -w / 2.0
	_b(c, x0, -56, w, 40, Color("1a0e14"))
	_r(c, x0 + 2, -54, w - 4, 36, Color("2a1420"))
	var bulbs: int = int(w / 8.0)
	for i in bulbs:
		var x: float = x0 + 4 + (w - 8) * float(i) / float(maxi(1, bulbs - 1))
		c._d_circle(Vector2(x, -54), 1.8, Color("ffe9a0") if (i + v) % 2 == 0 else Color("e8a030"))
		c._d_circle(Vector2(x, -18), 1.8, Color("ffe9a0") if (i + v) % 2 == 1 else Color("e8a030"))
	var n: int = clampi(int(w / 22.0), 1, 5)
	var step: float = (w - 12) / float(n)
	for i in n:
		var p := Vector2(x0 + 6 + step * (i + 0.5), -36)
		match (v + i) % 4:
			0:  # 7
				c._d_polyline(PackedVector2Array([p + Vector2(-5, -7), p + Vector2(5, -7), p + Vector2(-1, 8)]), CASINO_RED, 3.0)
			1:  # cherries
				c._d_circle(p + Vector2(-3, 4), 3.2, CASINO_RED)
				c._d_circle(p + Vector2(3, 5), 3.2, CASINO_RED)
				c._d_polyline(PackedVector2Array([p + Vector2(-3, 1), p + Vector2(1, -7), p + Vector2(3, 2)]), LEAF_LIGHT, 1.2)
			2:  # heart
				c._d_circle(p + Vector2(-2.6, -2), 3.2, CASINO_RED)
				c._d_circle(p + Vector2(2.6, -2), 3.2, CASINO_RED)
				_poly(c, [p + Vector2(-5.6, -1), p + Vector2(5.6, -1), p + Vector2(0, 7)], CASINO_RED, false)
			_:  # spade / diamond
				_poly(c, [p + Vector2(0, -7), p + Vector2(5, 0), p + Vector2(0, 7), p + Vector2(-5, 0)], GOLD_LIGHT, false)


static func _casino_small(c: DecorItem, _w: float, _v: int) -> void:
	_glow(c, Vector2(0, -44), 28.0, 0.24, Color(1.0, 0.55, 0.45))
	_b(c, -1.5, -38, 3, 8, GOLD)
	_poly(c, [Vector2(-7, -38), Vector2(-4, -50), Vector2(4, -50), Vector2(7, -38)], Color("c03040"))
	_r(c, -7, -39, 14, 2, GOLD)


static func _casino_table(c: DecorItem, w: float, v: int) -> void:
	# Half a card table against the wall: a wooden rim, green felt, chips and cards.
	var h: float = w / 2.0
	_shadow(c, h + 4)
	for s: float in [-1.0, 1.0]:
		_b(c, s * (h - 8) - 2, -14, 4, 14, WOOD_DARK)
	_e(c, Vector2(0, -22), Vector2(h + 3, 12), OUTLINE, 20)
	_e(c, Vector2(0, -22), Vector2(h + 2, 11), WOOD, 20)
	_e(c, Vector2(0, -23), Vector2(h - 2, 8), FELT, 20)
	for i in 3:
		var x: float = -h * 0.6 + float(i) * h * 0.6
		var chip: Color = [CASINO_RED, Color("2a4a9a"), Color("f2ead8")][(v + i) % 3]
		for k in 2 + (v + i) % 3:
			_eo(c, Vector2(x, -22 - k * 2), Vector2(3, 1.4), chip, 10)
	_b(c, -4, -27, 6, 8, Color("f8f4ea"))
	_b(c, 3, -26, 6, 8, Color("f8f4ea"))
	c._d_circle(Vector2(6, -22), 1.2, CASINO_RED)


static func _casino_side_a(c: DecorItem, _w: float, v: int) -> void:
	# A slot machine.
	_shadow(c, 14)
	var body: Color = [CASINO_RED, Color("2a4a9a"), Color("6a2a8a")][v % 3]
	_b(c, -12, -44, 24, 44, body)
	_r(c, -12, -44, 24, 3, body.lightened(0.3))
	_b(c, -9, -36, 18, 12, Color("f8f4ea"))
	for i in 3:
		var x: float = -6 + i * 6
		_r(c, x - 0.5, -36, 1, 12, Color("b0a890"))
		c._d_circle(Vector2(x, -30), 2.0, [CASINO_RED, GOLD, LEAF][(v + i * 2) % 3])
	_b(c, -9, -20, 18, 4, GOLD)
	_b(c, -10, -12, 20, 8, body.darkened(0.3))
	_eo(c, Vector2(0, -50), Vector2(10, 5), GOLD_LIGHT)
	c._d_line(Vector2(13, -30), Vector2(17, -40), OUTLINE, 3.0)
	c._d_line(Vector2(13, -30), Vector2(17, -40), Color("c0c0c0"), 1.5)
	c._d_circle(Vector2(17, -41), 3.0, CASINO_RED)


static func _casino_side_b(c: DecorItem, _w: float, v: int) -> void:
	# A palm in a brass urn.
	_shadow(c, 12)
	_poly(c, [Vector2(-8, 0), Vector2(-11, -14), Vector2(11, -14), Vector2(8, 0)], GOLD)
	_r(c, -11, -16, 22, 3, GOLD_LIGHT)
	c._d_line(Vector2(0, -16), Vector2(2, -46), Color("6a4a2a"), 4.0)
	for i in 6:
		var a: float = -PI / 2 + (float(i) - 2.5) * 0.55 + float(v % 3) * 0.05
		var tip := Vector2(2, -46) + Vector2(cos(a), sin(a) * 0.6 + 0.25) * 24.0
		var mid := (Vector2(2, -46) + tip) / 2.0 + Vector2(0, -5)
		_poly(c, [Vector2(2, -46), mid + Vector2(0, -3), tip, mid + Vector2(0, 3)], LEAF if i % 2 == 0 else LEAF_LIGHT.darkened(0.15))


# --- theater: show posters, red lamps, velvet benches, costume mannequins, rope barriers -------------

const VELVET := Color("8c1a26")


static func _theater_wall(c: DecorItem, w: float, v: int) -> void:
	var n: int = _how_many(w, 40.0)
	var step: float = w / float(n)
	for i in n:
		var cx: float = -w / 2.0 + step * (i + 0.5)
		var pw: float = minf(step - 6.0, 30.0)
		_b(c, cx - pw / 2 - 2, -58, pw + 4, 44, GOLD)
		var bg: Color = [Color("1a1a2e"), Color("e8d8b0"), Color("2a0e14")][(v + i) % 3]
		_r(c, cx - pw / 2, -56, pw, 40, bg)
		var ink: Color = GOLD_LIGHT if bg.v < 0.5 else CASINO_RED
		# comedy and tragedy masks
		_eo(c, Vector2(cx - 4, -40), Vector2(5.5, 7), Color("f2ead8"))
		_eo(c, Vector2(cx + 4, -36), Vector2(5.5, 7), ink)
		c._d_circle(Vector2(cx - 6, -42), 1.0, OUTLINE)
		c._d_circle(Vector2(cx - 2, -42), 1.0, OUTLINE)
		c._d_polyline(PackedVector2Array([Vector2(cx - 7, -37), Vector2(cx - 4, -35), Vector2(cx - 1, -37)]), OUTLINE, 1.0)
		c._d_circle(Vector2(cx + 2, -38), 1.0, OUTLINE)
		c._d_circle(Vector2(cx + 6, -38), 1.0, OUTLINE)
		c._d_polyline(PackedVector2Array([Vector2(cx + 1, -31), Vector2(cx + 4, -33), Vector2(cx + 7, -31)]), OUTLINE, 1.0)
		_r(c, cx - pw / 2 + 3, -54, pw - 6, 3, ink)
		_r(c, cx - pw / 2 + 5, -23, pw - 10, 2, ink)


static func _theater_small(c: DecorItem, _w: float, _v: int) -> void:
	_glow(c, Vector2(0, -44), 30.0, 0.24, Color(1.0, 0.6, 0.5))
	c._d_polyline(PackedVector2Array([Vector2(0, -30), Vector2(-7, -34), Vector2(-7, -40)]), GOLD, 2.0)
	c._d_polyline(PackedVector2Array([Vector2(0, -30), Vector2(7, -34), Vector2(7, -40)]), GOLD, 2.0)
	for s: float in [-1.0, 1.0]:
		_poly(c, [Vector2(s * 7 - 5, -40), Vector2(s * 7 - 3, -48), Vector2(s * 7 + 3, -48), Vector2(s * 7 + 5, -40)], Color("b8303a"))
	_e(c, Vector2(0, -30), Vector2(3, 4), GOLD, 8)


static func _theater_table(c: DecorItem, w: float, _v: int) -> void:
	# A red velvet bench with gilt legs.
	var h: float = w / 2.0
	_shadow(c, h)
	for s: float in [-1.0, 1.0]:
		c._d_polyline(PackedVector2Array([Vector2(s * (h - 5), -14), Vector2(s * (h - 2), -6), Vector2(s * (h - 5), 0)]), OUTLINE, 4.0)
		c._d_polyline(PackedVector2Array([Vector2(s * (h - 5), -14), Vector2(s * (h - 2), -6), Vector2(s * (h - 5), 0)]), GOLD, 2.0)
	_b(c, -h, -16, w, 4, GOLD)
	_e(c, Vector2(0, -21), Vector2(h, 6), OUTLINE, 16)
	_e(c, Vector2(0, -21), Vector2(h - 1, 5), VELVET, 16)
	_e(c, Vector2(-h * 0.3, -23), Vector2(h * 0.4, 2), VELVET.lightened(0.25), 12)
	for i in 3:
		c._d_circle(Vector2(-h * 0.5 + i * h * 0.5, -21), 1.0, GOLD)


static func _theater_side_a(c: DecorItem, _w: float, v: int) -> void:
	# A dress form with an opera gown.
	_shadow(c, 14)
	_b(c, -1.5, -24, 3, 20, Color("3a2a1e"))
	_b(c, -8, -4, 16, 3, Color("3a2a1e"))
	var gown: Color = [Color("2a4a9a"), Color("1f6a52"), Color("8a2a7a"), Color("c8a030")][v % 4]
	_poly(c, [Vector2(-6, -50), Vector2(6, -50), Vector2(5, -38), Vector2(13, -10), Vector2(-13, -10), Vector2(-5, -38)], gown)
	_poly(c, [Vector2(-5, -38), Vector2(5, -38), Vector2(4, -34), Vector2(-4, -34)], gown.darkened(0.3), false)
	c._d_line(Vector2(-4, -36), Vector2(-9, -12), gown.lightened(0.25), 1.5)
	c._d_line(Vector2(3, -36), Vector2(6, -12), gown.darkened(0.25), 1.5)
	_eo(c, Vector2(0, -54), Vector2(4, 4), Color("e8dcc8"))
	for i in 5:
		c._d_circle(Vector2(-4 + i * 2, -49), 0.9, Color("f2f2f2"))


static func _theater_side_b(c: DecorItem, _w: float, _v: int) -> void:
	# A brass post with a red velvet rope.
	_shadow(c, 8)
	_b(c, -6, -3, 12, 3, GOLD)
	_b(c, -1.5, -34, 3, 31, GOLD)
	c._d_circle(Vector2(0, -36), 3.5, OUTLINE)
	c._d_circle(Vector2(0, -36), 2.6, GOLD_LIGHT)
	c._d_polyline(PackedVector2Array([Vector2(0, -32), Vector2(-8, -24), Vector2(-16, -21)]), OUTLINE, 4.0)
	c._d_polyline(PackedVector2Array([Vector2(0, -32), Vector2(-8, -24), Vector2(-16, -21)]), CASINO_RED, 2.5)
	c._d_polyline(PackedVector2Array([Vector2(0, -32), Vector2(8, -24), Vector2(16, -21)]), OUTLINE, 4.0)
	c._d_polyline(PackedVector2Array([Vector2(0, -32), Vector2(8, -24), Vector2(16, -21)]), CASINO_RED, 2.5)


# --- funhouse: wobbly mirrors, balloons, popcorn carts, high strikers ------------------------------

const MIRROR := Color("c8d6e0")
const FUN_COLOURS: Array[Color] = [Color("e8402a"), Color("f2c230"), Color("3a8ae0"), Color("4ac060"), Color("d04ab0")]


static func _fun_wall(c: DecorItem, w: float, v: int) -> void:
	var x0: float = -w / 2.0
	var top: Array = []
	var bottom: Array = []
	var n: int = int(w / 6.0) + 1
	for i in n + 1:
		var x: float = x0 + w * float(i) / float(n)
		top.append(Vector2(x, -56 + sin(float(i) * 1.3 + v) * 2.5))
		bottom.append(Vector2(x, -16 + sin(float(i) * 1.1 + v * 2) * 2.5))
	bottom.reverse()
	var outline: Array = top + bottom
	_poly(c, outline, Color("d8a62a"))
	var inner: Array = []
	for p: Vector2 in top:
		inner.append(p + Vector2(0, 3))
	for p: Vector2 in bottom:
		inner.append(p + Vector2(0, -3))
	for k: int in [0, inner.size() - 1]:
		inner[k] = (inner[k] as Vector2) + Vector2(3, 0)
	for k: int in [top.size() - 1, top.size()]:
		inner[k] = (inner[k] as Vector2) - Vector2(3, 0)
	c._d_poly(PackedVector2Array(inner), MIRROR)
	# A stretched pink reflection and shine.
	_e(c, Vector2(x0 + w * 0.5, -32), Vector2(minf(w * 0.18, 16), 9), Color(0.93, 0.55, 0.7, 0.6), 14)
	_e(c, Vector2(x0 + w * 0.5, -44), Vector2(minf(w * 0.08, 7), 5), Color(0.93, 0.55, 0.7, 0.6), 12)
	c._d_line(Vector2(x0 + 6, -24), Vector2(x0 + 16, -50), Color(1, 1, 1, 0.55), 2.0)
	c._d_line(Vector2(x0 + w - 12, -22), Vector2(x0 + w - 6, -36), Color(1, 1, 1, 0.4), 1.5)


static func _fun_small(c: DecorItem, _w: float, v: int) -> void:
	# Two balloons tied to a hook.
	for i in 2:
		var col: Color = FUN_COLOURS[(v + i * 2) % FUN_COLOURS.size()]
		var p := Vector2(-5 + i * 10, -50 + i * 3)
		c._d_polyline(PackedVector2Array([Vector2(0, -30), p + Vector2(0, 8), p + Vector2(0, 7)]), Color("e8e2d0"), 1.0)
		_eo(c, p, Vector2(6, 7.5), col)
		_e(c, p + Vector2(-2, -3), Vector2(1.6, 2.4), col.lightened(0.5), 8)
	c._d_circle(Vector2(0, -30), 1.6, OUTLINE)


static func _fun_table(c: DecorItem, w: float, v: int) -> void:
	# A popcorn cart.
	var h: float = minf(w / 2.0, 24.0)
	_shadow(c, h + 2)
	_eo(c, Vector2(-h + 5, -5), Vector2(5, 5), Color("3a3a3a"), 12)
	_eo(c, Vector2(h - 5, -5), Vector2(5, 5), Color("3a3a3a"), 12)
	_b(c, -h, -22, h * 2, 14, Color("e8402a"))
	for i in int(h / 4.0):
		_r(c, -h + 2 + i * 8, -22, 4, 14, Color("f2ead8"))
	_b(c, -h + 2, -40, h * 2 - 4, 18, Color(0.85, 0.92, 1.0, 0.55))
	for i in 10:
		c._d_circle(Vector2(-h + 6 + float((i * 13 + v) % int(h * 2 - 12)), -26 - float((i * 7) % 9)), 2.4, Color("fff2c0"))
	_b(c, -h - 2, -44, h * 2 + 4, 4, Color("e8402a"))
	_poly(c, [Vector2(-h, -44), Vector2(0, -52), Vector2(h, -44)], Color("f2c230"))


static func _fun_side_a(c: DecorItem, _w: float, v: int) -> void:
	# A bunch of balloons on a weight.
	_shadow(c, 8)
	_b(c, -4, -6, 8, 6, Color("6a6a7a"))
	var pts: Array[Vector2] = [Vector2(-9, -64), Vector2(0, -72), Vector2(9, -63), Vector2(-4, -56), Vector2(6, -54)]
	for i in pts.size():
		c._d_line(Vector2(0, -6), pts[i] + Vector2(0, 7), Color("e8e2d0"), 1.0)
	for i in pts.size():
		var col: Color = FUN_COLOURS[(v + i) % FUN_COLOURS.size()]
		_eo(c, pts[i], Vector2(6, 7.5), col)
		_e(c, pts[i] + Vector2(-2, -3), Vector2(1.6, 2.4), col.lightened(0.5), 8)


static func _fun_side_b(c: DecorItem, _w: float, v: int) -> void:
	# A "high striker": a pole with a scale, a bell on top and a pad at the bottom.
	_shadow(c, 12)
	_b(c, -10, -6, 20, 6, Color("e8402a"))
	_b(c, -4, -90, 8, 84, Color("f2ead8"))
	for i in 7:
		_r(c, -4, -84 + i * 11, 8, 4, FUN_COLOURS[(i + v) % FUN_COLOURS.size()])
	c._d_circle(Vector2(0, -94), 6.0, OUTLINE)
	c._d_circle(Vector2(0, -94), 5.0, Color("f2c230"))
	_glow(c, Vector2(0, -94), 18.0, 0.2)
	_b(c, -2, -40 - float(v % 4) * 10, 4, 4, Color("3a3a3a"))


# --- greenhouse: ivy, hanging pots, potting benches, monsteras, cacti --------------------------------

static func _green_wall(c: DecorItem, w: float, v: int) -> void:
	var x0: float = -w / 2.0
	var strands: int = maxi(2, int(w / 12.0))
	for i in strands:
		var x: float = x0 + 4 + (w - 8) * float(i) / float(maxi(1, strands - 1))
		var length: float = 16.0 + float((v * 5 + i * 11) % 30)
		var pts := PackedVector2Array()
		for k in 6:
			pts.append(Vector2(x + sin(float(k) * 1.1 + i) * 2.5, -60 + length * float(k) / 5.0))
		c._d_polyline(pts, LEAF_DARK, 1.5)
		for k in range(1, 6):
			var p: Vector2 = pts[k]
			var s: float = -1.0 if (k + i) % 2 == 0 else 1.0
			_poly(c, [p, p + Vector2(s * 5, -2), p + Vector2(s * 6, 3), p + Vector2(s * 2, 4)], LEAF if k % 2 == 0 else LEAF_LIGHT, false)
		if (i + v) % 3 == 0:
			var f: Vector2 = pts[5] + Vector2(0, 2)
			_e(c, f, Vector2(3, 2.5), Color("e86ab0"), 8)
			c._d_circle(f, 1.0, Color("f8e070"))


static func _green_small(c: DecorItem, _w: float, v: int) -> void:
	# A macrame hanger with a trailing fern.
	c._d_line(Vector2(0, -60), Vector2(-6, -42), Color("e8dcc0"), 1.0)
	c._d_line(Vector2(0, -60), Vector2(6, -42), Color("e8dcc0"), 1.0)
	_pot(c, Vector2(0, -34), 13, 9, Color("e8e2d8") if v % 2 == 0 else TERRACOTTA)
	for i in 5:
		var a: float = PI * 0.15 + float(i) / 4.0 * PI * 0.7
		var tip := Vector2(0, -44) + Vector2(cos(a) * 13, sin(a) * 14 - 2)
		c._d_line(Vector2(0, -44), tip, LEAF, 2.2)
		c._d_circle(tip, 1.6, LEAF_LIGHT)


static func _green_table(c: DecorItem, w: float, v: int) -> void:
	# A potting bench with seedlings and a watering can.
	var h: float = w / 2.0
	_shadow(c, h)
	for s: float in [-1.0, 1.0]:
		_b(c, s * (h - 4) - 2, -18, 4, 18, WOOD_LIGHT)
	_b(c, -h, -22, w, 5, WOOD_LIGHT)
	_r(c, -h, -22, w, 1, WOOD_LIGHT.lightened(0.3))
	_r(c, -h + 4, -8, w - 8, 2, WOOD)
	var pots: int = maxi(1, int((w - 20) / 14.0))
	for i in pots:
		var x: float = -h + 8 + float(i) * 14.0
		_pot(c, Vector2(x, -22), 9, 7, TERRACOTTA)
		c._d_line(Vector2(x, -29), Vector2(x - 3, -36), LEAF, 1.5)
		c._d_line(Vector2(x, -29), Vector2(x + 3, -35 - float((i + v) % 3)), LEAF_LIGHT, 1.5)
	_b(c, h - 14, -32, 10, 9, Color("6a9aaa"))
	c._d_line(Vector2(h - 14, -30), Vector2(h - 20, -36), Color("6a9aaa"), 2.0)


static func _green_side_a(c: DecorItem, _w: float, v: int) -> void:
	# A monstera in a big pot.
	_shadow(c, 14)
	_pot(c, Vector2(0, 0), 20, 16, Color("e8e2d8") if v % 2 == 0 else TERRACOTTA)
	for i in 6:
		var a: float = -PI / 2 + (float(i) - 2.5) * 0.5
		var stem_end := Vector2(0, -16) + Vector2(cos(a) * 18, sin(a) * 26)
		c._d_line(Vector2(0, -16), stem_end, LEAF_DARK, 2.0)
		_eo(c, stem_end, Vector2(9, 7), LEAF if i % 2 == 0 else LEAF_LIGHT.darkened(0.1), 12)
		c._d_line(stem_end + Vector2(-6, 0), stem_end + Vector2(-2, 0), LEAF_DARK, 1.5)
		c._d_line(stem_end + Vector2(2, 1), stem_end + Vector2(6, 1), LEAF_DARK, 1.5)


static func _green_side_b(c: DecorItem, _w: float, v: int) -> void:
	# A tall cactus in a pot, with a flower.
	_shadow(c, 10)
	_pot(c, Vector2(0, 0), 16, 12, TERRACOTTA)
	var cactus := Color("4a8a4a")
	_b(c, -5, -52, 10, 40, cactus)
	_eo(c, Vector2(0, -52), Vector2(5, 4), cactus)
	_b(c, -15, -38, 6, 14, cactus)
	_r(c, -15, -26, 10, 5, cactus)
	_b(c, 9, -44, 6, 16, cactus)
	_r(c, 5, -30, 10, 5, cactus)
	_r(c, -2, -50, 1.5, 36, cactus.darkened(0.25))
	_r(c, 2, -50, 1.5, 36, cactus.lightened(0.2))
	var flower: Color = Color("f06aa0") if v % 2 == 0 else Color("f8c840")
	_e(c, Vector2(0, -57), Vector2(4, 3), flower, 10)
	c._d_circle(Vector2(0, -57), 1.2, Color("fff4c0"))


# --- ice palace: snowflake reliefs, blue lanterns, ice sculptures, snowmen, crystal shards ----------

const ICE := Color("bfe4f5")
const ICE_DEEP := Color("6aa8d0")


static func _snowflake(c: DecorItem, p: Vector2, r: float, col: Color) -> void:
	for k in 6:
		var a: float = float(k) * TAU / 6.0 + PI / 2.0
		var d := Vector2(cos(a), sin(a))
		c._d_line(p, p + d * r, col, 1.6)
		var m: Vector2 = p + d * r * 0.55
		c._d_line(m, m + d.rotated(0.8) * r * 0.3, col, 1.2)
		c._d_line(m, m + d.rotated(-0.8) * r * 0.3, col, 1.2)
	c._d_circle(p, r * 0.18, col)


static func _ice_wall(c: DecorItem, w: float, v: int) -> void:
	var n: int = _how_many(w, 30.0)
	var step: float = w / float(n)
	for i in n:
		var p := Vector2(-w / 2.0 + step * (i + 0.5), -36)
		_glow(c, p, 18.0, 0.18, COLD)
		_snowflake(c, p, 11.0 + float((v + i) % 3), Color("f4fbff"))


static func _ice_small(c: DecorItem, _w: float, _v: int) -> void:
	_glow(c, Vector2(0, -44), 30.0, 0.26, COLD)
	_b(c, -5, -38, 10, 4, Color("e8f4fa"))
	_poly(c, [Vector2(0, -56), Vector2(5, -46), Vector2(0, -38), Vector2(-5, -46)], Color("8ad0f2"))
	_poly(c, [Vector2(0, -54), Vector2(2, -46), Vector2(0, -40)], Color("e8f8ff"), false)


static func _ice_table(c: DecorItem, w: float, v: int) -> void:
	# An ice counter with a small ice swan (or a pile of snowballs).
	var h: float = w / 2.0
	_shadow(c, h)
	_b(c, -h, -22, w, 22, Color(0.75, 0.9, 0.98, 0.9))
	_r(c, -h, -22, w, 3, Color("f4fbff"))
	c._d_line(Vector2(-h + 4, -4), Vector2(-h + 14, -18), Color(1, 1, 1, 0.5), 1.5)
	if v % 2 == 0:
		_poly(c, [Vector2(-10, -24), Vector2(10, -24), Vector2(8, -32), Vector2(-6, -34)], ICE)
		c._d_polyline(PackedVector2Array([Vector2(-4, -32), Vector2(-6, -42), Vector2(-3, -48), Vector2(1, -46)]), OUTLINE, 4.5)
		c._d_polyline(PackedVector2Array([Vector2(-4, -32), Vector2(-6, -42), Vector2(-3, -48), Vector2(1, -46)]), ICE, 3.0)
		_poly(c, [Vector2(2, -30), Vector2(14, -38), Vector2(9, -28)], Color("e8f8ff"))
	else:
		for i in 4:
			_eo(c, Vector2(-8 + i * 5 + (2 if i == 3 else 0), -26 - (5 if i == 3 else 0)), Vector2(3.5, 3.5), Color("f4fbff"), 10)


static func _ice_side_a(c: DecorItem, _w: float, v: int) -> void:
	# A snowman with a top hat and a scarf.
	_shadow(c, 13)
	_eo(c, Vector2(0, -11), Vector2(12, 11), Color("f4fbff"), 18)
	_eo(c, Vector2(0, -30), Vector2(9, 8.5), Color("f4fbff"), 16)
	_eo(c, Vector2(0, -45), Vector2(7, 6.5), Color("f4fbff"), 14)
	var scarf: Color = FUN_COLOURS[v % FUN_COLOURS.size()]
	_r(c, -7, -40, 14, 3, scarf)
	_r(c, 3, -40, 3, 9, scarf)
	c._d_circle(Vector2(-2.5, -47), 1.0, OUTLINE)
	c._d_circle(Vector2(2.5, -47), 1.0, OUTLINE)
	_poly(c, [Vector2(0, -45), Vector2(8, -44), Vector2(0, -43)], Color("f08030"), false)
	for i in 3:
		c._d_circle(Vector2(0, -34 + i * 5), 1.2, OUTLINE)
	_b(c, -7, -53, 14, 2, Color("2a2a2a"))
	_b(c, -4.5, -62, 9, 9, Color("2a2a2a"))
	_r(c, -4.5, -55, 9, 1.5, Color("c62a40"))


static func _ice_side_b(c: DecorItem, _w: float, v: int) -> void:
	# A cluster of glowing ice crystals.
	_glow(c, Vector2(0, -30), 34.0, 0.18, COLD)
	_shadow(c, 12)
	var shards: Array = [[-8, 26, 5], [0, 44, 7], [8, 32, 5], [-3, 20, 4], [12, 18, 4]]
	for s: Array in shards:
		var x: float = s[0]
		var h: float = float(s[1]) + float(v % 3) * 2.0
		var hw: float = s[2]
		_poly(c, [Vector2(x - hw, 0), Vector2(x - hw * 0.8, -h * 0.75), Vector2(x, -h), Vector2(x + hw * 0.8, -h * 0.75), Vector2(x + hw, 0)], ICE_DEEP.lightened(0.25))
		_poly(c, [Vector2(x, -h + 2), Vector2(x + hw * 0.6, -h * 0.72), Vector2(x + hw * 0.6, -2), Vector2(x, -2)], Color("e8f8ff"), false)


# --- warehouse: grimy windows, cage lamps, pallets, barrels, crate stacks -----------------------------

const CRATE := Color("a8804a")


static func _crate(c: DecorItem, x: float, y: float, s: float, v: int) -> void:
	_b(c, x, y - s, s, s, CRATE.darkened(float(v % 3) * 0.08))
	_r(c, x, y - s, s, 2, CRATE.lightened(0.25))
	c._d_line(Vector2(x + 2, y - 2), Vector2(x + s - 2, y - s + 2), CRATE.darkened(0.3), 2.0)
	_r(c, x, y - s * 0.5 - 1, s, 2, CRATE.darkened(0.2))
	if v % 2 == 0:
		_r(c, x + s * 0.3, y - s * 0.8, s * 0.4, 3, Color(0.1, 0.1, 0.1, 0.45))


static func _ware_wall(c: DecorItem, w: float, v: int) -> void:
	# A high factory window with a steel grid and grimy panes.
	var x0: float = -w / 2.0
	_b(c, x0, -58, w, 34, Color("4c565e"))
	var cols: int = maxi(2, int(w / 12.0))
	var pw: float = (w - 4) / float(cols)
	for i in cols:
		for j in 3:
			var pane := Color("7a9aaa").darkened(float((i * 3 + j + v) % 4) * 0.12)
			_r(c, x0 + 2 + i * pw + 1, -56 + j * 10.5 + 1, pw - 2, 9, pane)
	c._d_line(Vector2(x0 + 4, -30), Vector2(x0 + w * 0.4, -54), Color(1, 1, 1, 0.25), 2.0)
	_r(c, x0 - 2, -25, w + 4, 3, Color("8a949c"))


static func _ware_small(c: DecorItem, _w: float, _v: int) -> void:
	_glow(c, Vector2(0, -40), 30.0, 0.24)
	c._d_line(Vector2(0, -56), Vector2(0, -48), OUTLINE, 2.0)
	_poly(c, [Vector2(-8, -42), Vector2(-4, -48), Vector2(4, -48), Vector2(8, -42)], Color("3a5a3a"))
	_e(c, Vector2(0, -39), Vector2(4, 3.5), Color("fff0b8"), 10)
	c._d_line(Vector2(-4, -42), Vector2(-3, -36), Color("3a3a3a"), 1.0)
	c._d_line(Vector2(4, -42), Vector2(3, -36), Color("3a3a3a"), 1.0)


static func _ware_table(c: DecorItem, w: float, v: int) -> void:
	# A pallet with crates on it.
	var h: float = w / 2.0
	_shadow(c, h)
	_b(c, -h, -6, w, 6, Color("8a7048"))
	for i in 3:
		_r(c, -h + 2 + i * (w - 8) / 2.0, -5, 4, 5, Color("5a4a30"))
	var s: float = minf(22.0, w / 2.0 - 2.0)
	_crate(c, -h + 1, -6, s, v)
	if w > 52:
		_crate(c, h - s - 1, -6, s, v + 1)
	if v % 2 == 0:
		_crate(c, -h + 4, -6 - s, s - 4, v + 2)


static func _ware_side_a(c: DecorItem, _w: float, v: int) -> void:
	# Two oil drums.
	_shadow(c, 16)
	for i in 2:
		var x: float = -8 + i * 13
		var col: Color = [Color("2a5a9a"), Color("b0302a"), Color("3a6a3a"), Color("d8a82a")][(v + i) % 4]
		_b(c, x - 6, -26 + i * 2, 12, 24 - i * 2, col)
		_eo(c, Vector2(x, -26 + i * 2), Vector2(6, 2.4), col.lightened(0.15), 12)
		_r(c, x - 6, -18 + i * 2, 12, 1.5, col.darkened(0.3))
		_r(c, x - 6, -9, 12, 1.5, col.darkened(0.3))


static func _ware_side_b(c: DecorItem, _w: float, v: int) -> void:
	# A tower of crates.
	_shadow(c, 14)
	_crate(c, -13, 0, 24, v)
	_crate(c, -11, -24, 20, v + 1)
	if v % 3 != 0:
		_crate(c, -8, -44, 16, v + 2)


# --- library: old maps, green lamps, reading desks, globes, book piles --------------------------------

const PARCHMENT := Color("e6d6a8")
const BANKER_GREEN := Color("2a7a4a")


static func _lib_wall(c: DecorItem, w: float, v: int) -> void:
	# A framed antique map.
	var x0: float = -w / 2.0
	_b(c, x0, -56, w, 40, GOLD_DARK)
	_r(c, x0 + 3, -53, w - 6, 34, PARCHMENT)
	_r(c, x0 + 3, -53, w - 6, 34, Color(0.6, 0.45, 0.2, 0.12))
	var n: int = maxi(1, int(w / 30.0))
	for i in n:
		var cx: float = x0 + 6 + (w - 12) * (float(i) + 0.5) / float(n)
		var pts: Array = []
		for k in 9:
			var a: float = float(k) / 9.0 * TAU
			var r: float = 6.0 + float((v * 3 + i * 5 + k * 7) % 5)
			pts.append(Vector2(cx + cos(a) * r * 1.2, -36 + sin(a) * r * 0.9))
		_poly(c, pts, Color("b8a070"), false)
		c._d_polyline(PackedVector2Array(pts + [pts[0]]), Color("6a5030"), 1.0)
	var rose := Vector2(x0 + w - 10, -26)
	c._d_line(rose + Vector2(0, -6), rose + Vector2(0, 6), Color("8a3a2a"), 1.2)
	c._d_line(rose + Vector2(-6, 0), rose + Vector2(6, 0), Color("8a3a2a"), 1.2)
	c._d_circle(rose, 1.5, Color("8a3a2a"))


static func _lib_small(c: DecorItem, _w: float, _v: int) -> void:
	_glow(c, Vector2(0, -42), 28.0, 0.22)
	_b(c, -1.5, -40, 3, 10, GOLD)
	_e(c, Vector2(0, -44), Vector2(8, 4), OUTLINE, 12)
	_e(c, Vector2(0, -44.5), Vector2(7, 3), BANKER_GREEN, 12)
	_r(c, -7, -43, 14, 1, GOLD)


static func _lib_table(c: DecorItem, w: float, v: int) -> void:
	# A reading desk with a green banker's lamp and an open book.
	var h: float = w / 2.0
	_shadow(c, h)
	_b(c, -h, -24, w, 24, WOOD)
	_r(c, -h + 3, -20, w - 6, 8, WOOD.darkened(0.15))
	c._d_circle(Vector2(0, -16), 1.5, GOLD)
	_b(c, -h - 2, -28, w + 4, 5, WOOD_LIGHT)
	var lx: float = -h * 0.5
	_glow(c, Vector2(lx, -38), 22.0, 0.2)
	_b(c, lx - 4, -30, 8, 2, GOLD)
	c._d_line(Vector2(lx, -30), Vector2(lx, -38), GOLD, 1.5)
	_e(c, Vector2(lx, -40), Vector2(8, 3.5), OUTLINE, 12)
	_e(c, Vector2(lx, -40.5), Vector2(7, 2.5), BANKER_GREEN, 12)
	_poly(c, [Vector2(h * 0.2, -29), Vector2(h * 0.2 + 9, -31), Vector2(h * 0.2 + 18, -29), Vector2(h * 0.2 + 18, -27), Vector2(h * 0.2, -27)], Color("f2ead2"))
	c._d_line(Vector2(h * 0.2 + 9, -31), Vector2(h * 0.2 + 9, -27), Color("8a7a5a"), 1.0)
	if v % 2 == 0 and w > 60:
		_b(c, h - 14, -33, 10, 4, Color("6e1e22"))
		_b(c, h - 13, -37, 9, 4, Color("1f3354"))


static func _lib_side_a(c: DecorItem, _w: float, v: int) -> void:
	# A globe on a wooden stand.
	_shadow(c, 12)
	_b(c, -9, -4, 18, 4, WOOD_DARK)
	c._d_line(Vector2(-6, -4), Vector2(-2, -22), WOOD, 3.0)
	c._d_line(Vector2(6, -4), Vector2(2, -22), WOOD, 3.0)
	c._d_circle(Vector2(0, -36), 13.5, OUTLINE)
	c._d_circle(Vector2(0, -36), 12.5, Color("4a7aa8"))
	_e(c, Vector2(-4 + float(v % 3) * 2, -40), Vector2(5, 4), Color("9aa860"), 10)
	_e(c, Vector2(4, -32), Vector2(4, 5), Color("9aa860"), 10)
	c._d_circle(Vector2(-5, -42), 3.0, Color(1, 1, 1, 0.25))
	c._d_polyline(PackedVector2Array([Vector2(-11, -26), Vector2(-14, -36), Vector2(-11, -46), Vector2(0, -50), Vector2(11, -46)]), GOLD, 1.5)


static func _lib_side_b(c: DecorItem, _w: float, v: int) -> void:
	# Two piles of books.
	_shadow(c, 14)
	for pile in 2:
		var x: float = -12 + pile * 14
		var y: float = 0.0
		for k in 4 + (v + pile) % 3:
			var bw: float = 11.0 + float((v + k * 3 + pile) % 4)
			var col: Color = Color(["6e1e22", "1f3354", "234a32", "a37a28", "5a3a22", "4a2244"][(v + k + pile * 2) % 6])
			_b(c, x - bw / 2 + float((k * 5 + v) % 3) - 1, y - 4, bw, 4, col)
			_r(c, x - bw / 2 + float((k * 5 + v) % 3) - 1, y - 2.5, bw, 1, Color(0.95, 0.9, 0.75, 0.6))
			y -= 5.0


# --- pagoda: hanging scrolls, paper lanterns, tea tables, bonsai, stone lanterns ----------------------

const PAPER := Color("efe8d6")
const INK := Color("1e1a18")
const LANTERN_RED := Color("c8302a")


static func _pagoda_wall(c: DecorItem, w: float, v: int) -> void:
	var n: int = _how_many(w, 30.0)
	var step: float = w / float(n)
	for i in n:
		var cx: float = -w / 2.0 + step * (i + 0.5)
		c._d_line(Vector2(cx, -62), Vector2(cx, -58), INK, 1.0)
		_b(c, cx - 9, -58, 18, 4, Color("6a4a32"))
		_b(c, cx - 8, -54, 16, 38, Color("6a4a5a"))
		_r(c, cx - 6, -52, 12, 33, PAPER)
		match (v + i) % 3:
			0:  # mountains
				_poly(c, [Vector2(cx - 6, -26), Vector2(cx - 2, -36), Vector2(cx + 1, -31), Vector2(cx + 4, -40), Vector2(cx + 6, -26)], Color(0.2, 0.2, 0.25, 0.55), false)
				c._d_circle(Vector2(cx + 3, -46), 2.0, LANTERN_RED)
			1:  # bamboo
				c._d_line(Vector2(cx - 2, -22), Vector2(cx - 1, -50), Color("3a5a3a"), 2.0)
				c._d_line(Vector2(cx - 1, -40), Vector2(cx + 5, -44), Color("3a5a3a"), 1.2)
				c._d_line(Vector2(cx - 1, -32), Vector2(cx - 6, -36), Color("3a5a3a"), 1.2)
			_:  # calligraphy
				c._d_line(Vector2(cx - 3, -48), Vector2(cx + 3, -46), INK, 1.6)
				c._d_line(Vector2(cx, -48), Vector2(cx - 1, -36), INK, 1.6)
				c._d_line(Vector2(cx - 4, -38), Vector2(cx + 4, -32), INK, 1.6)
				c._d_line(Vector2(cx + 2, -30), Vector2(cx - 2, -25), INK, 1.6)
		_r(c, cx + 2, -24, 3, 3, LANTERN_RED)
		_b(c, cx - 9, -17, 18, 3, Color("3a2a1e"))


static func _pagoda_small(c: DecorItem, _w: float, _v: int) -> void:
	_glow(c, Vector2(0, -42), 30.0, 0.26, Color(1.0, 0.6, 0.45))
	c._d_line(Vector2(0, -60), Vector2(0, -54), INK, 1.5)
	_b(c, -4, -55, 8, 2, INK)
	_eo(c, Vector2(0, -44), Vector2(8, 10), LANTERN_RED, 16)
	for k in 3:
		_r(c, -8, -49 + k * 5, 16, 1, Color(0.4, 0.05, 0.05, 0.6))
	_b(c, -4, -35, 8, 2, INK)
	c._d_line(Vector2(0, -33), Vector2(0, -28), Color("f2c230"), 1.5)


static func _pagoda_table(c: DecorItem, w: float, v: int) -> void:
	# A low tea table with a teapot and cups.
	var h: float = w / 2.0
	_shadow(c, h)
	for s: float in [-1.0, 1.0]:
		_b(c, s * (h - 6) - 3, -8, 6, 8, Color("2a1a12"))
	_b(c, -h, -12, w, 5, Color("4a2a1a"))
	_r(c, -h, -12, w, 1, Color("8a5a3a"))
	var pot := Color("5a6a5a") if v % 2 == 0 else Color("8a4a2a")
	_eo(c, Vector2(-4, -18), Vector2(7, 6), pot)
	_b(c, -6, -26, 4, 2, pot.darkened(0.3))
	c._d_line(Vector2(3, -18), Vector2(8, -22), pot, 2.0)
	c._d_polyline(PackedVector2Array([Vector2(-10, -16), Vector2(-14, -20), Vector2(-10, -23)]), pot.darkened(0.2), 1.5)
	for i in 2:
		_b(c, 10 + i * 7, -16, 5, 4, PAPER)


static func _pagoda_side_a(c: DecorItem, _w: float, v: int) -> void:
	# A bonsai in a shallow pot.
	_shadow(c, 14)
	_b(c, -13, -8, 26, 6, Color("3a4a5a"))
	_r(c, -11, -2, 4, 2, Color("2a3440"))
	_r(c, 7, -2, 4, 2, Color("2a3440"))
	c._d_polyline(PackedVector2Array([Vector2(0, -8), Vector2(-3, -16), Vector2(3, -24), Vector2(-2, -32)]), OUTLINE, 5.0)
	c._d_polyline(PackedVector2Array([Vector2(0, -8), Vector2(-3, -16), Vector2(3, -24), Vector2(-2, -32)]), Color("6a4a32"), 3.0)
	c._d_line(Vector2(2, -22), Vector2(10, -26), Color("6a4a32"), 2.0)
	var foliage: Color = LEAF if v % 3 != 0 else Color("e88aa8")
	for p: Vector2 in [Vector2(-4, -34), Vector2(9, -28), Vector2(-10, -24)]:
		_eo(c, p, Vector2(8, 4.5), foliage.darkened(0.2), 12)
		_e(c, p + Vector2(-1, -1), Vector2(6, 3), foliage, 12)


static func _pagoda_side_b(c: DecorItem, _w: float, _v: int) -> void:
	# A stone lantern (toro) with a warm light.
	_glow(c, Vector2(0, -34), 30.0, 0.22)
	_shadow(c, 12)
	var stone := Color("8a8a84")
	_b(c, -10, -6, 20, 6, stone)
	_b(c, -3, -24, 6, 18, stone)
	_b(c, -9, -28, 18, 4, stone)
	_b(c, -7, -40, 14, 12, stone.darkened(0.1))
	_r(c, -4, -38, 8, 8, Color("ffe0a0"))
	_poly(c, [Vector2(-14, -40), Vector2(0, -50), Vector2(14, -40)], stone.lightened(0.1))
	_b(c, -2, -54, 4, 4, stone)


# --- flat floor decals -------------------------------------------------------------------------------

static func _floor_decal(c: DecorItem, theme: StringName, v: int) -> void:
	var r: int = v % 3
	match theme:
		&"temple":  # a drift of sand, or a cracked slab
			if r == 0:
				_crack(c, v, Color(0.15, 0.1, 0.05, 0.5))
			else:
				_e(c, Vector2(0, 0), Vector2(26, 10), Color(0.85, 0.72, 0.48, 0.35), 18)
				_e(c, Vector2(6, -2), Vector2(14, 5), Color(0.9, 0.8, 0.55, 0.35), 14)
		&"liner":  # a coil of rope or a round deck hatch
			if r == 0:
				for k in 3:
					c._d_circle(Vector2.ZERO, 12.0 - k * 4.0, Color("8a7048") if k % 2 == 0 else Color("b8986a"))
				c._d_circle(Vector2.ZERO, 1.5, Color("5a4830"))
			else:
				_b(c, -14, -14, 28, 28, Color("5a3e26"))
				_r(c, -12, -12, 24, 24, Color("6e4c2e"))
				for k in 4:
					c._d_circle(Vector2(-10 + (k % 2) * 20, -10 + (k >> 1) * 20), 1.5, BRASS)
		&"garden":  # a patch of daisies or stepping stones
			if r == 0:
				for k in 3:
					_e(c, Vector2(-14 + k * 14, (k % 2) * 6 - 3), Vector2(7, 5), Color("a8a49a"), 12)
					_e(c, Vector2(-15 + k * 14, (k % 2) * 6 - 4), Vector2(5, 3), Color("c8c4b8"), 10)
			else:
				for k in 9:
					var p := Vector2(float((v * 7 + k * 13) % 40) - 20, float((v * 3 + k * 11) % 24) - 12)
					var col: Color = [Color("f4f0e0"), Color("f8d84a"), ROSE_LIGHT][(k + v) % 3]
					for a in 5:
						c._d_circle(p + Vector2.from_angle(a * TAU / 5.0) * 2.0, 1.4, col)
					c._d_circle(p, 1.0, Color("f0b030"))
		&"casino":  # a dropped card and some chips
			_b(c, -8, -6, 10, 14, Color("f8f4ea"))
			c._d_circle(Vector2(-3, 1), 2.0, CASINO_RED)
			for k in 3:
				_eo(c, Vector2(8 + k * 4, 2 - k * 3), Vector2(3, 1.5), [CASINO_RED, Color("2a4a9a"), GOLD][(v + k) % 3], 10)
		&"theater":  # rose petals thrown on the stage, or a long red carpet runner
			if r == 0:
				_r(c, -30, -12, 60, 24, Color("6a1018"))
				_r(c, -30, -12, 60, 2, GOLD)
				_r(c, -30, 10, 60, 2, GOLD)
			else:
				for k in 8:
					var p := Vector2(float((v * 7 + k * 13) % 44) - 22, float((v * 5 + k * 9) % 26) - 13)
					_e(c, p, Vector2(2.5, 1.6), ROSE if k % 2 == 0 else ROSE_DARK, 8)
		&"funhouse":  # confetti
			for k in 14:
				var p := Vector2(float((v * 7 + k * 13) % 50) - 25, float((v * 5 + k * 11) % 30) - 15)
				_r(c, p.x, p.y, 3, 2, FUN_COLOURS[(k + v) % FUN_COLOURS.size()])
		&"greenhouse":  # a puddle under a sprinkler, or fallen leaves
			if r == 0:
				_e(c, Vector2.ZERO, Vector2(22, 9), Color(0.35, 0.55, 0.6, 0.45), 18)
				_e(c, Vector2(-6, -2), Vector2(6, 2), Color(1, 1, 1, 0.3), 10)
			else:
				for k in 6:
					var p := Vector2(float((v * 7 + k * 13) % 40) - 20, float((v * 5 + k * 9) % 22) - 11)
					_poly(c, [p + Vector2(-4, 0), p + Vector2(0, -2.5), p + Vector2(4, 0), p + Vector2(0, 2.5)], LEAF_LIGHT if k % 2 == 0 else Color("a8a040"), false)
		&"ice":  # a snow drift, or a frozen crack
			if r == 0:
				_crack(c, v, Color(0.85, 0.95, 1.0, 0.7))
			else:
				_e(c, Vector2(0, 2), Vector2(26, 10), Color(0.85, 0.92, 0.97, 0.85), 18)
				_e(c, Vector2(-6, -1), Vector2(15, 6), Color(0.95, 0.98, 1.0, 0.9), 14)
		&"warehouse":  # an oil stain, or a painted floor marking
			if r == 0:
				_e(c, Vector2.ZERO, Vector2(16, 8), Color(0.08, 0.08, 0.1, 0.45), 16)
				_e(c, Vector2(6, 3), Vector2(7, 4), Color(0.08, 0.08, 0.1, 0.4), 12)
			else:
				var yel := Color(0.85, 0.7, 0.12, 0.8)
				_r(c, -24, -24, 48, 4, yel)
				_r(c, -24, 20, 48, 4, yel)
				_r(c, -24, -24, 4, 48, yel)
				_r(c, 20, -24, 4, 48, yel)
		&"library":  # an oriental rug, or loose pages
			if r != 2:
				_r(c, -30, -20, 60, 40, Color("6a1e22"))
				_r(c, -26, -16, 52, 32, Color("8a3a2a"))
				_r(c, -26, -16, 52, 2, Color("d8b450"))
				_r(c, -26, 14, 52, 2, Color("d8b450"))
				_poly(c, [Vector2(0, -12), Vector2(16, 0), Vector2(0, 12), Vector2(-16, 0)], Color("1f3354"), false)
				_poly(c, [Vector2(0, -6), Vector2(8, 0), Vector2(0, 6), Vector2(-8, 0)], Color("d8b450"), false)
				for k in 7:
					_r(c, -30 + k * 9.5, -23, 2, 3, Color("e8dcc0"))
					_r(c, -30 + k * 9.5, 20, 2, 3, Color("e8dcc0"))
			else:
				for k in 3:
					var p := Vector2(-14 + k * 13, float((v + k * 7) % 12) - 6)
					_r(c, p.x - 5, p.y - 6, 10, 12, Color("f2ead2"))
					for l in 3:
						_r(c, p.x - 3, p.y - 3 + l * 3, 6, 1, Color(0.3, 0.3, 0.3, 0.5))
		&"pagoda":  # stepping stones, or cherry blossom petals
			if r == 0:
				for k in 3:
					_e(c, Vector2(-16 + k * 16, (k % 2) * 4 - 2), Vector2(7, 5), Color("6a6a66"), 12)
					_e(c, Vector2(-17 + k * 16, (k % 2) * 4 - 3), Vector2(5, 3), Color("8a8a84"), 10)
			else:
				for k in 10:
					var p := Vector2(float((v * 7 + k * 13) % 48) - 24, float((v * 5 + k * 9) % 28) - 14)
					_e(c, p, Vector2(2.2, 1.5), Color("f2b8c8") if k % 3 != 0 else Color("f8dce4"), 8)


static func _crack(c: DecorItem, v: int, col: Color) -> void:
	var p := Vector2(-18, float(v % 9) - 4)
	var pts := PackedVector2Array([p])
	for k in 6:
		p += Vector2(6.0, float((v * 3 + k * 7) % 9) - 4.0)
		pts.append(p)
	c._d_polyline(pts, col, 1.5)
	c._d_line(pts[3], pts[3] + Vector2(4, 8), col, 1.0)
