#!/usr/bin/env python3
"""Map validator: hard checks, balance metrics, a 0-100 score and a PNG preview for every map.

Usage:
    python3 tools/maps/validate.py maps/*.map                       # report + previews in maps/previews/
    python3 tools/maps/validate.py tools/maps/*.txt --png-dir /tmp/p # old layouts work too
    python3 tools/maps/validate.py maps/x.map --json out.json --quiet
    python3 tools/maps/validate.py maps/x.map --soak 2              # + bot-vs-bot matches (needs godot and the
                                                                    #   map built into scenes/world/maps/)
Exit code 0 when every map passes, 1 otherwise. The rules and thresholds are explained in maps/MAP_RULES.md.
"""

from __future__ import annotations

import argparse
import json
import math
import os
import re
import subprocess
import sys
import tempfile

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import maplib as ml  # noqa: E402

REPO = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))

# --- thresholds (maps/MAP_RULES.md explains each one) ---------------------------------------------
MIN_W, MAX_W, MIN_H, MAX_H = 40, 140, 20, 60
CHOKE_RADIUS = 2.5          # a camping Clouseau "closes" a disk this big (tiles)
ENDPOINT_EXCLUDE = 4.5      # chokes this close to a spawn / the diamond / an exit do not count
ROUTE_BAND = 2              # a new route must stay this far (tiles) from the earlier ones
ROUTE_STRETCH = 2.0         # ... and be at most this much longer than the shortest
MAX_ROUTES = 4
HIDE_MAX_SEEN = 0.12        # a hiding cell is seen from at most this share of nearby route cells
HIDE_MIN_ROUTE_NEAR = 12    # ... and has at least this many route cells within sight range (it is useful)
HIDE_MIN_CLUSTER = 4        # cells in a hiding spot
ALLEY_LEN = 14              # straight narrow corridor this long (tiles) = a lasso alley
PASS_SCORE = 60.0


def band(v: float, lo: float, hi: float, soft: float) -> float:
	if v != v:  # nan
		return 0.0
	if lo <= v <= hi:
		return 1.0
	d = lo - v if v < lo else v - hi
	return max(0.0, 1.0 - d / soft)


class Report:
	def __init__(self, m: ml.MapData) -> None:
		self.m = m
		self.errors: list = []
		self.warnings: list = []
		self.metrics: dict = {}
		self.parts: dict = {}
		self.score = 0.0
		self.overlay: dict = {}

	@property
	def passed(self) -> bool:
		return not self.errors and self.score >= PASS_SCORE and not self.metrics.get("route_fail")


# --- hard checks ----------------------------------------------------------------------------------

def check_structure(r: Report) -> bool:
	m = r.m
	if not m.rows:
		r.errors.append("empty grid")
		return False
	for y, row in enumerate(m.rows):
		if len(row) != m.w:
			r.errors.append("row %d has length %d, expected %d" % (y, len(row), m.w))
			return False
		for x, c in enumerate(row):
			if c not in ml.LEGAL:
				r.errors.append("unknown symbol %r at %d,%d" % (c, x, y))
	if not (MIN_W <= m.w <= MAX_W and MIN_H <= m.h <= MAX_H):
		r.errors.append("size %dx%d outside %d-%d x %d-%d" % (m.w, m.h, MIN_W, MAX_W, MIN_H, MAX_H))
	for s in "PC$":
		n = len(m.find(s))
		if n != 1:
			r.errors.append("expected exactly one %r, found %d" % (s, n))
	exits = m.exits()
	ids = sorted(exits)
	if ids != list(range(len(ids))) or not ids:
		r.errors.append("exit ids must be 0..N-1 without gaps (found %s)" % ids)
	if len(ids) != 4:
		r.warnings.append("%d exits (the Random exit mode is designed for 4)" % len(ids))
	for i, cells in exits.items():
		if not _is_rect(cells):
			r.errors.append("exit %d is not a filled rectangle" % i)
	a = m.char_array()
	solid = np.isin(a, list(ml.SOLID))
	# the outer ring must be solid, and the top two rows (the 3/4 wall look needs a wall top above the faces)
	if not (solid[0, :].all() and solid[-1, :].all() and solid[:, 0].all() and solid[:, -1].all()):
		r.errors.append("the map border is not closed by walls")
	if m.meta.get("mirror", "").lower() == "yes":
		swap = {"P": "C", "C": "P", "0": "1", "1": "0", "2": "3", "3": "2", "n": "s", "s": "n"}
		off = [y for y in range(m.h) if m.rows[m.h - 1 - y] != "".join(swap.get(c, c) for c in m.rows[y])]
		if off:
			r.errors.append("the header says 'mirror: yes' but rows %s are not the mirror image of their partners" % off[:6])
	if not solid[1, :].all():
		r.warnings.append("row 1 is not all wall (the top wall faces need a 2-tile-thick top border)")
	return not r.errors


def _is_rect(cells: list) -> bool:
	xs = [c[0] for c in cells]
	ys = [c[1] for c in cells]
	return (max(xs) - min(xs) + 1) * (max(ys) - min(ys) + 1) == len(cells)


def _groups(m: ml.MapData, symbol: str) -> list:
	left = set(m.find(symbol))
	out = []
	while left:
		start = left.pop()
		group, stack = [start], [start]
		while stack:
			x, y = stack.pop()
			for dx, dy in ml.DIRS4:
				n = (x + dx, y + dy)
				if n in left:
					left.remove(n)
					group.append(n)
					stack.append(n)
		out.append(group)
	return out


def check_tiles(r: Report) -> None:
	m = r.m
	a = m.char_array()
	wall = a == "#"
	walk = ~np.isin(a, list(ml.SOLID))
	h, w = a.shape
	thin, slits = [], []
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			if wall[y, x] and walk[y - 1, x] and walk[y + 1, x]:
				thin.append((x, y))
			if walk[y, x] and a[y, x] != "D":
				if (wall[y, x - 1] and wall[y, x + 1]) or (wall[y - 1, x] and wall[y + 1, x]):
					slits.append((x, y))
	if thin:
		r.errors.append("%d wall cells are 1 tile tall (floor above and below; the 3/4 wall art needs 2): %s" % (
			len(thin), thin[:6]))
	if slits:
		r.warnings.append("%d floor cells in 1-tile squeezes (walkable, but corridors should be 2+ wide): %s" % (
			len(slits), slits[:6]))
	# doors: a 2x2 in a horizontal wall, or 1x2 / 1x3 in a vertical wall, with floor on both sides
	for group in _groups(m, "D"):
		xs = sorted({c[0] for c in group})
		ys = sorted({c[1] for c in group})
		gw, gh = len(xs), len(ys)
		x0, y0, x1, y1 = xs[0], ys[0], xs[-1], ys[-1]
		if not _is_rect(group):
			r.errors.append("door at %d,%d is not a rectangle" % (x0, y0))
			continue
		if gw in (2, 3) and gh == 2:
			sides_wall = all(wall[y, x0 - 1] and wall[y, x1 + 1] for y in (y0, y1))
			ends_open = all(walk[y0 - 1, x] and walk[y1 + 1, x] and a[y0 - 1, x] != "D" and a[y1 + 1, x] != "D" for x in (x0, x1))
		elif gw == 1 and gh in (2, 3):
			sides_wall = wall[y0 - 1, x0] and wall[y1 + 1, x0]
			ends_open = all(walk[y, x0 - 1] and walk[y, x0 + 1] for y in range(y0, y1 + 1))
		else:
			r.errors.append("door at %d,%d is %dx%d (must be 2x2 / 3x2 in a horizontal wall, 1x2 / 1x3 in a vertical wall)" % (
				x0, y0, gw, gh))
			continue
		if not sides_wall:
			r.errors.append("door at %d,%d is not set in a wall (its frame sides are not wall)" % (x0, y0))
		if not ends_open:
			r.errors.append("door at %d,%d leads into a wall (no floor on both sides)" % (x0, y0))
	# lasers: a run must sit on floor and span a passage
	for s in "hv":
		for group in _groups(m, s):
			if not _is_rect(group):
				r.errors.append("laser %r at %s is not a straight run" % (s, group[0]))
	# spawns and the diamond need room around them
	for s in "PC$":
		for x, y in m.find(s):
			if int(walk[y - 1:y + 2, x - 1:x + 2].sum()) < 6:
				r.errors.append("%r at %d,%d is boxed in (needs at least 5 of its 8 neighbours walkable)" % (s, x, y))


# --- metrics --------------------------------------------------------------------------------------

def find_routes(walk: np.ndarray, a, b, exclude: np.ndarray) -> list:
	"""Distinct routes from a to b: the shortest path, then the shortest path that keeps ROUTE_BAND tiles away
	from every earlier route (outside the endpoint areas), up to ROUTE_STRETCH times longer."""
	h, w = walk.shape
	blocked = np.zeros_like(walk)
	routes = []
	best = None
	for _ in range(MAX_ROUTES):
		d = ml.dijkstra(walk, a, blocked)
		if not np.isfinite(d[b[1], b[0]]):
			break
		length = float(d[b[1], b[0]])
		if best is None:
			best = length
		elif length > best * ROUTE_STRETCH:
			break
		path = ml.path_from(d, walk & ~blocked, b)
		routes.append((length, path))
		for x, y in path:
			y0, y1 = max(0, y - ROUTE_BAND), min(h, y + ROUTE_BAND + 1)
			x0, x1 = max(0, x - ROUTE_BAND), min(w, x + ROUTE_BAND + 1)
			blocked[y0:y1, x0:x1] = True
		blocked &= ~exclude
	return routes


def choke_cells(walk: np.ndarray, a, b, path: list, exclude: np.ndarray) -> list:
	"""Cells on the shortest path where a disk of CHOKE_RADIUS cuts a from b (a single corridor to camp)."""
	h, w = walk.shape
	out = []
	yy, xx = np.mgrid[0:h, 0:w]
	for i, (x, y) in enumerate(path):
		if exclude[y, x] or i % 2:
			continue
		block = (xx - x) ** 2 + (yy - y) ** 2 <= CHOKE_RADIUS ** 2
		lab, _ = ml.label(walk & ~block)
		if lab[a[1], a[0]] == 0 or lab[a[1], a[0]] != lab[b[1], b[0]]:
			out.append((x, y))
	return out


def _clusters(cells: list) -> int:
	left = set(cells)
	n = 0
	while left:
		n += 1
		stack = [left.pop()]
		while stack:
			x, y = stack.pop()
			for dx in (-2, -1, 0, 1, 2):
				for dy in (-2, -1, 0, 1, 2):
					c = (x + dx, y + dy)
					if c in left:
						left.remove(c)
						stack.append(c)
	return n


def measure(r: Report) -> None:
	m = r.m
	a = m.char_array()
	h, w = a.shape
	walk = ~np.isin(a, list(ml.SOLID))
	opaque = np.isin(a, list(ml.OPAQUE))
	mt = r.metrics
	P, C, D = m.find("P")[0], m.find("C")[0], m.find("$")[0]
	exits = m.exit_centers()

	# reachability: no sealed pockets
	dP = ml.dijkstra(walk, P)
	pockets = int((walk & ~np.isfinite(dP)).sum())
	if pockets:
		r.errors.append("%d walkable cells cannot be reached from the Panther's spawn (sealed pockets)" % pockets)
	for name, cell in [("Clouseau spawn", C), ("diamond", D)] + [("exit %d" % i, c) for i, c in exits.items()]:
		if not np.isfinite(dP[cell[1], cell[0]]):
			r.errors.append("%s cannot be reached" % name)
	if r.errors:
		return
	dC = ml.dijkstra(walk, C)
	dD = ml.dijkstra(walk, D)

	# the diamond's keep-out ring must not cut the map for Clouseau
	ring = ml.disk(h, w, (D[0], D[1] + 0.4), ml.GUARD_RADIUS_TILES + 0.3)
	lab, _ = ml.label(walk & ~ring)
	outside = walk & ~ring
	if lab[C[1], C[0]] == 0 or (outside & (lab != lab[C[1], C[0]])).any():
		cut = int((outside & (lab != lab[C[1], C[0]])).sum())
		r.errors.append("the diamond's keep-out ring cuts %d cells off from Clouseau" % cut)

	# pacing (seconds)
	mt["size"] = "%dx%d" % (w, h)
	mt["floor_cells"] = int(walk.sum())
	mt["p_to_diamond_tiles"] = round(float(dP[D[1], D[0]]), 1)
	mt["p_to_diamond_s"] = round(float(dP[D[1], D[0]]) / ml.PANTHER_SPEED, 1)
	mt["c_to_diamond_s"] = round(float(dC[D[1], D[0]]) / ml.CLOUSEAU_SPEED, 1)
	mt["c_over_p_ratio"] = round(mt["c_to_diamond_s"] / max(0.1, mt["p_to_diamond_s"]), 2)
	carry = {i: float(dD[c[1], c[0]]) / ml.PANTHER_CARRY_SPEED for i, c in exits.items()}
	mt["carry_s"] = {str(i): round(t, 1) for i, t in carry.items()}
	mt["carry_mean_s"] = round(sum(carry.values()) / len(carry), 1)
	mt["carry_spread"] = round(max(carry.values()) / max(0.1, min(carry.values())), 2)
	mt["fastest_heist_s"] = round(mt["p_to_diamond_s"] + min(carry.values()), 1)
	mt["spawn_gap_tiles"] = round(float(dP[C[1], C[0]]), 1)
	mt["spawns_see_each_other"] = ml.can_see(opaque, P, C)
	# Clouseau's lead when the diamond is taken: time from his spawn to each exit minus the Panther's heist time
	mt["exit_from_c_spawn_s"] = {str(i): round(float(dC[c[1], c[0]]) / ml.CLOUSEAU_SPEED, 1) for i, c in exits.items()}

	# routes and chokes
	endpoints = [P, C, D] + list(exits.values())
	exclude = np.zeros_like(walk)
	for e in endpoints:
		exclude |= ml.disk(h, w, e, ENDPOINT_EXCLUDE)
	pairs = [("P>$", P, D)] + [("$>%d" % i, D, c) for i, c in sorted(exits.items())] + [("C>$", C, D)]
	route_cells = np.zeros_like(walk)
	r.overlay["routes"] = {}
	r.overlay["chokes"] = []
	routes_n = {}
	chokes_n = {}
	for name, a0, b0 in pairs:
		routes = find_routes(walk, a0, b0, exclude)
		routes_n[name] = len(routes)
		r.overlay["routes"][name] = [p for _, p in routes]
		for _, p in routes:
			for x, y in p:
				route_cells[y, x] = True
		ch = choke_cells(walk, a0, b0, routes[0][1], exclude) if routes else []
		chokes_n[name] = _clusters(ch)
		r.overlay["chokes"].extend(ch)
	mt["routes"] = routes_n
	mt["choke_points"] = chokes_n
	exit_pairs = [k for k in routes_n if k.startswith("$>")]
	multi_exits = sum(1 for k in exit_pairs if routes_n[k] >= 2)
	mt["exits_with_2_routes"] = multi_exits
	if routes_n["P>$"] < 2:
		r.warnings.append("only one route from the Panther's spawn to the diamond")
		mt["route_fail"] = True
	if multi_exits < min(3, len(exit_pairs)):
		r.warnings.append("only %d exits have 2+ routes from the diamond (want 3+)" % multi_exits)
		mt["route_fail"] = True

	# shape and openness
	dt = ml.distance_to_wall(walk)
	bins = [int(((dt == 1) & walk).sum()), int(((dt == 2) & walk).sum()), int(((dt >= 3) & (dt <= 4)).sum()),
		int(((dt >= 5) & (dt <= 6)).sum()), int((dt >= 7).sum())]
	tot = max(1, sum(bins))
	ps = [b / tot for b in bins if b]
	mt["openness_bins"] = bins
	mt["openness_entropy"] = round(-sum(p * math.log(p) for p in ps) / math.log(5), 2)
	solid = ~walk
	win = solid[:-1, :-1].astype(int) + solid[1:, :-1] + solid[:-1, 1:] + solid[1:, 1:]
	corners = int(((win == 1) | (win == 3)).sum())
	edges = int((walk[:, :-1] != walk[:, 1:]).sum() + (walk[:-1, :] != walk[1:, :]).sum())
	mt["corner_density"] = round(corners / max(1, edges), 3)
	halls_lab, n_halls = ml.label(walk & (dt >= 3))
	sizes = sorted([int((halls_lab == i).sum()) for i in range(1, n_halls + 1)], reverse=True)
	sizes = [s for s in sizes if s >= 6]
	mt["halls"] = len(sizes)
	mt["hall_sizes"] = sizes[:8]
	mt["hall_size_cv"] = round(float(np.std(sizes) / np.mean(sizes)), 2) if len(sizes) >= 2 else 0.0

	# hiding spots: out of sight of nearly all nearby route cells, but close enough to them to matter
	rc = route_cells.copy()
	seen_by_route, route_near = ml.visibility_fields(walk, opaque, ml.SIGHT_TILES, [rc, rc & ~opaque])
	_ = route_near
	near = np.zeros_like(seen_by_route)
	for dx, dy, _m in ml.ray_offsets(ml.SIGHT_TILES):
		near += ml._shift(rc, dx, dy, False)
	frac = np.where(near > 0, seen_by_route / np.maximum(near, 1), 1.0)
	hidden = walk & ~route_cells & (near >= HIDE_MIN_ROUTE_NEAR) & (frac <= HIDE_MAX_SEEN) & (a != "D")
	lab, n = ml.label(hidden)
	spots = []
	keep = np.zeros_like(hidden)
	for i in range(1, n + 1):
		cells = lab == i
		if cells.sum() >= HIDE_MIN_CLUSTER:
			ys, xs = np.nonzero(cells)
			spots.append((int(xs.mean()), int(ys.mean()), int(cells.sum())))
			keep |= cells
	r.overlay["hidden"] = keep
	mt["hiding_spots"] = len(spots)
	thirds = [0, 0, 0]
	for x, _y, _s in spots:
		thirds[min(2, x * 3 // w)] += 1
	mt["hiding_by_third"] = thirds
	marks = m.find("H")
	if marks:
		ok = sum(1 for x, y in marks if keep[y, x] or frac[y, x] <= HIDE_MAX_SEEN * 2)
		mt["H_marks_hidden"] = "%d/%d" % (ok, len(marks))
		if ok < len(marks):
			r.warnings.append("%d of the %d 'H' marks are not really hidden" % (len(marks) - ok, len(marks)))
	exposure = ml.visibility_fields(walk, opaque, ml.SIGHT_TILES, [walk & ~opaque])[0]
	mt["mean_exposure"] = round(float(exposure[walk].mean()), 1)

	# abilities
	alleys = 0
	near_wall = lambda arr: arr  # noqa: E731
	wallish = ~walk
	up = np.zeros_like(walk)
	down = np.zeros_like(walk)
	left = np.zeros_like(walk)
	right = np.zeros_like(walk)
	for k in (1, 2, 3):
		up |= ml._shift(wallish, 0, -k, True)
		down |= ml._shift(wallish, 0, k, True)
		left |= ml._shift(wallish, -k, 0, True)
		right |= ml._shift(wallish, k, 0, True)
	hcorr = walk & ~opaque & up & down
	vcorr = walk & ~opaque & left & right
	for arr in (hcorr, vcorr.T):
		for row in arr:
			run = 0
			for v in list(row) + [False]:
				if v:
					run += 1
				else:
					if run >= ALLEY_LEN:
						alleys += 1
					run = 0
	_ = near_wall
	mt["lasso_alleys"] = alleys
	spots_door = walk & ~opaque & ml._shift(wallish, 0, -1, True) & ml._shift(walk, 0, 1, False) & ~np.isin(a, list("0123456789"))
	mt["painted_door_spots"] = int(spots_door.sum())
	door_thirds = [int(spots_door[:, i * w // 3:(i + 1) * w // 3].sum()) for i in range(3)]
	mt["painted_door_by_third"] = door_thirds
	narrow_route = route_cells & (dt <= 2)
	mt["route_narrow_share"] = round(float(narrow_route.sum()) / max(1, int(route_cells.sum())), 2)
	mt["doors"] = len(_groups(m, "D"))
	mt["lasers"] = len(_groups(m, "h")) + len(_groups(m, "v"))
	mt["cameras"] = sum(len(m.find(s)) for s in "nsew")
	if mt["spawns_see_each_other"]:
		r.warnings.append("the spawns can see each other")

	# --- score ---
	p = r.parts
	p["pacing"] = 8 * band(mt["p_to_diamond_s"], 14, 28, 8) + 6 * band(mt["carry_mean_s"], 10, 24, 8) \
		+ 6 * band(mt["fastest_heist_s"], 25, 55, 15)
	p["fairness"] = 6 * band(mt["c_over_p_ratio"], 1.0, 1.3, 0.25) + 5 * band(mt["carry_spread"], 1.0, 1.8, 0.7) \
		+ 2 * band(mt["spawn_gap_tiles"], 16, 999, 10) + 2 * (0 if mt["spawns_see_each_other"] else 1)
	exit_route = sum(min(routes_n[k] - 1, 2) / 2 for k in exit_pairs) / max(1, len(exit_pairs))
	choke_free = sum(1 for k in chokes_n if chokes_n[k] == 0) / len(chokes_n)
	p["routes"] = 8 * min(routes_n["P>$"] - 1, 2) / 2 + 9 * exit_route + 8 * choke_free
	p["hiding"] = 5 * band(len(spots), 6, 24, 5) + 5 * sum(1 for t in thirds if t) / 3
	p["variety"] = 7 * min(1.0, mt["openness_entropy"] / 0.8) + 7 * band(mt["corner_density"], 0.12, 0.40, 0.1) \
		+ 3 * band(len(sizes), 3, 12, 3) + 3 * band(mt["hall_size_cv"], 0.5, 3.0, 0.5)
	p["abilities"] = 4 * max(0.0, 1 - alleys / 4) + 3 * (sum(1 for t in door_thirds if t >= 15) / 3) \
		+ 3 * band(mt["route_narrow_share"], 0.2, 0.65, 0.2)
	r.score = round(sum(p.values()), 1)
	for k in p:
		p[k] = round(p[k], 1)


def validate(path: str) -> Report:
	r = Report(ml.load(path))
	if check_structure(r):
		check_tiles(r)
		measure(r)
	return r


# --- preview --------------------------------------------------------------------------------------

COLORS = {
	"#": (58, 44, 62), ".": (230, 220, 200), "D": (160, 100, 50), "P": (240, 80, 170), "C": (70, 90, 200),
	"$": (40, 210, 240), "h": (225, 40, 40), "v": (225, 40, 40), "n": (240, 200, 40), "s": (240, 200, 40),
	"e": (240, 200, 40), "w": (240, 200, 40), "H": (230, 220, 200), " ": (20, 16, 24),
}


def preview(r: Report, out_path: str, scale: int = 8) -> bool:
	try:
		from PIL import Image, ImageDraw
	except ImportError:
		return False
	m = r.m
	a = m.char_array()
	h, w = a.shape
	panel = 118
	img = Image.new("RGB", (max(w * scale, 760), h * scale + panel), (24, 20, 28))
	dr = ImageDraw.Draw(img, "RGBA")
	for y in range(h):
		for x in range(w):
			c = a[y, x]
			col = COLORS.get(c, (60, 190, 90))
			if c == "#" and y + 1 < h and a[y + 1, x] not in "# ":
				col = (150, 132, 150)  # wall face
			dr.rectangle([x * scale, y * scale, x * scale + scale - 1, y * scale + scale - 1], fill=col)
	hidden = r.overlay.get("hidden")
	if hidden is not None:
		for y, x in zip(*np.nonzero(hidden)):
			dr.rectangle([x * scale, y * scale, x * scale + scale - 1, y * scale + scale - 1], fill=(20, 160, 150, 120))
	route_cols = {"P>$": (230, 40, 150, 230), "C>$": (60, 80, 220, 150)}
	for name, paths in r.overlay.get("routes", {}).items():
		col = route_cols.get(name, (30, 150, 60, 170))
		for i, path in enumerate(paths):
			pts = [((x + 0.5) * scale, (y + 0.5) * scale) for x, y in path]
			if len(pts) > 1:
				dr.line(pts, fill=col, width=3 if i == 0 else 1)
	for x, y in r.overlay.get("chokes", []):
		dr.rectangle([x * scale - 2, y * scale - 2, x * scale + scale + 1, y * scale + scale + 1], outline=(255, 30, 30), width=2)
	for i, (x, y) in m.exit_centers().items():
		dr.text((x * scale + 1, y * scale - 2), str(i), fill=(255, 255, 255))
	for s, txt in (("P", "P"), ("C", "C"), ("$", "$")):
		for x, y in m.find(s):
			dr.ellipse([x * scale - 4, y * scale - 4, x * scale + scale + 3, y * scale + scale + 3], fill=COLORS[s], outline=(0, 0, 0))
			dr.text((x * scale + 1, y * scale - 3), txt, fill=(0, 0, 0))
	mt = r.metrics
	ty = h * scale + 4
	status = "PASS" if r.passed else "FAIL"
	name = m.meta.get("name", m.id)
	lines = [
		"%s  [%s]  score %.1f  %s   %s" % (name, m.id, r.score, status, m.meta.get("character", "")),
		"parts: " + "  ".join("%s %.1f" % kv for kv in r.parts.items()),
		"P->$ %ss (C %ss, ratio %s)  carry mean %ss spread %s  fastest heist %ss  spawn gap %s tiles" % (
			mt.get("p_to_diamond_s"), mt.get("c_to_diamond_s"), mt.get("c_over_p_ratio"), mt.get("carry_mean_s"),
			mt.get("carry_spread"), mt.get("fastest_heist_s"), mt.get("spawn_gap_tiles")),
		"routes %s  chokes %s" % (mt.get("routes"), mt.get("choke_points")),
		"hiding %s %s  halls %s cv %s  openness %s  corners %s  alleys %s  doors %s lasers %s cams %s" % (
			mt.get("hiding_spots"), mt.get("hiding_by_third"), mt.get("halls"), mt.get("hall_size_cv"),
			mt.get("openness_entropy"), mt.get("corner_density"), mt.get("lasso_alleys"), mt.get("doors"),
			mt.get("lasers"), mt.get("cameras")),
		"legend: pink line = Panther->diamond routes, green = diamond->exit routes, blue = Clouseau->diamond, "
		"red boxes = choke points, teal = hiding spots",
	]
	for e in r.errors[:2]:
		lines.append("ERROR: " + e[:150])
	for i, line in enumerate(lines[:8]):
		dr.text((6, ty + i * 14), line, fill=(255, 120, 120) if line.startswith("ERROR") else (235, 230, 240))
	os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
	img.save(out_path)
	return True


# --- optional balance hook: the bot-vs-bot soak test -------------------------------------------------

def soak(map_id: str, seeds: int) -> dict:
	"""Plays `seeds` bot-vs-bot matches on the built map (tests/soak/soak_test.tscn) and returns the results.
	The map must exist as scenes/world/maps/<id>.tscn. Returns {} if godot is not available."""
	log = os.path.join(tempfile.gettempdir(), "mapval_soak_%s.log" % map_id)
	try:
		subprocess.run(["godot", "--headless", "--fixed-fps", "60", "res://tests/soak/soak_test.tscn", "--",
			"maps=" + map_id, "seeds=%d" % seeds], cwd=REPO, stdout=open(log, "w"), stderr=subprocess.STDOUT,
			timeout=120 * seeds + 120)
	except (OSError, subprocess.TimeoutExpired) as e:
		return {"error": str(e)}
	text = open(log, encoding="utf-8", errors="replace").read()
	rows = re.findall(r"^\s*%s\s+seed\s+(\d+)\s+mode\s+(\d+)\s+(\S+)\s+winner\s+(\S+)\s+at\s+([\d.]+) s" % re.escape(map_id),
		text, re.M)
	res = {"matches": len(rows), "panther_wins": sum(1 for r in rows if r[3] == "panther"),
		"mean_end_s": round(sum(float(r[4]) for r in rows) / max(1, len(rows)), 1),
		"reasons": [r[2] for r in rows], "violations": len(re.findall(r"VIOLATION", text)),
		"pass": "SOAK TEST: PASS" in text, "log": log}
	return res


def main() -> int:
	ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	ap.add_argument("maps", nargs="+")
	ap.add_argument("--png-dir", default=os.path.join(REPO, "maps", "previews"))
	ap.add_argument("--no-png", action="store_true")
	ap.add_argument("--json")
	ap.add_argument("--quiet", action="store_true")
	ap.add_argument("--soak", type=int, default=0, help="also play N bot-vs-bot matches per map (optional)")
	args = ap.parse_args()
	results = []
	ok = True
	for path in args.maps:
		r = validate(path)
		if args.soak and not r.errors:
			r.metrics["soak"] = soak(r.m.id, args.soak)
		if not args.no_png:
			preview(r, os.path.join(args.png_dir, r.m.id + ".png"))
		ok &= r.passed
		results.append({"map": path, "id": r.m.id, "score": r.score, "pass": r.passed, "parts": r.parts,
			"errors": r.errors, "warnings": r.warnings, "metrics": r.metrics})
		if not args.quiet:
			print("%-28s score %5.1f  %s" % (r.m.id, r.score, "PASS" if r.passed else "FAIL"))
			print("    parts   ", r.parts)
			for k, v in r.metrics.items():
				print("    %-22s %s" % (k, v))
			for e in r.errors:
				print("    ERROR  ", e)
			for wmsg in r.warnings:
				print("    warn   ", wmsg)
		else:
			print("%-28s score %5.1f  %s%s" % (r.m.id, r.score, "PASS" if r.passed else "FAIL",
				("  (" + r.errors[0] + ")") if r.errors else ""))
	if args.json:
		with open(args.json, "w") as f:
			json.dump(results, f, indent=1, default=str)
	return 0 if ok else 1


if __name__ == "__main__":
	sys.exit(main())
