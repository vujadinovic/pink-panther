#!/usr/bin/env python3
"""Draws the tile atlas of every map theme: assets/world/themes/<theme>_tiles.png.

Same layout as the museum atlas (tools/generate_tiles_png.gd), so WallsLayer works unchanged:
    (0,0) floor A   (1,0) floor B   (2,0) wall top   (3,0) wall face
    (0,1) floor A + shadow under a wall      (1,1) floor B + shadow
Every texture is seamless (periodic noise, patterns whose period divides 64 px), so long walls and
floors show no tile seams. The props (roses, torches, slot machines ...) are not tiles: they are
drawn by scripts/world/theme_art.gd.

    python3 tools/maps/themes/theme_tiles.py [--sheet out.png]     # all themes (+ a preview sheet)
    python3 tools/maps/themes/theme_tiles.py --only garden
Then: godot --headless --import && godot --headless --script res://tools/maps/themes/build_theme_tilesets.gd
"""

from __future__ import annotations

import argparse
import os
import random

import numpy as np
from PIL import Image

T = 64
REPO = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
OUT_DIR = os.path.join(REPO, "assets", "world", "themes")

YY, XX = np.mgrid[0:T, 0:T]


# --- helpers ----------------------------------------------------------------------------------------
def C(h: str) -> np.ndarray:
	h = h.lstrip("#")
	return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=float)


def lit(c: np.ndarray, f: float) -> np.ndarray:
	return c + (255.0 - c) * f if f > 0 else c * (1.0 + f)


def noise(seed: int, cells: int = 4, octaves: int = 3, sx: float = 1.0, sy: float = 1.0) -> np.ndarray:
	"""Periodic value noise on the 64x64 tile, 0..1. cells = lattice cells per tile (per axis, before sx/sy)."""
	rng = np.random.default_rng(seed)
	out = np.zeros((T, T))
	amp, total = 1.0, 0.0
	for o in range(octaves):
		gx = max(1, int(round(cells * sx * 2 ** o)))
		gy = max(1, int(round(cells * sy * 2 ** o)))
		lat = rng.random((gy, gx))
		u = XX * gx / T
		v = YY * gy / T
		x0 = np.floor(u).astype(int)
		y0 = np.floor(v).astype(int)
		fx = u - x0
		fy = v - y0
		fx = fx * fx * (3 - 2 * fx)
		fy = fy * fy * (3 - 2 * fy)
		x0 %= gx
		y0 %= gy
		x1 = (x0 + 1) % gx
		y1 = (y0 + 1) % gy
		a = lat[y0, x0] * (1 - fx) + lat[y0, x1] * fx
		b = lat[y1, x0] * (1 - fx) + lat[y1, x1] * fx
		out += amp * (a * (1 - fy) + b * fy)
		total += amp
		amp *= 0.5
	return out / total


class Tile:
	def __init__(self, base: np.ndarray) -> None:
		self.a = np.zeros((T, T, 3)) + base

	def tex(self, n: np.ndarray, amount: float, mask: np.ndarray | None = None) -> "Tile":
		f = 1.0 + (n - 0.5) * amount
		if mask is not None:
			f = np.where(mask, f, 1.0)
		self.a *= f[..., None]
		return self

	def blend(self, mask: np.ndarray, color: np.ndarray, alpha: float | np.ndarray = 1.0) -> "Tile":
		m = mask.astype(float) * alpha
		self.a = self.a * (1 - m[..., None]) + color * m[..., None]
		return self

	def rect(self, x: int, y: int, w: int, h: int, color: np.ndarray, alpha: float = 1.0, wrap: bool = True) -> "Tile":
		if wrap:
			xs = [(xx % T) for xx in range(x, x + w)]
			ys = [(yy % T) for yy in range(y, y + h)]
			m = np.zeros((T, T), dtype=bool)
			m[np.ix_(ys, xs)] = True
		else:
			m = (XX >= x) & (XX < x + w) & (YY >= y) & (YY < y + h)
		return self.blend(m, color, alpha)

	def shade_rows(self, y0: int, y1: int, f0: float, f1: float) -> "Tile":
		"""Brightness ramp from f0 at row y0 to f1 at row y1 (multiplies)."""
		for y in range(y0, y1):
			t = (y - y0) / max(1, y1 - y0 - 1)
			self.a[y] *= 1.0 + f0 + (f1 - f0) * t
		return self

	def get(self) -> np.ndarray:
		return np.clip(self.a, 0, 255)


def wrapdist(a: np.ndarray, b: float) -> np.ndarray:
	d = np.abs(a - b)
	return np.minimum(d, T - d)


def blob(cx: float, cy: float, rx: float, ry: float) -> np.ndarray:
	return (wrapdist(XX + 0.5, cx) / rx) ** 2 + (wrapdist(YY + 0.5, cy) / ry) ** 2 <= 1.0


def leaves(t: Tile, rng: random.Random, n: int, dark: np.ndarray, mid: np.ndarray, light: np.ndarray,
		y0: int = 0, y1: int = T, size: tuple = (3.0, 5.5)) -> None:
	"""Many small overlapping leaves, each with a lit top-left and a dark rim (wraps around)."""
	for _ in range(n):
		cx = rng.uniform(0, T)
		cy = rng.uniform(y0, y1)
		r = rng.uniform(*size)
		ry = r * rng.uniform(0.6, 0.9)
		t.blend(blob(cx, cy, r + 0.8, ry + 0.8), dark)
		t.blend(blob(cx, cy, r, ry), mid * rng.uniform(0.88, 1.12))
		t.blend(blob(cx - r * 0.3, cy - ry * 0.35, r * 0.45, ry * 0.4), light, 0.75)


def floor_shadow(tile: np.ndarray, depth: int = 20, strength: float = 0.72) -> np.ndarray:
	out = tile.copy()
	for y in range(depth):
		s = strength * (1.0 - y / depth) ** 1.3
		out[y] = out[y] * (1 - s)
	return out


# --- themes -----------------------------------------------------------------------------------------
# Each theme: floor(variant 0/1) -> array, top() -> array, face() -> array, door colour (for the importer).

def temple_floor(v: int) -> np.ndarray:
	base = C("94784c") if v == 0 else C("8e7349")
	t = Tile(base).tex(noise(11 + v, 5), 0.30).tex(noise(40, 16, 2), 0.12)
	joint = C("43331f")
	for row, off in ((0, 0), (1, 16)):
		y = row * 32
		t.rect(0, y, T, 1, joint)
		t.rect(0, y + 1, T, 1, lit(base, 0.12), 0.6)
		for x in (off, off + 32):
			t.rect(x, y, 1, 32, joint)
			t.rect(x + 1, y, 1, 32, lit(base, 0.10), 0.5)
	rng = random.Random(7 + v)
	for _ in range(30):  # sand grains
		t.rect(rng.randrange(T), rng.randrange(T), 1, 1, C("a88a5a"), 0.5)
	return t.get()


def temple_top() -> np.ndarray:
	t = Tile(C("2e2418")).tex(noise(21, 3), 0.35).tex(noise(22, 12, 2), 0.15)
	for y in (0, 21, 42):
		t.rect(0, y, T, 1, C("1e170f"), 0.5)
	return t.get()


def temple_face() -> np.ndarray:
	base = C("c7a26a")
	t = Tile(base).tex(noise(31, 6), 0.22).tex(noise(32, 20, 2), 0.10)
	mortar = C("8a6c43")
	# cornice: a dark carved band with a bright top edge and a row of small square dentils
	t.rect(0, 0, T, 7, C("8c6b3e"))
	t.rect(0, 0, T, 1, C("e6cf9c"))
	for x in range(2, T, 8):
		t.rect(x, 3, 4, 3, C("b38f58"))
	t.rect(0, 7, T, 1, C("5a4429"))
	courses = [(8, 17), (17, 29), (29, 41), (41, 53)]
	for i, (y0, y1) in enumerate(courses):
		t.rect(0, y1 - 1, T, 1, mortar)
		t.rect(0, y0, T, 1, lit(base, 0.18), 0.7)
		off = (i % 2) * 16
		for x in (off, off + 32):
			t.rect(x, y0, 1, y1 - y0, mortar)
			t.rect(x + 1, y0, 1, y1 - y0, lit(base, 0.15), 0.6)
	t.rect(0, 53, T, 11, C("6a5030"))
	t.rect(0, 53, T, 1, C("a58756"))
	t.rect(0, T - 1, T, 1, C("3c2e1c"))
	return t.get()


def liner_floor(v: int) -> np.ndarray:
	base = C("7a5233") if v == 0 else C("74502f")
	t = Tile(base)
	grain = noise(51 + v, 2, 3, sx=0.5, sy=8)
	t.tex(grain, 0.35)
	rng = random.Random(50 + v)
	for row in range(8):
		y = row * 8
		tint = rng.uniform(-0.08, 0.08)
		t.rect(0, y, T, 8, lit(base, tint), 0.45)
		t.rect(0, y, T, 1, C("2e2016"))
		t.rect(0, y + 1, T, 1, lit(base, 0.15), 0.5)
		x = rng.randrange(T)
		t.rect(x, y, 1, 8, C("2e2016"), 0.8)
	return t.get()


def liner_top() -> np.ndarray:
	t = Tile(C("3b4552")).tex(noise(61, 3), 0.25)
	for y in range(8, T, 16):
		for x in range(8, T, 16):
			t.rect(x, y, 2, 2, C("56616e"))
			t.rect(x + 1, y + 1, 1, 1, C("262d36"))
	t.rect(0, 0, T, 1, C("2a313a"))
	return t.get()


def liner_face() -> np.ndarray:
	t = Tile(C("e2d9c4")).tex(noise(71, 3), 0.08)
	t.rect(0, 0, T, 4, C("9c927e"))
	t.rect(0, 0, T, 1, C("f4efe2"))
	for x in range(4, T, 10):
		t.rect(x, 7, 2, 2, C("b4aa94"))
	t.rect(0, 33, T, 4, C("c9a24a"))
	t.rect(0, 33, T, 1, C("f0d888"))
	t.rect(0, 36, T, 1, C("7a5e24"))
	maho = C("5b2c1c")
	t.rect(0, 37, T, 21, maho)
	g = noise(72, 2, 3, sx=0.5, sy=6)
	t.tex(g, 0.25, (YY >= 37) & (YY < 58))
	for x in (0, 32):
		t.rect(x + 4, 40, 24, 15, lit(maho, -0.18))
		t.rect(x + 4, 40, 24, 1, lit(maho, -0.4))
		t.rect(x + 4, 54, 24, 1, lit(maho, 0.18))
	t.rect(0, 58, T, 6, C("2a1a12"))
	t.rect(0, 58, T, 1, C("7a5e24"))
	return t.get()


def garden_floor(v: int) -> np.ndarray:
	base = C("6a9a46") if v == 0 else C("659443")
	t = Tile(base).tex(noise(81 + v, 4), 0.25)
	rng = random.Random(80 + v)
	for _ in range(260):  # grass blades
		x, y = rng.randrange(T), rng.randrange(T)
		h = rng.randint(2, 4)
		col = lit(base, rng.uniform(0.08, 0.22)) if rng.random() < 0.55 else lit(base, -rng.uniform(0.15, 0.3))
		t.rect(x, y, 1, h, col, 0.8)
	for _ in range(4):  # clover / daisies
		x, y = rng.randrange(T), rng.randrange(T)
		col = C("efe8d0") if rng.random() < 0.6 else C("e9cf5a")
		t.rect(x, y, 2, 2, col, 0.85)
	return t.get()


def garden_top() -> np.ndarray:
	t = Tile(C("0f220f")).tex(noise(91, 4), 0.3)
	leaves(t, random.Random(92), 150, C("0a180a"), C("1b351a"), C("2c5226"))
	return t.get()


def garden_face() -> np.ndarray:
	t = Tile(C("2c5424")).tex(noise(101, 4), 0.25)
	leaves(t, random.Random(102), 170, C("1a3315"), C("33622a"), C("5a8f45"), 0, 58)
	t.shade_rows(0, 10, 0.22, 0.0)
	t.shade_rows(40, 58, 0.0, -0.35)
	t.rect(0, 58, T, 6, C("2a2014"))
	t.rect(0, 58, T, 1, C("15100a"))
	rng = random.Random(103)
	for _ in range(3):  # a few roses in the hedge
		cx, cy = rng.uniform(4, 60), rng.uniform(10, 46)
		t.blend(blob(cx, cy, 2.6, 2.4), C("5e0f18"))
		t.blend(blob(cx, cy, 2.0, 1.8), C("b8233a"))
		t.blend(blob(cx - 0.6, cy - 0.6, 0.9, 0.8), C("e2566a"))
	return t.get()


def casino_floor(v: int) -> np.ndarray:
	base = C("6a1525") if v == 0 else C("651423")
	t = Tile(base).tex(noise(111, 6, 2), 0.12)
	u = (XX + YY) % 16
	w = (XX - YY) % 16
	t.blend((u == 0) | (w == 0), C("4a0d18"))
	cx = ((XX + 8) % 16) - 8
	cy = ((YY + 8) % 16) - 8
	diamond = (np.abs(cx) + np.abs(cy)) <= 3
	t.blend(diamond, C("1f5a52"))
	t.blend((np.abs(cx) + np.abs(cy)) <= 1, C("d8b450"))
	t.blend(((XX % 16) == 0) & ((YY % 16) == 0), C("d8b450"))
	return t.get()


def casino_top() -> np.ndarray:
	t = Tile(C("2a1820")).tex(noise(121, 3), 0.25)
	t.blend((XX + YY) % 16 == 0, C("3a2430"), 0.6)
	return t.get()


def casino_face() -> np.ndarray:
	base = C("1e4636")
	t = Tile(base).tex(noise(131, 4), 0.12)
	gold = C("c9a24a")
	t.rect(0, 0, T, 3, C("3a2016"))
	t.rect(0, 3, T, 2, gold)
	t.rect(0, 3, T, 1, C("f0d888"))
	for cx in (16, 48):  # gold damask: a diamond with dots around it
		for y0 in (16,):
			d = np.abs(XX - cx) / 5.0 + np.abs(YY - y0 - 4) / 9.0 <= 1.0
			t.blend(d, lit(base, 0.25))
			t.blend(np.abs(XX - cx) / 2.0 + np.abs(YY - y0 - 4) / 4.0 <= 1.0, gold, 0.8)
			for dx, dy in ((-8, 4), (8, 4), (0, -8), (0, 16)):
				t.rect(cx + dx, y0 + 4 + dy, 2, 2, gold, 0.7)
	t.rect(0, 38, T, 3, gold)
	t.rect(0, 38, T, 1, C("f0d888"))
	wood = C("3e2216")
	t.rect(0, 41, T, 17, wood)
	t.tex(noise(132, 2, 3, sx=0.5, sy=6), 0.25, (YY >= 41) & (YY < 58))
	for x in (0, 32):
		t.rect(x + 4, 44, 24, 11, lit(wood, -0.2))
		t.rect(x + 4, 54, 24, 1, lit(wood, 0.2))
	t.rect(0, 58, T, 6, C("1a0e0a"))
	t.rect(0, 58, T, 1, gold, 0.7)
	return t.get()


def theater_floor(v: int) -> np.ndarray:
	base = C("5e3a24") if v == 0 else C("593722")
	t = Tile(base)
	half = (XX % 32) < 16
	k = np.where(half, YY + (XX % 16), YY + 15 - (XX % 16))
	board = (k // 6) % 7
	rng = random.Random(140 + v)
	tints = [rng.uniform(-0.12, 0.12) for _ in range(7)]
	f = np.vectorize(lambda b: tints[b])(board)
	t.a *= (1 + f)[..., None]
	t.blend((k % 6) == 0, C("2a180e"))
	t.blend((XX % 16) == 0, C("2a180e"), 0.8)
	t.tex(noise(141 + v, 8, 2), 0.15)
	return t.get()


def theater_top() -> np.ndarray:
	t = Tile(C("2b1218")).tex(noise(151, 3), 0.25)
	return t.get()


def theater_face() -> np.ndarray:
	base = C("8c1a26")
	t = Tile(base)
	fold = 0.78 + 0.32 * (0.5 + 0.5 * np.sin(2 * np.pi * (XX + 0.5) / 16.0))
	t.a *= fold[..., None]
	t.tex(noise(161, 2, 3, sx=1, sy=0.3), 0.12)
	gold = C("c9a046")
	t.rect(0, 0, T, 6, C("6a1018"))
	for cx in range(8, T + 8, 16):  # scalloped valance with gold edging and tassels
		sc = ((wrapdist(XX + 0.5, cx) / 8.0) ** 2 + ((YY - 4) / 7.0) ** 2) <= 1.0
		t.blend(sc & (YY >= 4), C("7a121c"))
		edge = sc & ~((((wrapdist(XX + 0.5, cx) / 7.0) ** 2 + ((YY - 4) / 6.0) ** 2) <= 1.0)) & (YY >= 4)
		t.blend(edge, gold)
		t.rect(cx - 1, 11, 2, 4, gold)
	t.rect(0, 0, T, 2, gold)
	t.rect(0, 0, T, 1, C("f0d888"))
	t.shade_rows(44, 58, 0.0, -0.3)
	t.rect(0, 58, T, 6, C("2a160e"))
	t.rect(0, 58, T, 1, gold, 0.6)
	return t.get()


def funhouse_floor(v: int) -> np.ndarray:
	# Calm, light floor: WallsLayer lays A / B as a checker of whole tiles (one square per tile, low contrast),
	# so the dark wall tops stand out clearly and the floor does not flicker.
	base = C("e4d6bd") if v == 0 else C("c9dccf")
	t = Tile(base).tex(noise(171 + v, 3), 0.06)
	edge = (XX < 1) | (YY < 1)
	t.blend(edge, C("b6a892") if v == 0 else C("a4baac"), 0.5)
	shine = np.clip(1 - np.abs(((XX - YY) % 64) - 20) / 8.0, 0, 1) * 0.04
	t.a = t.a * (1 + shine[..., None])
	return t.get()


def funhouse_top() -> np.ndarray:
	t = Tile(C("2e1a40")).tex(noise(181, 3), 0.25)
	rng = random.Random(182)
	for _ in range(7):
		x, y = rng.randrange(T), rng.randrange(T)
		t.rect(x, y, 1, 1, C("f5e07a"))
		if rng.random() < 0.4:
			t.rect(x - 1, y, 3, 1, C("f5e07a"), 0.5)
			t.rect(x, y - 1, 1, 3, C("f5e07a"), 0.5)
	return t.get()


def funhouse_face() -> np.ndarray:
	red, cream = C("b8242e"), C("eee3cf")
	stripe = (XX // 16) % 2 == 0
	t = Tile(cream)
	t.blend(stripe, red)
	cyl = 0.9 + 0.1 * np.cos(2 * np.pi * ((XX % 32) - 16) / 64.0)
	t.a *= cyl[..., None]
	t.shade_rows(10, 58, 0.04, -0.2)
	t.rect(0, 0, T, 10, C("d8a62a"))
	t.rect(0, 0, T, 1, C("f8e08a"))
	t.rect(0, 9, T, 1, C("7a5410"))
	for cx in range(8, T, 16):
		t.blend(blob(cx, 5, 4.5, 4.5), C("ffe9a0"), 0.35)
		t.blend(blob(cx, 5, 2.6, 2.6), C("fff6d6"))
	t.rect(0, 56, T, 8, C("2a1830"))
	t.rect(0, 56, T, 1, C("d8a62a"))
	return t.get()


def greenhouse_floor(v: int) -> np.ndarray:
	base = C("9a5336") if v == 0 else C("934f33")
	t = Tile(base).tex(noise(191 + v, 5), 0.2)
	rng = random.Random(190 + v)
	for qy in (0, 32):
		for qx in (0, 32):
			t.rect(qx, qy, 32, 32, lit(base, rng.uniform(-0.08, 0.08)), 0.5)
			t.rect(qx + 2, qy + 2, 28, 1, lit(base, 0.18), 0.5)
	grout = C("5c3a2a")
	t.blend((XX % 32 < 2) | (YY % 32 < 2), grout)
	return t.get()


def greenhouse_top() -> np.ndarray:
	t = Tile(C("1d3a24")).tex(noise(201, 4), 0.3)
	leaves(t, random.Random(202), 90, C("12261a"), C("2c5634"), C("4e8a4a"), size=(3.5, 7.0))
	t.blend((XX % 32 < 2) | (YY % 32 < 2), C("d6e2da"), 0.55)
	return t.get()


def greenhouse_face() -> np.ndarray:
	t = Tile(C("27503a")).tex(noise(211, 4), 0.3)
	leaves(t, random.Random(212), 60, C("173424"), C("34683e"), C("5a9a58"), 0, 52, size=(4.0, 8.0))
	glass = C("bfe6dc")
	t.blend(YY < 52, glass, 0.42)
	glare = np.clip(1 - np.abs(((XX + YY) % 32) - 10) / 2.5, 0, 1) * (YY < 52)
	t.blend(glare > 0, C("ffffff"), glare * 0.25)
	frame = C("e4ece6")
	t.rect(0, 0, T, 4, frame)
	t.rect(0, 4, T, 1, C("9aa8a0"))
	for x in (0, 32):
		t.rect(x, 0, 3, 52, frame)
		t.rect(x + 3, 0, 1, 52, C("9aa8a0"))
	t.rect(0, 24, T, 2, frame)
	brick = C("7a3e2c")
	t.rect(0, 52, T, 12, brick)
	t.rect(0, 52, T, 1, frame)
	for row, y in enumerate((53, 58)):
		t.rect(0, y + 4, T, 1, C("4a2418"))
		for x in range((row % 2) * 8, T, 16):
			t.rect(x, y, 1, 5, C("4a2418"))
	return t.get()


def ice_floor(v: int) -> np.ndarray:
	base = C("5d8bad") if v == 0 else C("5886a8")
	t = Tile(base).tex(noise(221 + v, 3), 0.25).tex(noise(222, 14, 2), 0.1)
	rng = random.Random(220 + v)
	for _ in range(3):  # thin cracks
		x, y = rng.uniform(0, T), rng.uniform(0, T)
		ang = rng.uniform(0, np.pi)
		for s in range(rng.randint(12, 26)):
			ang += rng.uniform(-0.5, 0.5)
			x += np.cos(ang)
			y += np.sin(ang)
			t.rect(int(x), int(y), 1, 1, C("b8d8ee"), 0.6)
	frost = noise(223, 6, 3) > 0.62
	t.blend(frost, C("a9cbe2"), 0.25)
	return t.get()


def ice_top() -> np.ndarray:
	t = Tile(C("b3c9db")).tex(noise(231, 3), 0.16)
	t.blend(noise(232, 4, 2) < 0.35, C("9db8d0"), 0.35)
	rng = random.Random(233)
	for _ in range(12):
		t.rect(rng.randrange(T), rng.randrange(T), 1, 1, C("ffffff"))
	return t.get()


def ice_face() -> np.ndarray:
	t = Tile(C("98c8e4"))
	t.shade_rows(6, 58, 0.18, -0.12)
	t.tex(noise(241, 3), 0.15)
	for i, (y0, y1) in enumerate(((6, 22), (22, 40), (40, 58))):
		t.rect(0, y0, T, 1, C("d8eef8"), 0.6)
		off = (i % 2) * 16
		for x in (off, off + 32):
			t.rect(x, y0, 1, y1 - y0, C("d8eef8"), 0.5)
	streak = np.clip(1 - np.abs(((XX * 2 - YY) % 48) - 12) / 2.0, 0, 1)
	t.blend(streak > 0, C("ffffff"), streak * 0.3)
	snow = YY < 5 + 1.5 * np.sin(2 * np.pi * XX / 32.0) + 1.0
	t.blend(snow, C("eef6fb"))
	rng = random.Random(242)
	x = 0
	while x < T:  # icicles hanging from the snow cap
		w = rng.randint(3, 5)
		h = rng.randint(4, 11)
		for k in range(h):
			ww = max(1, int(round(w * (1 - k / h))))
			t.rect(x + (w - ww) // 2, 5 + k, ww, 1, C("e6f4fb"), 0.9)
		x += w + rng.randint(3, 9)
	t.rect(0, 58, T, 6, C("4f7d9e"))
	t.rect(0, 58, T, 1, C("cfe6f3"), 0.6)
	return t.get()


def warehouse_floor(v: int) -> np.ndarray:
	base = C("6a6d6e") if v == 0 else C("666a6b")
	t = Tile(base).tex(noise(251 + v, 3), 0.18).tex(noise(252 + v, 16, 2), 0.14)
	t.blend(noise(253 + v, 2, 2) < 0.3, C("3e4042"), 0.35)
	t.rect(0, 0, T, 1, C("3a3c3e"))
	t.rect(0, 0, 1, T, C("3a3c3e"))
	return t.get()


def warehouse_top() -> np.ndarray:
	t = Tile(C("252a30"))
	rib = 0.9 + 0.12 * np.sin(2 * np.pi * XX / 8.0)
	t.a *= rib[..., None]
	t.tex(noise(261, 3), 0.18)
	return t.get()


def warehouse_face() -> np.ndarray:
	t = Tile(C("7c8993"))
	rib = 0.82 + 0.22 * (0.5 + 0.5 * np.sin(2 * np.pi * (XX + 0.5) / 8.0))
	t.a *= rib[..., None]
	t.tex(noise(271, 3), 0.12)
	rust = (noise(272, 3, 3, sx=1, sy=0.4) * (YY / 54.0)) > 0.45
	t.blend(rust & (YY < 54), C("8a5a34"), 0.45)
	t.rect(0, 0, T, 4, C("4c565e"))
	t.rect(0, 0, T, 1, C("a4b0b8"))
	hz = (YY >= 54)
	yellow = ((XX + YY) // 8) % 2 == 0
	t.blend(hz & yellow, C("d9b21e"))
	t.blend(hz & ~yellow, C("1e1e1e"))
	t.rect(0, 54, T, 1, C("2a2a2a"))
	return t.get()


BOOK_COLOURS = ["6e1e22", "1f3354", "234a32", "a37a28", "5a3a22", "1f4a4a", "4a2244", "8a3a1e", "c2b28a"]


def library_floor(v: int) -> np.ndarray:
	# A deep green carpet with a fine gold-and-red diamond pattern (period 32, seamless).
	base = C("2c4a3a") if v == 0 else C("2a4738")
	t = Tile(base).tex(noise(281 + v, 6, 2), 0.14)
	cx = ((XX + 16) % 32) - 16
	cy = ((YY + 16) % 32) - 16
	ring = np.abs(np.abs(cx) + np.abs(cy) - 10) < 1.0
	t.blend(ring, C("6a5a2a"), 0.7)
	t.blend((np.abs(cx) + np.abs(cy)) <= 2, C("7a2a2a"))
	t.blend(((XX % 32) == 0) & ((YY % 32) == 0), C("b8984a"))
	return t.get()


def library_top() -> np.ndarray:
	t = Tile(C("26180f")).tex(noise(291, 2, 3, sx=0.5, sy=6), 0.25)
	t.rect(0, 0, T, 1, C("24170f"))
	return t.get()


def library_face() -> np.ndarray:
	wood = C("4a2c1a")
	t = Tile(wood).tex(noise(301, 2, 3, sx=0.5, sy=6), 0.2)
	rng = random.Random(302)
	for y0, y1 in ((5, 29), (34, 57)):
		t.rect(0, y0, T, y1 - y0, C("1e120c"))
		x = 3
		while x < T - 3:
			w = rng.randint(3, 6)
			if x + w > T - 3:
				w = T - 3 - x
			h = (y1 - y0) - rng.randint(0, 6)
			col = C(rng.choice(BOOK_COLOURS))
			lean = 0
			t.rect(x, y1 - h, w, h, col, wrap=False)
			t.rect(x, y1 - h, 1, h, lit(col, 0.25), 0.8, wrap=False)
			t.rect(x + w - 1, y1 - h, 1, h, lit(col, -0.35), 0.8, wrap=False)
			if h > 10:
				t.rect(x, y1 - h + 3, w, 1, C("d8b450"), 0.7, wrap=False)
				t.rect(x, y1 - 4, w, 1, C("d8b450"), 0.5, wrap=False)
			x += w + (1 if rng.random() < 0.15 else 0) + lean
		t.rect(0, y1, T, 3 if y1 < 40 else 2, lit(wood, 0.12))
		t.rect(0, y1, T, 1, lit(wood, 0.35))
	t.rect(0, 0, T, 5, lit(wood, 0.1))
	t.rect(0, 0, T, 1, lit(wood, 0.4))
	t.rect(0, 0, 3, T, lit(wood, 0.05))
	t.rect(2, 5, 1, 52, lit(wood, -0.3))
	t.rect(T - 3, 0, 3, T, lit(wood, 0.05))
	t.rect(T - 3, 5, 1, 52, lit(wood, 0.25))
	t.rect(0, 57, T, 7, C("2c1a10"))
	return t.get()


def pagoda_floor(v: int) -> np.ndarray:
	straw = C("8e8150")
	t = Tile(straw)
	if v == 0:  # a horizontal pair of mats
		weave = (YY % 2 == 0)
		t.blend(weave, lit(straw, -0.08))
		for y in (0, 32):
			t.rect(0, y, T, 2, C("3e4a2c"))
			t.rect(0, y + 30, T, 2, C("3e4a2c"))
	else:  # a vertical pair
		weave = (XX % 2 == 0)
		t.blend(weave, lit(straw, -0.08))
		for x in (0, 32):
			t.rect(x, 0, 2, T, C("3e4a2c"))
			t.rect(x + 30, 0, 2, T, C("3e4a2c"))
	t.tex(noise(311 + v, 4), 0.14)
	return t.get()


def pagoda_top() -> np.ndarray:
	t = Tile(C("33373e"))
	for row in range(8):
		y0 = row * 8
		off = (row % 2) * 8
		for cx in range(off, T + 16, 16):
			sc = (((wrapdist(XX + 0.5, cx) / 8.0) ** 2 + ((YY - y0) / 8.0) ** 2) <= 1.0) & (YY >= y0) & (YY < y0 + 8)
			t.blend(sc, C("454a52"))
			t.blend(sc & (YY == y0 + 7), C("23262b"))
	t.tex(noise(321, 3), 0.15)
	return t.get()


def pagoda_face() -> np.ndarray:
	paper = C("e4ddca")
	t = Tile(paper).tex(noise(331, 6), 0.06)
	t.shade_rows(6, 54, 0.04, -0.06)
	wood = C("3b2a1e")
	for x in range(0, T, 16):
		t.rect(x, 6, 1, 48, wood)
	for y in (17, 29, 41):
		t.rect(0, y, T, 1, wood)
	t.rect(0, 0, T, 6, wood)
	t.rect(0, 0, T, 1, C("6a4c36"))
	t.rect(0, 6, T, 1, C("1e140e"))
	t.rect(0, 0, 3, T, C("4a3424"))
	t.rect(T - 1, 0, 1, T, C("1e140e"))
	t.rect(0, 54, T, 10, C("2e2018"))
	t.rect(0, 54, T, 1, C("6a4c36"))
	return t.get()


THEMES = {
	"temple": (temple_floor, temple_top, temple_face),
	"liner": (liner_floor, liner_top, liner_face),
	"garden": (garden_floor, garden_top, garden_face),
	"casino": (casino_floor, casino_top, casino_face),
	"theater": (theater_floor, theater_top, theater_face),
	"funhouse": (funhouse_floor, funhouse_top, funhouse_face),
	"greenhouse": (greenhouse_floor, greenhouse_top, greenhouse_face),
	"ice": (ice_floor, ice_top, ice_face),
	"warehouse": (warehouse_floor, warehouse_top, warehouse_face),
	"library": (library_floor, library_top, library_face),
	"pagoda": (pagoda_floor, pagoda_top, pagoda_face),
}


def atlas(theme: str) -> np.ndarray:
	floor, top, face = THEMES[theme]
	img = np.zeros((2 * T, 4 * T, 4), dtype=np.uint8)
	fa, fb = floor(0), floor(1)
	for (cx, cy), tile in (((0, 0), fa), ((1, 0), fb), ((2, 0), top()), ((3, 0), face()),
			((0, 1), floor_shadow(fa)), ((1, 1), floor_shadow(fb))):
		img[cy * T:(cy + 1) * T, cx * T:(cx + 1) * T, :3] = np.clip(tile, 0, 255).astype(np.uint8)
		img[cy * T:(cy + 1) * T, cx * T:(cx + 1) * T, 3] = 255
	return img


SAMPLE = [
	"########",
	"########",
	"#..##..#",
	"#......#",
	"#......#",
	"###..###",
	"#......#",
	"#......#",
]


def sample(img: np.ndarray) -> np.ndarray:
	"""A small room built from the atlas, the way WallsLayer tiles it (for the preview sheet)."""
	rows = SAMPLE
	out = np.zeros((len(rows) * T, len(rows[0]) * T, 3), dtype=np.uint8)
	for y, row in enumerate(rows):
		for x, ch in enumerate(row):
			if ch == "#":
				below = rows[y + 1][x] if y + 1 < len(rows) else "#"
				cx, cy = (3, 0) if below == "." else (2, 0)
			else:
				a = (x + y) % 2
				shadow = rows[y - 1][x] == "#"
				cx, cy = a, 1 if shadow else 0
			out[y * T:(y + 1) * T, x * T:(x + 1) * T] = img[cy * T:(cy + 1) * T, cx * T:(cx + 1) * T, :3]
	return out


def main() -> int:
	ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	ap.add_argument("--only", help="one theme")
	ap.add_argument("--sheet", help="also write a preview sheet (a small room per theme) to this PNG")
	args = ap.parse_args()
	os.makedirs(OUT_DIR, exist_ok=True)
	names = [args.only] if args.only else list(THEMES)
	samples = []
	for name in names:
		img = atlas(name)
		Image.fromarray(img, "RGBA").save(os.path.join(OUT_DIR, "%s_tiles.png" % name))
		samples.append(sample(img))
		print("wrote assets/world/themes/%s_tiles.png" % name)
	if args.sheet:
		cols = 4
		h, w = samples[0].shape[:2]
		rows = (len(samples) + cols - 1) // cols
		sheet = np.zeros((rows * (h + 8), cols * (w + 8), 3), dtype=np.uint8)
		for i, s in enumerate(samples):
			r, c = divmod(i, cols)
			sheet[r * (h + 8):r * (h + 8) + h, c * (w + 8):c * (w + 8) + w] = s
		Image.fromarray(sheet).resize((sheet.shape[1] // 2, sheet.shape[0] // 2), Image.LANCZOS).save(args.sheet)
		print("sheet:", args.sheet)
	return 0


if __name__ == "__main__":
	raise SystemExit(main())
