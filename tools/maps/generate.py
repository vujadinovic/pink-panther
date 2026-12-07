#!/usr/bin/env python3
"""Procedural map generator (seedable). Follows maps/MAP_RULES.md; every candidate is scored by validate.py.

    python3 tools/maps/generate.py --archetype halls --seed 7 --out maps/candidates/halls_7.map
    python3 tools/maps/generate.py --batch 40 --out-dir maps/candidates --keep 10   # all archetypes, keep the best

How it works (one candidate):
  1. Archetype parameters (size, room count and sizes, room shapes, corridor widths and styles, loop share,
     doors, niches, hazards, mirror symmetry).
  2. Special rooms first: the Panther's and Clouseau's start rooms on the left, the vault on the right.
     Then the other rooms are scattered at random with a rock margin between them (no grid).
  3. Rooms get a shape (rectangle, octagon, ellipse, L, cross, ring around a solid core, hall with pillars,
     a blob of overlapping shapes, a sheared diagonal gallery) and big rooms get cover (pillars, a statue, hedges).
  4. Connections: the Gabriel graph of the room centres (a planar "neighbour" graph), its minimum spanning tree,
     plus extra edges for loops (preferring edges that close big loops). Start rooms and the vault get 2+ links.
  5. Corridors 2-5 tiles wide along an L, a Z, a straight (stair-stepped) diagonal or a curve.
  6. Fix-ups: long straight narrow corridors get a pillar bulge (no lasso alleys), hiding niches are carved off
     rooms, then the tile rules (no 1-tall walls, no 1-wide slits, no crumbs, no sealed pockets).
  7. Mirror maps copy the top half to the bottom (the Panther top-left, Clouseau bottom-left, perfectly fair).
  8. Markers: spawn cells chosen for a fair race, exits for a fair spread of carry times, doors at room entrances,
     lasers across corridors and cameras looking into halls.
"""

from __future__ import annotations

import argparse
import json
import math
import os
import random
import shutil
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import maplib as ml  # noqa: E402
import validate as val  # noqa: E402

REPO = os.path.abspath(os.path.join(HERE, "..", ".."))

ARCHETYPES: dict = {
	# a tight maze: many small rooms, narrow corridors, lots of doors and niches
	"maze": dict(
		W=(92, 100), H=(43, 47), mirror=0.3, rooms=(15, 21), room_w=(5, 11), room_h=(5, 8), gap=3,
		shapes={"rect": 3, "octagon": 2, "L": 3, "cross": 1, "ring": 1, "blob": 1, "diag": 1},
		corr_w={2: 7, 3: 2}, styles={"L": 3, "Z": 3, "diag": 2, "curve": 1}, loop=0.45, doors=0.55,
		niches=(8, 12), features=0.3, lasers=(1, 3), cameras=(1, 2), spawn_room=(8, 6), vault="chamber",
		character="tight maze: small rooms of many shapes, narrow corridors, doors and niches everywhere"),
	# open halls: few big halls with cover, short wide links
	"halls": dict(
		W=(98, 106), H=(45, 49), mirror=0.6, rooms=(5, 7), room_w=(16, 24), room_h=(11, 16), gap=3,
		shapes={"pillared": 4, "octagon": 3, "ellipse": 2, "cross": 1, "blob": 1},
		corr_w={3: 2, 4: 3, 5: 2}, styles={"L": 2, "Z": 1, "diag": 3, "curve": 1}, loop=0.6, doors=0.1,
		niches=(6, 9), features=1.0, lasers=(2, 4), cameras=(3, 5), spawn_room=(9, 7), vault="dais",
		character="open halls: a few big halls full of cover, joined by short wide passages"),
	# a long linear heist: a wide, low map; the diamond is very far
	"linear": dict(
		W=(126, 134), H=(31, 35), mirror=0.0, rooms=(12, 16), room_w=(7, 15), room_h=(5, 9), gap=3,
		shapes={"rect": 2, "octagon": 2, "ellipse": 1, "L": 2, "pillared": 2, "ring": 1, "diag": 1},
		corr_w={2: 3, 3: 4, 4: 1}, styles={"L": 2, "Z": 2, "diag": 2, "curve": 2}, loop=0.5, doors=0.35,
		niches=(6, 10), features=0.6, lasers=(3, 5), cameras=(2, 4), spawn_room=(9, 6), vault="chamber",
		character="long linear heist: two lanes of rooms run the length of a wide map to a far-away vault"),
	# loop-heavy: ring rooms and courtyards around solid cores, many extra links
	"loops": dict(
		W=(96, 104), H=(43, 47), mirror=0.35, rooms=(9, 13), room_w=(10, 17), room_h=(8, 12), gap=3,
		shapes={"ring": 6, "octagon": 1, "ellipse": 1, "pillared": 1, "cross": 1},
		corr_w={2: 3, 3: 4}, styles={"L": 2, "Z": 2, "diag": 2, "curve": 2}, loop=0.85, doors=0.25,
		niches=(5, 9), features=0.5, lasers=(2, 4), cameras=(2, 4), spawn_room=(9, 6), vault="ring",
		character="loop-heavy: rooms wrap around solid cores, so every chase can circle"),
	# gardens: round courtyards, blobs, curving paths
	"gardens": dict(
		W=(98, 104), H=(45, 49), mirror=0.7, rooms=(8, 12), room_w=(10, 18), room_h=(8, 13), gap=3,
		shapes={"ellipse": 4, "blob": 4, "octagon": 2, "ring": 1, "diag": 1},
		corr_w={2: 2, 3: 5, 4: 1}, styles={"curve": 5, "diag": 2, "Z": 1}, loop=0.6, doors=0.15,
		niches=(6, 10), features=0.7, lasers=(2, 3), cameras=(2, 4), spawn_room=(9, 7), vault="dais",
		character="sculpture gardens: round courtyards and blob-shaped lawns linked by winding paths"),
	# arenas: a few very big open spaces with islands of cover to run around (outplay room), wide links
	"arenas": dict(
		W=(102, 112), H=(45, 51), mirror=0.4, rooms=(4, 6), room_w=(22, 32), room_h=(14, 20), gap=3,
		shapes={"arena": 6, "octagon": 1, "ellipse": 1},
		corr_w={3: 3, 4: 3, 5: 2}, styles={"L": 1, "Z": 1, "diag": 3, "curve": 2}, loop=0.7, doors=0.1,
		niches=(6, 9), features=1.0, lasers=(2, 3), cameras=(3, 5), spawn_room=(9, 7), vault="dais",
		character="arenas: very big open spaces with islands of cover to circle and juke around"),
}


def pick(rng: random.Random, weights: dict):
	total = sum(weights.values())
	r = rng.uniform(0, total)
	for k, v in weights.items():
		r -= v
		if r <= 0:
			return k
	return list(weights)[-1]


class Room:
	def __init__(self, x: int, y: int, w: int, h: int, kind: str = "room", shape: str = "rect") -> None:
		self.x, self.y, self.w, self.h = x, y, w, h
		self.kind = kind
		self.shape = shape
		self.cells: list = []

	@property
	def center(self) -> tuple:
		return (self.x + self.w / 2.0, self.y + self.h / 2.0)

	def overlaps(self, o: "Room", gap: int) -> bool:
		return not (self.x + self.w + gap <= o.x or o.x + o.w + gap <= self.x or
			self.y + self.h + gap <= o.y or o.y + o.h + gap <= self.y)


class Gen:
	def __init__(self, archetype: str, seed: int) -> None:
		self.arch = archetype
		self.p = ARCHETYPES[archetype]
		self.seed = seed
		self.rng = random.Random("%s:%d" % (archetype, seed))
		rng = self.rng
		self.W = rng.randint(*self.p["W"])
		self.H = rng.randint(*self.p["H"]) | 1  # odd, so the middle row mirrors onto itself
		self.MID = self.H // 2
		self.mirror = rng.random() < self.p["mirror"]
		self.floor = np.zeros((self.H, self.W), dtype=bool)
		self.protect = np.zeros((self.H, self.W), dtype=bool)  # cells corridors must not carve
		self.keep_floor = np.zeros((self.H, self.W), dtype=bool)  # floor that clean() must not fill (markers)
		self.rooms: list = []
		self.marks: dict = {}  # (x, y) -> symbol
		self.diamond = None
		self.notes: list = []

	# --- painting ---------------------------------------------------------------------------------
	def inside(self, x: int, y: int) -> bool:
		return 1 <= x <= self.W - 2 and 2 <= y <= self.H - 3

	def put(self, x: int, y: int, v: bool = True, force: bool = False) -> None:
		if self.inside(x, y) and (force or not self.protect[y, x]):
			self.floor[y, x] = v

	def rect(self, x: int, y: int, w: int, h: int, v: bool = True, force: bool = False) -> None:
		for yy in range(y, y + h):
			for xx in range(x, x + w):
				self.put(xx, yy, v, force)

	def ellipse(self, cx: float, cy: float, rx: float, ry: float, v: bool = True) -> None:
		for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
			for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
				if ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1.0:
					self.put(x, y, v)

	def brush(self, px: float, py: float, width: int) -> None:
		half = (width - 1) / 2.0
		x0 = int(math.floor(px - half + 0.5))
		y0 = int(math.floor(py - half + 0.5))
		self.rect(x0, y0, width, width)

	# --- room shapes ------------------------------------------------------------------------------
	def paint_room(self, r: Room) -> None:
		rng = self.rng
		x, y, w, h = r.x, r.y, r.w, r.h
		s = r.shape
		if s == "rect":
			self.rect(x, y, w, h)
		elif s == "octagon":
			self.rect(x, y, w, h)
			c = max(2, min(w, h) // 3)
			for i in range(c):
				for j in range(c - i):
					for cx, cy in ((x + j, y + i), (x + w - 1 - j, y + i), (x + j, y + h - 1 - i), (x + w - 1 - j, y + h - 1 - i)):
						self.put(cx, cy, False)
		elif s == "ellipse":
			self.ellipse(x + w / 2.0, y + h / 2.0, w / 2.0, h / 2.0)
		elif s == "L":
			self.rect(x, y, w, h)
			cw, ch = max(3, w // 2), max(3, h // 2)
			if w - cw >= 4 and h - ch >= 4:
				cx = x if rng.random() < 0.5 else x + w - cw
				cy = y if rng.random() < 0.5 else y + h - ch
				self.rect(cx, cy, cw, ch, False)
		elif s == "cross":
			bw, bh = max(3, w // 3 + 1), max(3, h // 3 + 1)
			self.rect(x, y + (h - bh) // 2, w, bh)
			self.rect(x + (w - bw) // 2, y, bw, h)
		elif s == "ring":
			base = rng.choice(["rect", "octagon", "ellipse"])
			r2 = Room(x, y, w, h, r.kind, base)
			self.paint_room(r2)
			t = rng.choice([2, 3, 3, 4])
			iw, ih = w - 2 * t, h - 2 * t
			if iw >= 2 and ih >= 2:
				if base == "ellipse" and rng.random() < 0.5:
					self.ellipse(x + w / 2.0, y + h / 2.0, max(1.5, iw / 2.0), max(1.5, ih / 2.0), False)
				else:
					self.rect(x + t, y + t, iw, ih, False)
			else:
				self.rect(x, y, w, h)
		elif s == "pillared":
			self.rect(x, y, w, h)
			sx, sy = rng.choice([4, 5, 5, 6]), rng.choice([4, 4, 5])
			size = rng.choice([(2, 2), (2, 2), (3, 2), (2, 3)])
			for py in range(y + 2, y + h - 2 - size[1] + 1, sy):
				for px in range(x + 2, x + w - 2 - size[0] + 1, sx):
					self.rect(px, py, size[0], size[1], False)
		elif s == "blob":
			n = rng.randint(2, 3)
			for _ in range(n):
				bw = rng.randint(max(4, w // 2), w)
				bh = rng.randint(max(4, h // 2), h)
				bx = x + rng.randint(0, w - bw)
				by = y + rng.randint(0, h - bh)
				if rng.random() < 0.6:
					self.ellipse(bx + bw / 2.0, by + bh / 2.0, bw / 2.0, bh / 2.0)
				else:
					self.rect(bx, by, bw, bh)
		elif s == "diag":
			# a sheared gallery: each row shifted, so the side walls run diagonally
			bw = max(4, w // 2)
			slope = (w - bw) / max(1, h - 1)
			flip = rng.random() < 0.5
			for i in range(h):
				off = int(round(i * slope))
				if flip:
					off = (w - bw) - off
				self.rect(x + off, y + i, bw, 1)
		elif s == "arena":
			# a big open space (rect / octagon / ellipse) with islands of cover: pillars, blocks and round
			# planters 2-4 tiles across, 4+ tiles apart, so a chase can circle them and break line of sight
			base = rng.choice(["rect", "octagon", "octagon", "ellipse"])
			self.paint_room(Room(x, y, w, h, r.kind, base))
			islands: list = []
			for _ in range(rng.randint(5, 9)):
				for _try in range(30):
					iw, ih = rng.choice([(2, 2), (3, 2), (2, 3), (3, 3), (4, 2), (4, 3), (2, 4)])
					ix = x + rng.randint(4, max(4, w - iw - 4))
					iy = y + rng.randint(3, max(3, h - ih - 3))
					if any(ix < ox + ow + 4 and ox < ix + iw + 4 and iy < oy + oh + 4 and oy < iy + ih + 4
							for ox, oy, ow, oh in islands):
						continue
					islands.append((ix, iy, iw, ih))
					if min(iw, ih) >= 3 and rng.random() < 0.5:
						self.ellipse(ix + iw / 2.0, iy + ih / 2.0, iw / 2.0 + 0.3, ih / 2.0 + 0.3, False)
					else:
						self.rect(ix, iy, iw, ih, False)
					break
		else:
			self.rect(x, y, w, h)

	def add_features(self, r: Room) -> None:
		"""Cover inside a big room: a statue, hedges or scattered display cases (all 2+ tall)."""
		rng = self.rng
		if r.shape in ("ring", "pillared", "diag", "arena") or min(r.w, r.h) < 9 or rng.random() > self.p["features"]:
			return
		x, y, w, h = r.x, r.y, r.w, r.h
		kind = rng.choice(["statue", "hedges", "cases", "cases"])
		if kind == "statue":
			sw, sh = rng.choice([(2, 2), (3, 3), (4, 2), (3, 2)])
			self.rect(x + (w - sw) // 2, y + (h - sh) // 2, sw, sh, False)
		elif kind == "hedges":
			hw = max(3, w // 3)
			for k in range(rng.randint(1, 2)):
				hy = y + 3 + k * max(4, (h - 6) // 2)
				hx = x + rng.randint(3, max(3, w - hw - 3))
				if hy + 2 <= y + h - 3:
					self.rect(hx, hy, hw, 2, False)
		else:
			for _ in range(rng.randint(2, 4)):
				cw, ch = rng.choice([(2, 2), (2, 3), (3, 2)])
				cx = x + rng.randint(3, max(3, w - cw - 3))
				cy = y + rng.randint(3, max(3, h - ch - 3))
				self.rect(cx, cy, cw, ch, False)

	# --- vault ------------------------------------------------------------------------------------
	def paint_vault(self, r: Room) -> tuple:
		"""Paints the vault room; returns the diamond cell. The diamond is always 3+ tiles from any wall
		that could carry an entrance, so the 2-tile keep-out ring never cuts the map."""
		rng = self.rng
		x, y, w, h = r.x, r.y, r.w, r.h
		cx, cy = x + w // 2, y + h // 2
		style = self.p["vault"]
		if style in ("chamber", "ring"):
			if style == "ring":
				self.paint_room(Room(x, y, w, h, "vault", rng.choice(["octagon", "ellipse"])))
				self.rect(x + 2, y + 2, w - 4, h - 4)
			else:
				self.rect(x, y, w, h)
			cw, ch = 13, 11  # chamber walls (outer size): inside 11 x 7, roomy enough for the keep-out ring
			ox, oy = cx - cw // 2, cy - ch // 2
			for yy in range(oy, oy + ch):
				for xx in range(ox, ox + cw):
					edge = yy < oy + 2 or yy >= oy + ch - 2 or xx == ox or xx == ox + cw - 1
					if edge:
						self.put(xx, yy, False, force=True)
						self.protect[yy, xx] = True
			self.marks_later = getattr(self, "marks_later", [])
			door_p = 0.6 if style == "chamber" else 0.0
			# entrances: north + south always (2x2 in the 2-thick walls), west / east (1x3) often
			openings = [(cx - 1, oy, 2, 2), (cx - 1, oy + ch - 2, 2, 2)]
			ns_doors = rng.random() < door_p
			west = style == "ring" or rng.random() < 0.7
			east = style == "ring" or rng.random() < 0.5
			for rect in openings:
				self.rect(*rect, True, force=True)
				if ns_doors:
					self.marks_later.append(("D", rect))
			for flag, rect in ((west, (ox, cy - 1, 1, 3)), (east, (ox + cw - 1, cy - 1, 1, 3))):
				if flag:
					self.rect(*rect, True, force=True)
					if rng.random() < door_p:
						self.marks_later.append(("D", rect))
			for yy in range(oy - 1, oy + ch + 1):  # keep corridors out of the chamber's surroundings too
				for xx in range(ox - 1, ox + cw + 1):
					if self.inside(xx, yy):
						self.protect[yy, xx] = True
		else:  # dais: an open hall, four pillars around the diamond
			shape = rng.choice(["octagon", "ellipse", "rect"])
			self.paint_room(Room(x, y, w, h, "vault", shape))
			for dx, dy in ((-4, -4), (3, -4), (-4, 3), (3, 3)):
				self.rect(cx + dx, cy + dy, 2, 2, False, force=True)
				for yy in range(cy + dy, cy + dy + 2):
					for xx in range(cx + dx, cx + dx + 2):
						self.protect[yy, xx] = True
			self.rect(cx - 2, cy - 2, 5, 5, True, force=True)
		self.rect(cx - 1, cy - 1, 3, 3, True, force=True)
		return (cx, cy)

	# --- layout -----------------------------------------------------------------------------------
	def place_rooms(self) -> None:
		rng, p = self.rng, self.p
		W, H = self.W, self.H
		top_limit = self.MID if self.mirror else H - 3
		# Panther's start room: top-left; Clouseau's: bottom-left (the mirror image in a mirror map)
		sw, sh = p["spawn_room"]
		sw += rng.randint(-1, 2)
		sh += rng.randint(-1, 1)
		ps = Room(2 + rng.randint(0, 3), 2 + rng.randint(0, 2), sw, sh, "spawn_p", rng.choice(["rect", "octagon", "L", "rect"]))
		self.rooms.append(ps)
		if not self.mirror:
			cw = sw + rng.randint(-1, 1)
			ch = sh + rng.randint(-1, 1)
			cs = Room(2 + rng.randint(0, 6), H - 3 - ch - rng.randint(0, 2), cw, ch, "spawn_c", rng.choice(["rect", "octagon", "L", "rect"]))
			self.rooms.append(cs)
		# the vault: right side
		vw = {"chamber": 21, "ring": 23, "dais": 15}[p["vault"]] + rng.randint(0, 3)
		vh = {"chamber": 17, "ring": 19, "dais": 13}[p["vault"]] + rng.randint(0, 1) * 2
		vh |= 1
		vx = W - 2 - vw - rng.randint(1, 4)
		vy = self.MID - vh // 2 if self.mirror else rng.randint(max(3, H // 2 - vh // 2 - 6), min(H - 3 - vh, H // 2 - vh // 2 + 6))
		vault = Room(vx, vy, vw, vh, "vault", p["vault"])
		self.rooms.append(vault)
		# the rest, scattered
		want = rng.randint(*p["rooms"])
		if self.mirror:
			want = (want + 1) // 2 + 1
		tries = 0
		while len(self.rooms) < want + 3 and tries < 4000:
			tries += 1
			w = rng.randint(*p["room_w"])
			h = rng.randint(*p["room_h"])
			x = rng.randint(2, W - 3 - w)
			ymax = (top_limit - 1) if not self.mirror else self.MID + h // 2  # mirror rooms may cross the middle row
			if ymax - h < 2:
				continue
			y = rng.randint(2, max(2, min(ymax - h, H - 3 - h)))
			shape = pick(rng, p["shapes"])
			if shape in ("ring", "pillared", "arena") and min(w, h) < 8:
				shape = "octagon"
			r = Room(x, y, w, h, "room", shape)
			if self.mirror and y + h > self.MID + 1:
				# a room that crosses the middle row must be centred on it, or the mirror cuts it oddly
				r.y = self.MID - h // 2
				r.h = h | 1
			if any(r.overlaps(o, p["gap"]) for o in self.rooms):
				continue
			self.rooms.append(r)
		for r in self.rooms:
			if r.kind == "vault":
				self.diamond = self.paint_vault(r)
			else:
				self.paint_room(r)
				if r.kind == "room":
					self.add_features(r)

	def connect(self) -> None:
		rng, p = self.rng, self.p
		rooms = self.rooms
		n = len(rooms)
		cs = [r.center for r in rooms]
		edges = []
		for i in range(n):
			for j in range(i + 1, n):
				mx, my = (cs[i][0] + cs[j][0]) / 2, (cs[i][1] + cs[j][1]) / 2
				rad2 = ((cs[i][0] - cs[j][0]) ** 2 + (cs[i][1] - cs[j][1]) ** 2) / 4
				# Gabriel graph, slightly relaxed (0.85) so near-colinear neighbours still link
				if all((cs[k][0] - mx) ** 2 + (cs[k][1] - my) ** 2 >= rad2 * 0.85 for k in range(n) if k not in (i, j)):
					edges.append((math.dist(cs[i], cs[j]), i, j))
		edges.sort()
		parent = list(range(n))

		def find(a: int) -> int:
			while parent[a] != a:
				parent[a] = parent[parent[a]]
				a = parent[a]
			return a
		chosen, rest = [], []
		for e in edges:
			a, b = find(e[1]), find(e[2])
			if a != b:
				parent[a] = b
				chosen.append(e)
			else:
				rest.append(e)
		adj = {i: set() for i in range(n)}
		for _, i, j in chosen:
			adj[i].add(j)
			adj[j].add(i)

		def hops(a: int, b: int) -> int:
			seen, frontier, d = {a}, [a], 0
			while frontier:
				d += 1
				nxt = []
				for u in frontier:
					for v in adj[u]:
						if v == b:
							return d
						if v not in seen:
							seen.add(v)
							nxt.append(v)
				frontier = nxt
			return 99
		rng.shuffle(rest)
		for e in rest:
			_, i, j = e
			if e[0] > 60:
				continue
			prob = p["loop"] if hops(i, j) >= 3 else p["loop"] * 0.35
			if rng.random() < prob:
				chosen.append(e)
				adj[i].add(j)
				adj[j].add(i)
		# start rooms and the vault need two links (two ways out / in)
		for idx, r in enumerate(rooms):
			need = 3 if r.kind == "vault" else (2 if r.kind.startswith("spawn") else 1)
			cands = sorted((math.dist(cs[idx], cs[k]), k) for k in range(n) if k != idx and k not in adj[idx])
			while len(adj[idx]) < need and cands:
				d, k = cands.pop(0)
				if rooms[k].kind.startswith("spawn") and r.kind.startswith("spawn"):
					continue
				chosen.append((d, idx, k))
				adj[idx].add(k)
				adj[k].add(idx)
		self.edges = [(i, j) for _, i, j in chosen]
		for i, j in self.edges:
			self.corridor(rooms[i], rooms[j])

	def room_cells(self, r: Room) -> list:
		cells = []
		for y in range(r.y, r.y + r.h):
			for x in range(r.x, r.x + r.w):
				if self.inside(x, y) and self.floor[y, x] and not self.protect[y, x]:
					cells.append((x, y))
		return cells or [(int(r.center[0]), int(r.center[1]))]

	def corridor(self, a: Room, b: Room) -> None:
		rng, p = self.rng, self.p
		ca, cb = a.center, b.center
		ac = min(self.room_cells(a), key=lambda c: (c[0] - cb[0]) ** 2 + (c[1] - cb[1]) ** 2)
		bc = min(self.room_cells(b), key=lambda c: (c[0] - ac[0]) ** 2 + (c[1] - ac[1]) ** 2)
		# start a little inside each room so the mouth is clean
		ax, ay = ac[0] + 0.5 + (ca[0] - ac[0]) * 0.15, ac[1] + 0.5 + (ca[1] - ac[1]) * 0.15
		bx, by = bc[0] + 0.5 + (cb[0] - bc[0]) * 0.15, bc[1] + 0.5 + (cb[1] - bc[1]) * 0.15
		width = pick(rng, p["corr_w"])
		style = pick(rng, p["styles"])
		length = math.dist((ax, ay), (bx, by))
		if style == "L" and length > 16:
			style = rng.choice(["Z", "diag", "curve"])
		if style == "L":
			pts = [(ax, ay), (bx, ay), (bx, by)] if rng.random() < 0.5 else [(ax, ay), (ax, by), (bx, by)]
		elif style == "Z":
			if abs(bx - ax) > abs(by - ay):
				mx = ax + (bx - ax) * rng.uniform(0.3, 0.7)
				pts = [(ax, ay), (mx, ay), (mx, by), (bx, by)]
			else:
				my = ay + (by - ay) * rng.uniform(0.3, 0.7)
				pts = [(ax, ay), (ax, my), (bx, my), (bx, by)]
		elif style == "diag":
			pts = [(ax, ay), (bx, by)]
		else:
			nx, ny = -(by - ay), (bx - ax)
			nl = math.hypot(nx, ny) or 1.0
			off = rng.uniform(-0.3, 0.3) * length
			mx, my = (ax + bx) / 2 + nx / nl * off, (ay + by) / 2 + ny / nl * off
			pts = self.catmull([(ax, ay), (mx, my), (bx, by)])
		self.polyline(pts, width)

	@staticmethod
	def catmull(points: list) -> list:
		pts = [points[0]] + list(points) + [points[-1]]
		out = []
		for i in range(1, len(pts) - 2):
			p0, p1, p2, p3 = pts[i - 1], pts[i], pts[i + 1], pts[i + 2]
			steps = max(2, int(math.dist(p1, p2) * 2))
			for s in range(steps + 1):
				t = s / steps
				t2, t3 = t * t, t * t * t
				out.append(tuple(0.5 * ((2 * p1[k]) + (-p0[k] + p2[k]) * t + (2 * p0[k] - 5 * p1[k] + 4 * p2[k] - p3[k]) * t2
					+ (-p0[k] + 3 * p1[k] - 3 * p2[k] + p3[k]) * t3) for k in range(2)))
		return out

	def polyline(self, pts: list, width: int) -> None:
		for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
			n = max(1, int(math.dist((x0, y0), (x1, y1)) * 3))
			for i in range(n + 1):
				t = i / n
				self.brush(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, width)

	# --- fix-ups ----------------------------------------------------------------------------------
	def break_alleys(self) -> None:
		"""A straight narrow corridor of 14+ tiles is a lasso alley: put a bulge with a pillar in its middle."""
		walk = self.floor
		H, W = walk.shape
		wall = ~walk
		for horizontal in (True, False):
			a = wall if horizontal else wall.T
			f = walk if horizontal else walk.T
			hh, ww = f.shape
			for y in range(2, hh - 2):
				run = 0
				for x in range(ww + 1):
					narrow = x < ww and f[y, x] and (a[y - 1:y + 1, x].any() or a[max(0, y - 2), x] or a[min(hh - 1, y + 2), x] or a[min(hh - 1, y + 3), x]) \
						and any(a[max(0, y - k), x] for k in (1, 2, 3)) and any(a[min(hh - 1, y + k), x] for k in (1, 2, 3))
					if narrow:
						run += 1
						continue
					if run >= val.ALLEY_LEN:
						mx = x - run // 2
						if horizontal:
							self.bulge(mx, y, True)
						else:
							self.bulge(y, mx, False)
					run = 0

	def bulge(self, x: int, y: int, horizontal: bool) -> None:
		if self.protect[max(0, y - 4):y + 5, max(0, x - 4):x + 5].any():
			return
		if horizontal:
			self.rect(x - 3, y - 3, 7, 7)
			self.rect(x - 1, y - 1, 2, 2, False)
		else:
			self.rect(x - 3, y - 3, 7, 7)
			self.rect(x - 1, y - 1, 2, 2, False)

	def add_niches(self) -> None:
		"""Hiding niches: a 2-wide shaft into the rock, then a 2-wide turn sideways at its end (the bend
		hides whoever stands in it). Vertical shafts are 4 deep so the rock under the turn stays 2 tall."""
		rng = self.rng
		want = rng.randint(*self.p["niches"])
		made, tries = 0, 0
		H, W = self.floor.shape
		limit_y = self.MID - 1 if self.mirror else H - 3
		while made < want and tries < 4000:
			tries += 1
			x, y = rng.randint(2, W - 4), rng.randint(3, limit_y)
			dx, dy = rng.choice(ml.DIRS4)
			side = rng.choice([-1, 1])
			if dy:
				if not (self.floor[y, x] and self.floor[y, x + 1]):
					continue
				depth = 4
				shaft = [(x + t, y + dy * k) for k in range(1, depth + 1) for t in (0, 1)]
				ey = y + dy * depth
				turn = [(x + 1 + k if side > 0 else x - k, yy) for k in range(1, 4) for yy in (ey, ey - dy)]
			else:
				if not (self.floor[y, x] and self.floor[y + 1, x]):
					continue
				depth = 3
				shaft = [(x + dx * k, y + t) for k in range(1, depth + 1) for t in (0, 1)]
				ex = x + dx * depth
				turn = [(xx, y + 1 + k if side > 0 else y - k) for k in range(1, 4) for xx in (ex, ex - dx)]
			pocket = shaft + turn
			if not all(self.inside(cx, cy) and cy <= limit_y + 1 for cx, cy in pocket):
				continue
			ok = True
			for cx, cy in pocket:
				for mx in range(-2, 3):
					for my in range(-2, 3):
						qx, qy = cx + mx, cy + my
						if not (0 <= qx < W and 0 <= qy < H):
							continue
						if self.protect[qy, qx]:
							ok = False
						# floor near the pocket is only allowed on the room side of the mouth
						if self.floor[qy, qx] and (qx - x) * dx + (qy - y) * dy > 0:
							ok = False
				if not ok:
					break
			if not ok:
				continue
			for cx, cy in pocket:
				self.put(cx, cy)
			made += 1
		self.notes.append("niches %d" % made)

	def is_wall(self, x: int, y: int) -> bool:
		return not (0 <= x < self.W and 0 <= y < self.H) or not self.floor[y, x]

	def clean(self) -> None:
		"""Tile rules until nothing changes: 1-tall walls -> floor, 1-wide floor slits -> wall, wall crumbs
		(fewer than 4 cells, not on the border) -> floor. All decisions on the unchanged grid (mirror-safe)."""
		for _ in range(200):
			f = self.floor
			wall = ~f
			up = np.pad(wall, 1, constant_values=True)
			N, S = up[:-2, 1:-1], up[2:, 1:-1]
			Wd, E = up[1:-1, :-2], up[1:-1, 2:]
			thin = wall & ~N & ~S
			slit = f & ((Wd & E) | (N & S))
			slit &= ~self.protect & ~self.keep_floor
			thin &= ~self.protect
			changed = False
			inner = np.zeros_like(f)
			inner[2:self.H - 2, 1:self.W - 1] = True
			# a notch (a 1-tall wall bridging two walls) would flip-flop between wall and slit:
			# thicken it to 2 tiles instead (the cell below, or above if that one must stay floor)
			notch = thin & Wd & E & inner
			if notch.any():
				for y, x in zip(*np.nonzero(notch)):
					order = (y + 1, y - 1)
					if self.mirror:
						# mirror-safe: thicken toward the middle row (both ways on the middle row itself)
						order = (y + 1,) if y < self.MID else ((y - 1,) if y > self.MID else (y - 1, y + 1))
					for ty in order:
						if 2 <= ty < self.H - 2 and not self.keep_floor[ty, x] and not self.protect[ty, x]:
							self.floor[ty, x] = False
							if not self.mirror or y != self.MID:
								break
				thin &= ~notch
				changed = True
			if (thin & inner).any():
				self.floor = self.floor | (thin & inner)
				changed = True
			if (slit & inner).any():
				self.floor = self.floor & ~(slit & inner)
				changed = True
			lab, n = ml.label(~self.floor)
			for i in range(1, n + 1):
				cells = lab == i
				if cells.sum() < 4 and not (cells[:2, :].any() or cells[-2:, :].any() or cells[:, 0].any() or cells[:, -1].any()) \
						and not (cells & self.protect).any():
					self.floor |= cells
					changed = True
			if not changed:
				return
		self.notes.append("clean did not settle")

	def do_mirror(self) -> None:
		for y in range(self.MID + 1, self.H):
			self.floor[y] = self.floor[self.H - 1 - y]
			self.protect[y] = self.protect[self.H - 1 - y]

	def keep_reachable(self, start: tuple) -> None:
		lab, _ = ml.label(self.floor)
		keep = lab == lab[start[1], start[0]]
		self.floor &= keep

	# --- markers ----------------------------------------------------------------------------------
	def clear3(self, x: int, y: int) -> bool:
		return self.floor[y - 1:y + 2, x - 1:x + 2].all() and not any((x + dx, y + dy) in self.marks
			for dx in range(-1, 2) for dy in range(-1, 2))

	def place_markers(self) -> bool:
		rng = self.rng
		walk = self.floor.copy()
		D = self.diamond
		dD = ml.dijkstra(walk, D)
		spawn_p = next(r for r in self.rooms if r.kind == "spawn_p")
		cells_p = [c for c in self.room_cells(spawn_p) if self.clear3(*c) and np.isfinite(dD[c[1], c[0]])]
		if not cells_p:
			return False
		opaque = ~walk
		if self.mirror:
			best = None
			for c in cells_p:
				m = (c[0], self.H - 1 - c[1])
				if m[1] - c[1] < 6 or ml.can_see(opaque, c, m):
					continue
				score = dD[c[1], c[0]] + rng.random()
				if best is None or score > best[0]:
					best = (score, c, m)
			if best is None:
				return False
			P, C = best[1], best[2]
		else:
			spawn_c = next(r for r in self.rooms if r.kind == "spawn_c")
			cells_c = [c for c in self.room_cells(spawn_c) if self.clear3(*c) and np.isfinite(dD[c[1], c[0]])]
			if not cells_c:
				return False
			best = None
			for c in rng.sample(cells_p, min(40, len(cells_p))):
				tp = dD[c[1], c[0]] / ml.PANTHER_SPEED
				for k in rng.sample(cells_c, min(40, len(cells_c))):
					tc = dD[k[1], k[0]] / ml.CLOUSEAU_SPEED
					score = -abs(tc / tp - 1.12) * 10 + tp * 0.02
					if best is None or score > best[0]:
						best = (score, c, k)
			P, C = best[1], best[2]
			if ml.can_see(opaque, P, C):
				return False
		self.marks[P] = "P"
		self.marks[C] = "C"
		self.marks[D] = "$"
		return self.place_exits(P, C, dD)

	def exit_candidates(self) -> list:
		H, W = self.floor.shape
		f = self.floor
		out = []
		for y in range(3, H - 4):
			for x in range(2, W - 3):
				if not f[y:y + 2, x:x + 2].all():
					continue
				against = (not f[y - 1, x:x + 2].any() and f[y + 2:y + 4, x:x + 2].all()) or \
					(not f[y + 2, x:x + 2].any() and f[y - 2:y, x:x + 2].all()) or \
					(not f[y:y + 2, x - 1].any() and f[y:y + 2, x + 2:x + 4].all()) or \
					(not f[y:y + 2, x + 2].any() and f[y:y + 2, x - 2:x].all())
				if not against:
					continue
				# not inside a narrow corridor: the 4x4 around it must be mostly floor
				if f[max(0, y - 1):y + 3, max(0, x - 1):x + 3].sum() < 11:
					continue
				if any(abs(mx - x - 0.5) < 3 and abs(my - y - 0.5) < 3 for (mx, my) in self.marks):
					continue
				if self.protect[y - 1:y + 3, x - 1:x + 3].any():
					continue
				out.append((x, y))
		return out

	def place_exits(self, P: tuple, C: tuple, dD: np.ndarray) -> bool:
		rng = self.rng
		cands = self.exit_candidates()
		if len(cands) < 6:
			return False
		dP = ml.dijkstra(self.floor, P)
		dC = ml.dijkstra(self.floor, C)
		D = self.diamond

		def carry(c: tuple) -> float:
			return dD[c[1], c[0]] / ml.PANTHER_CARRY_SPEED

		far = [c for c in cands if np.isfinite(dD[c[1], c[0]]) and dD[c[1], c[0]] >= 12 and math.dist(c, D) >= 8]
		if not far:
			return False
		e0 = min(far, key=lambda c: dP[c[1], c[0]] if dP[c[1], c[0]] >= 3 else 1e9)
		if self.mirror:
			e1 = (e0[0], self.H - 2 - e0[1])
		else:
			e1 = min(far, key=lambda c: dC[c[1], c[0]] if dC[c[1], c[0]] >= 3 and math.dist(c, e0) > 8 else 1e9)
		t_hi = max(carry(e0), carry(e1))
		target = max(9.0, t_hi / 1.5)
		exits = [e0, e1]

		def score(c: tuple, others: list) -> float:
			t = carry(c)
			spread = max(t_hi, t) / max(0.1, min(carry(e0), carry(e1), t))
			s = -abs(t - target) * 1.5 - max(0.0, spread - 1.7) * 30
			s += min(30.0, min(math.dist(c, o) for o in others)) * 0.6
			s += -abs(c[0] - self.W * 0.5) * 0.08
			return s + rng.random()
		top = [c for c in far if (c[1] < self.MID - 2) if True]
		if self.mirror:
			pool = [c for c in far if c[1] + 1 < self.MID - 1]
			if not pool:
				return False
			e2 = max(pool, key=lambda c: score(c, exits))
			e3 = (e2[0], self.H - 2 - e2[1])
			exits += [e2, e3]
		else:
			upper = [c for c in far if c[1] < self.H // 2]
			lower = [c for c in far if c[1] >= self.H // 2]
			if not upper or not lower:
				return False
			e2 = max(upper, key=lambda c: score(c, exits))
			exits.append(e2)
			e3 = max(lower, key=lambda c: score(c, exits))
			exits.append(e3)
		_ = top
		for i, (x, y) in enumerate(exits):
			for dx in (0, 1):
				for dy in (0, 1):
					if (x + dx, y + dy) in self.marks:
						return False
					self.marks[(x + dx, y + dy)] = str(i)
		return True

	def key_pairs(self) -> list:
		inv = {}
		for c, sym in self.marks.items():
			inv.setdefault(sym, []).append(c)
		P, D = inv["P"][0], inv["$"][0]
		pairs = [(P, D)]
		for i in range(4):
			cells = inv.get(str(i), [])
			if cells:
				pairs.append((D, min(cells)))
		return pairs

	def route_state(self) -> tuple:
		walk = self.floor
		h, w = walk.shape
		ends = [c for c, sym in self.marks.items() if sym in "PC$0123"]
		exclude = np.zeros_like(walk)
		for e in ends:
			exclude |= ml.disk(h, w, e, val.ENDPOINT_EXCLUDE)
		out = []
		for a, b in self.key_pairs():
			routes = val.find_routes(walk, a, b, exclude)
			out.append((len(routes), routes[0][1] if routes else [], a, b))
		return out, exclude

	def carve_mirrored(self, pts: list, width: int) -> None:
		before = self.floor.copy()
		self.polyline(pts, width)
		if self.mirror:
			added = self.floor & ~before
			ys, xs = np.nonzero(added)
			for x, y in zip(xs, ys):
				self.put(int(x), self.H - 1 - int(y))

	def repair_routes(self, rounds: int = 8) -> None:
		"""Gives every key pair (spawn -> diamond, diamond -> each exit) a second route: a curved bypass that
		leaves the shortest path at 1/4 and rejoins it at 3/4, bowing 8-15 tiles out. Kept only if it adds a
		route. Marker cells are protected while cleaning."""
		rng = self.rng
		for (x, y) in self.marks:
			self.keep_floor[max(0, y - 1):y + 2, max(0, x - 1):x + 2] = True
		added = 0
		for _ in range(rounds):
			state, exclude = self.route_state()
			bad = [s for s in state if s[0] < 2 and s[1]]
			if not bad:
				break
			n_routes, path, a, b = rng.choice(bad)
			free = [c for c in path if not exclude[c[1], c[0]]]
			if len(free) < 6:
				free = path[len(path) // 5: -len(path) // 5 or None]
			if len(free) < 4:
				break
			best = None
			for _try in range(10):
				i0 = rng.randint(0, max(0, len(free) // 3))
				i1 = rng.randint(min(len(free) - 1, 2 * len(free) // 3), len(free) - 1)
				A, B = free[i0], free[i1]
				mx, my = (A[0] + B[0]) / 2, (A[1] + B[1]) / 2
				nx, ny = -(B[1] - A[1]), B[0] - A[0]
				nl = math.hypot(nx, ny) or 1.0
				bow = rng.uniform(8, 15) * rng.choice([-1, 1])
				M = (mx + nx / nl * bow, my + ny / nl * bow)
				if not (3 <= M[0] <= self.W - 4 and 3 <= M[1] <= self.H - 4):
					continue
				saved = self.floor.copy()
				self.carve_mirrored(self.catmull([(A[0] + 0.5, A[1] + 0.5), M, (B[0] + 0.5, B[1] + 0.5)]), rng.choice([2, 3, 3]))
				self.clean()
				state2, _ = self.route_state()
				gain = sum(min(s[0], 2) for s in state2) - sum(min(s[0], 2) for s in state)
				carved = int((self.floor & ~saved).sum())
				if gain > 0 and (best is None or (gain, -carved) > best[0]):
					best = ((gain, -carved), self.floor.copy())
				self.floor = saved
			if best is not None:
				self.floor = best[1]
				added += 1
		self.notes.append("bypasses %d" % added)

	def place_doors(self) -> None:
		"""Doors at room entrances: a 2x2 door across a vertical 2-wide passage, or a 1x2 / 1x3 door across a
		horizontal passage, where the passage opens into a room right next to it."""
		rng = self.rng
		f = self.floor
		H, W = f.shape
		for kind, rect in getattr(self, "marks_later", []):
			x, y, w, h = rect
			for yy in range(y, y + h):
				for xx in range(x, x + w):
					self.marks[(xx, yy)] = "D"
		dt = ml.distance_to_wall(f)
		cands = []
		limit = self.MID if self.mirror else H - 3
		for y in range(3, limit):
			for x in range(2, W - 3):
				# horizontal-wall door: cells (x..x+1, y..y+1), walls at x-1 and x+2 on both rows
				if f[y:y + 2, x:x + 2].all() and not f[y:y + 2, x - 1].any() and not f[y:y + 2, x + 2].any() \
						and f[y - 1, x:x + 2].all() and f[y + 2, x:x + 2].all():
					opens = dt[y - 2, x:x + 2].max() >= 2 or dt[min(H - 1, y + 3), x:x + 2].max() >= 2
					if opens:
						cands.append((x, y, 2, 2))
				# vertical-wall door: column x, rows y..y+h-1 (h = 2 or 3), walls above and below
				for h in (3, 2):
					if y + h + 1 >= H:
						continue
					if f[y:y + h, x].all() and not f[y - 1, x] and not f[y + h, x] and f[y:y + h, x - 1].all() and f[y:y + h, x + 1].all():
						opens = dt[y:y + h, x - 2].max() >= 2 or dt[y:y + h, min(W - 1, x + 2)].max() >= 2
						if opens:
							cands.append((x, y, 1, h))
						break
		rng.shuffle(cands)
		taken: list = []
		share = self.p["doors"]
		for x, y, w, h in cands:
			if rng.random() > share:
				continue
			if any(abs(x - tx) < 6 and abs(y - ty) < 6 for tx, ty in taken):
				continue
			if any(abs(mx - x) < 4 and abs(my - y) < 4 for (mx, my) in self.marks):
				continue
			if self.protect[y:y + h, x:x + w].any():
				continue
			if self.mirror and y + h - 1 >= self.MID:
				continue
			for yy in range(y, y + h):
				for xx in range(x, x + w):
					self.marks[(xx, yy)] = "D"
					if self.mirror:
						self.marks[(xx, self.H - 1 - yy)] = "D"
			taken.append((x, y))

	def place_hazards(self) -> None:
		rng = self.rng
		f = self.floor
		H, W = f.shape
		D = self.diamond
		dD = ml.dijkstra(f, D)
		lasers = rng.randint(*self.p["lasers"])
		cams = rng.randint(*self.p["cameras"])
		limit = self.MID - 1 if self.mirror else H - 3
		if self.mirror:
			lasers, cams = (lasers + 1) // 2, (cams + 1) // 2

		def free(x: int, y: int, r: int = 3) -> bool:
			return not any(abs(mx - x) <= r and abs(my - y) <= r for (mx, my) in self.marks)
		made = 0
		for _ in range(3000):
			if made >= lasers:
				break
			x, y = rng.randint(2, W - 3), rng.randint(3, limit)
			if not f[y, x] or not np.isfinite(dD[y, x]) or dD[y, x] < 8:
				continue
			# a vertical beam across a horizontal corridor (or the other way round), 2-4 cells, wall at both ends
			if rng.random() < 0.5:
				y0 = y
				while f[y0 - 1, x]:
					y0 -= 1
				y1 = y
				while f[y1 + 1, x]:
					y1 += 1
				n = y1 - y0 + 1
				if 2 <= n <= 4 and f[y0:y1 + 1, x - 1].all() and f[y0:y1 + 1, x + 1].all() and free(x, y, 3) \
						and (not self.mirror or y1 < self.MID - 1):
					for yy in range(y0, y1 + 1):
						self.marks[(x, yy)] = "v"
						if self.mirror:
							self.marks[(x, H - 1 - yy)] = "v"
					made += 1
			else:
				x0 = x
				while f[y, x0 - 1]:
					x0 -= 1
				x1 = x
				while f[y, x1 + 1]:
					x1 += 1
				n = x1 - x0 + 1
				if 2 <= n <= 4 and f[y - 1, x0:x1 + 1].all() and f[y + 1, x0:x1 + 1].all() and free(x, y, 3) \
						and (not self.mirror or y < self.MID - 1):
					for xx in range(x0, x1 + 1):
						self.marks[(xx, y)] = "h"
						if self.mirror:
							self.marks[(xx, H - 1 - y)] = "h"
					made += 1
		dt = ml.distance_to_wall(f)
		made = 0
		for _ in range(3000):
			if made >= cams:
				break
			x, y = rng.randint(2, W - 3), rng.randint(3, limit)
			# on a floor cell right under a wall, looking down into an open area
			if not f[y, x] or f[y - 1, x] or y + 4 >= H or dt[y + 3, x] < 3 or not free(x, y, 4):
				continue
			if not f[y, x - 1] or not f[y, x + 1]:
				continue
			self.marks[(x, y)] = "s"
			if self.mirror:
				self.marks[(x, H - 1 - y)] = "n"
			made += 1

	# --- run --------------------------------------------------------------------------------------
	def build(self) -> ml.MapData | None:
		self.place_rooms()
		self.connect()
		self.break_alleys()
		self.add_niches()
		if self.mirror:
			self.do_mirror()
		self.clean()
		start = next(r for r in self.rooms if r.kind == "spawn_p")
		sc = self.room_cells(start)[0]
		self.keep_reachable(sc)
		self.clean()
		self.keep_reachable(sc)
		D = self.diamond
		if not self.floor[D[1], D[0]]:
			return None
		if not self.place_markers():
			return None
		self.repair_routes()
		self.place_doors()
		self.place_hazards()
		rows = []
		for y in range(self.H):
			row = []
			for x in range(self.W):
				row.append(self.marks.get((x, y), "." if self.floor[y, x] else "#"))
			rows.append("".join(row))
		if self.mirror:
			swap = {"P": "C", "C": "P", "0": "1", "1": "0", "2": "3", "3": "2", "n": "s", "s": "n"}
			if any(rows[self.H - 1 - y] != "".join(swap.get(c, c) for c in rows[y]) for y in range(self.H)):
				return None  # a mirror map must be an exact mirror image
		f = np.array([[c != "#" for c in row] for row in rows])
		thin = ~f[1:-1, :] & f[:-2, :] & f[2:, :]
		if thin.any():
			return None
		meta = {"name": "", "character": self.p["character"], "archetype": self.arch, "seed": str(self.seed),
			"mirror": "yes" if self.mirror else "no", "generator": "tools/maps/generate.py"}
		return ml.MapData(rows=rows, meta=meta)


def generate(archetype: str, seed: int) -> ml.MapData | None:
	return Gen(archetype, seed).build()


def write_candidate(data: ml.MapData, path: str) -> None:
	data.path = path
	if not data.meta.get("name"):
		data.meta["name"] = os.path.splitext(os.path.basename(path))[0].replace("_", " ").title()
	ml.save(path, data, "Generated by tools/maps/generate.py (archetype %s, seed %s)." % (
		data.meta.get("archetype"), data.meta.get("seed")))


def _batch_one(job: tuple) -> str | None:
	arch, seed, out_dir = job
	data = generate(arch, seed)
	if data is None:
		return None
	path = os.path.join(out_dir, "%s_%d.map" % (arch, seed))
	write_candidate(data, path)
	return path


def main() -> int:
	ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	ap.add_argument("--archetype", choices=sorted(ARCHETYPES), help="one archetype (default: all of them in turn)")
	ap.add_argument("--seed", type=int, default=1)
	ap.add_argument("--out", help="output .map for a single map")
	ap.add_argument("--batch", type=int, default=0, help="generate this many candidates (seeds seed..seed+N-1 per archetype)")
	ap.add_argument("--out-dir", default=os.path.join(REPO, "maps", "candidates"))
	ap.add_argument("--keep", type=int, default=10, help="with --batch: keep the best N in out-dir/top/")
	ap.add_argument("--per-archetype", type=int, default=0, help="with --batch: keep at most N of each archetype in top/")
	ap.add_argument("--jobs", type=int, default=0, help="parallel processes for --batch (default: all CPUs)")
	args = ap.parse_args()
	if not args.batch:
		arch = args.archetype or "halls"
		data = generate(arch, args.seed)
		if data is None:
			print("seed %d of %s gave no valid layout (try another seed)" % (args.seed, arch))
			return 1
		out = args.out or os.path.join(args.out_dir, "%s_%d.map" % (arch, args.seed))
		os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
		write_candidate(data, out)
		r = val.validate(out)
		print("%s  score %.1f  %s" % (out, r.score, "PASS" if r.passed else "FAIL"))
		return 0
	os.makedirs(args.out_dir, exist_ok=True)
	archs = [args.archetype] if args.archetype else sorted(ARCHETYPES)
	jobs = [(arch, seed, args.out_dir) for arch in archs for seed in range(args.seed, args.seed + args.batch)]
	import multiprocessing
	with multiprocessing.Pool(args.jobs or None) as pool:
		paths = pool.map(_batch_one, jobs)
	results = []
	for path in paths:
		if path is None:
			continue
		r = val.validate(path)
		results.append((r.passed, r.score, path, r))
		print("%-40s score %5.1f %s %s" % (os.path.basename(path), r.score, "PASS" if r.passed else "fail",
			(r.errors[0][:80] if r.errors else ",".join(w[:40] for w in r.warnings[:1]))))
	results.sort(key=lambda t: (t[0], t[1]), reverse=True)
	if args.per_archetype:
		picked, count = [], {}
		for t in results:
			arch = os.path.basename(t[2]).rsplit("_", 1)[0]
			if count.get(arch, 0) < args.per_archetype:
				picked.append(t)
				count[arch] = count.get(arch, 0) + 1
		results = picked + [t for t in results if t not in picked]
	top_dir = os.path.join(args.out_dir, "top")
	if os.path.isdir(top_dir):
		shutil.rmtree(top_dir)
	os.makedirs(top_dir)
	summary = []
	for passed, score, path, r in results[:args.keep]:
		shutil.copy(path, top_dir)
		val.preview(r, os.path.join(top_dir, os.path.basename(path).replace(".map", ".png")))
		summary.append({"map": os.path.basename(path), "score": score, "pass": passed, "parts": r.parts})
	with open(os.path.join(args.out_dir, "summary.json"), "w") as f:
		json.dump([{"map": os.path.basename(p), "score": s, "pass": ok, "errors": r.errors[:2], "warnings": r.warnings[:3]}
			for ok, s, p, r in results], f, indent=1)
	print("\nkept the best %d in %s" % (len(summary), top_dir))
	for s in summary:
		print("  %-36s %5.1f %s %s" % (s["map"], s["score"], "PASS" if s["pass"] else "fail", s["parts"]))
	return 0


if __name__ == "__main__":
	sys.exit(main())
