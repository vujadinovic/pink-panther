"""Shared helpers for the map pipeline (format, grid queries, walking distances, line of sight).

The map format (`maps/<id>.map`, described in maps/MAP_RULES.md):

    ; comment lines start with ';'
    name: Twin Courts
    character: two big courtyards joined by a ring of corridors
    seed: 12
    ---
    ######...      <- the grid, one line per row, all rows the same length

Header lines are `key: value`. The line `---` ends the header; every line after it is a grid row.
A file without `---` is read as a bare grid (the old `tools/maps/*.txt` layouts), so every
existing layout can be validated too.

Grid legend (the same as tools/build_map.gd, plus `H`):
    #  wall              .  floor            D  door (one rectangle = one door)
    P  Panther spawn     C  Clouseau spawn   $  diamond
    0-9 exit (a rectangle per id, ids 0..N-1 without gaps)
    h / v  laser beam across a run of cells (horizontal / vertical)
    n s e w  security camera looking up / down / right / left (on a floor cell)
    H  intended hiding spot (plain floor in the game; the validator checks it is really hidden)
    ' '  nothing (outside the map)

Only numpy is required. scipy (faster connectivity) and Pillow (PNG previews) are used if present.
"""

from __future__ import annotations

import heapq
import math
import os
from dataclasses import dataclass, field

import numpy as np

try:
	from scipy import ndimage as _ndimage
except ImportError:  # pragma: no cover - fallback path
	_ndimage = None

# --- game numbers (keep in step with CLAUDE.md / the character scripts) ----------------------------
TILE_PX = 64
PANTHER_SPEED = 342.0 / TILE_PX          # tiles per second
PANTHER_CARRY_SPEED = 342.0 * 0.85 / TILE_PX
CLOUSEAU_SPEED = 324.0 / TILE_PX
SIGHT_TILES = 8.0
GUARD_RADIUS_TILES = 2.0
LASSO_TILES = 8.0
ROLL_TILES = 4.6
MATCH_SECONDS = 240.0
SQRT2 = math.sqrt(2.0)

LEGAL = set("#.DPC$hvnsewH ") | set("0123456789")
OPAQUE = set("#D ")          # blocks sight (closed doors block sight)
SOLID = set("# ")            # blocks walking (doors open for anyone)
MARKER_TO_FLOOR = {"H": "."}  # symbols the game does not know; the importer turns them into floor
DIRS8 = [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)]
DIRS4 = [(1, 0), (-1, 0), (0, 1), (0, -1)]


@dataclass
class MapData:
	rows: list
	meta: dict = field(default_factory=dict)
	path: str = ""

	@property
	def w(self) -> int:
		return len(self.rows[0]) if self.rows else 0

	@property
	def h(self) -> int:
		return len(self.rows)

	@property
	def id(self) -> str:
		return os.path.splitext(os.path.basename(self.path))[0] if self.path else self.meta.get("id", "map")

	def at(self, x: int, y: int) -> str:
		if 0 <= y < self.h and 0 <= x < len(self.rows[y]):
			return self.rows[y][x]
		return " "

	def find(self, symbol: str) -> list:
		return [(x, y) for y, row in enumerate(self.rows) for x, c in enumerate(row) if c == symbol]

	def char_array(self) -> np.ndarray:
		return np.array([list(r) for r in self.rows])

	def walkable(self) -> np.ndarray:
		a = self.char_array()
		return ~(np.isin(a, list(SOLID)))

	def opaque(self) -> np.ndarray:
		return np.isin(self.char_array(), list(OPAQUE))

	def game_rows(self) -> list:
		"""The grid as tools/build_map.gd reads it (marker symbols become floor)."""
		return ["".join(MARKER_TO_FLOOR.get(c, c) for c in row) for row in self.rows]

	def exits(self) -> dict:
		"""Exit id -> list of cells."""
		out = {}
		for d in "0123456789":
			cells = self.find(d)
			if cells:
				out[int(d)] = cells
		return out

	def exit_centers(self) -> dict:
		out = {}
		for i, cells in self.exits().items():
			xs = [c[0] for c in cells]
			ys = [c[1] for c in cells]
			out[i] = (int(sum(xs) // len(xs)), int(sum(ys) // len(ys)))
		return out


def load(path: str) -> MapData:
	with open(path, encoding="utf-8") as f:
		text = f.read().replace("\r", "")
	lines = text.split("\n")
	while lines and lines[-1] == "":
		lines.pop()
	meta = {}
	if "---" in lines:
		cut = lines.index("---")
		for line in lines[:cut]:
			if not line.strip() or line.lstrip().startswith(";"):
				continue
			if ":" in line:
				k, v = line.split(":", 1)
				meta[k.strip()] = v.strip()
		rows = lines[cut + 1:]
	else:
		rows = lines
	return MapData(rows=rows, meta=meta, path=path)


def save(path: str, data: MapData, comment: str = "") -> None:
	out = []
	for line in comment.splitlines():
		out.append("; " + line if line else ";")
	for k, v in data.meta.items():
		out.append("%s: %s" % (k, v))
	out.append("---")
	out.extend(data.rows)
	with open(path, "w", encoding="utf-8", newline="\n") as f:
		f.write("\n".join(out) + "\n")


# --- walking distances -----------------------------------------------------------------------------

def dijkstra(walk: np.ndarray, start, blocked: np.ndarray | None = None) -> np.ndarray:
	"""Shortest walking distance in tiles from `start` (8 directions, no corner cutting), like
	tools/analyze_map.gd. Unreachable cells get inf."""
	h, w = walk.shape
	ok = walk if blocked is None else (walk & ~blocked)
	dist = np.full((h, w), np.inf)
	sx, sy = start
	if not ok[sy, sx]:
		return dist
	dist[sy, sx] = 0.0
	heap = [(0.0, sx, sy)]
	while heap:
		d, x, y = heapq.heappop(heap)
		if d > dist[y, x]:
			continue
		for dx, dy in DIRS8:
			nx, ny = x + dx, y + dy
			if not (0 <= nx < w and 0 <= ny < h) or not ok[ny, nx]:
				continue
			if dx and dy:
				if not ok[y, nx] or not ok[ny, x]:
					continue
				nd = d + SQRT2
			else:
				nd = d + 1.0
			if nd < dist[ny, nx] - 1e-9:
				dist[ny, nx] = nd
				heapq.heappush(heap, (nd, nx, ny))
	return dist


def path_from(dist: np.ndarray, walk: np.ndarray, goal) -> list:
	"""Walk back down the distance field from `goal` to its 0 cell; [] if unreachable."""
	h, w = walk.shape
	x, y = goal
	if not np.isfinite(dist[y, x]):
		return []
	path = [(x, y)]
	while dist[y, x] > 0:
		best = None
		for dx, dy in DIRS8:
			nx, ny = x + dx, y + dy
			if not (0 <= nx < w and 0 <= ny < h) or not np.isfinite(dist[ny, nx]):
				continue
			if dx and dy and (not walk[y, nx] or not walk[ny, x]):
				continue
			step = SQRT2 if dx and dy else 1.0
			if abs(dist[ny, nx] + step - dist[y, x]) < 1e-6 and (best is None or dist[ny, nx] < dist[best[1], best[0]]):
				best = (nx, ny)
		if best is None:
			break
		x, y = best
		path.append((x, y))
	path.reverse()
	return path


def label(mask: np.ndarray) -> tuple:
	"""4-connected components: (labels array, count)."""
	if _ndimage is not None:
		return _ndimage.label(mask)
	h, w = mask.shape
	lab = np.zeros((h, w), dtype=np.int32)
	n = 0
	for y in range(h):
		for x in range(w):
			if mask[y, x] and not lab[y, x]:
				n += 1
				stack = [(x, y)]
				lab[y, x] = n
				while stack:
					cx, cy = stack.pop()
					for dx, dy in DIRS4:
						nx, ny = cx + dx, cy + dy
						if 0 <= nx < w and 0 <= ny < h and mask[ny, nx] and not lab[ny, nx]:
							lab[ny, nx] = n
							stack.append((nx, ny))
	return lab, n


def disk(h: int, w: int, center, radius: float) -> np.ndarray:
	yy, xx = np.mgrid[0:h, 0:w]
	cx, cy = center
	return (xx - cx) ** 2 + (yy - cy) ** 2 <= radius * radius


def distance_to_wall(walk: np.ndarray) -> np.ndarray:
	"""Chebyshev distance (tiles) from every walkable cell to the nearest solid cell."""
	if _ndimage is not None:
		return _ndimage.distance_transform_cdt(walk, metric="chessboard").astype(float)
	h, w = walk.shape
	d = np.where(walk, np.inf, 0.0)
	for _ in range(max(h, w)):
		p = np.pad(d, 1, constant_values=0.0)
		nb = np.minimum.reduce([p[1 + dy:1 + dy + h, 1 + dx:1 + dx + w] for dx, dy in DIRS8])
		nd = np.minimum(d, nb + 1)
		if np.array_equal(nd, d):
			break
		d = nd
	return d


# --- line of sight ---------------------------------------------------------------------------------

_RAY_CACHE: dict = {}


def ray_offsets(radius: float = SIGHT_TILES) -> list:
	"""[(dx, dy, [intermediate (dx, dy) cells])] for every cell within `radius` (cell centers)."""
	key = round(radius, 3)
	if key in _RAY_CACHE:
		return _RAY_CACHE[key]
	r = int(math.ceil(radius))
	out = []
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if (dx == 0 and dy == 0) or dx * dx + dy * dy > radius * radius:
				continue
			cells = set()
			n = int(max(abs(dx), abs(dy)) * 6) + 1
			for i in range(1, n):
				t = i / n
				# the ray between the two cell centers
				cx = math.floor(0.5 + dx * t)
				cy = math.floor(0.5 + dy * t)
				if (cx, cy) != (0, 0) and (cx, cy) != (dx, dy):
					cells.add((cx, cy))
			out.append((dx, dy, sorted(cells)))
	_RAY_CACHE[key] = out
	return out


def _shift(a: np.ndarray, dx: int, dy: int, fill) -> np.ndarray:
	"""out[y, x] = a[y + dy, x + dx] (fill outside)."""
	h, w = a.shape
	out = np.full_like(a, fill)
	ys0, ys1 = max(0, -dy), min(h, h - dy)
	xs0, xs1 = max(0, -dx), min(w, w - dx)
	if ys0 < ys1 and xs0 < xs1:
		out[ys0:ys1, xs0:xs1] = a[ys0 + dy:ys1 + dy, xs0 + dx:xs1 + dx]
	return out


def visibility_fields(see_from: np.ndarray, opaque: np.ndarray, radius: float = SIGHT_TILES, weights: list | None = None) -> list:
	"""For each weight mask W in `weights`: out[y, x] = number of cells c within `radius` with W[c] true and a
	clear line of sight between (x, y) and c. Only cells in `see_from` get values. Lines are symmetric."""
	weights = weights or [see_from]
	acc = [np.zeros(see_from.shape, dtype=np.int32) for _ in weights]
	for dx, dy, mids in ray_offsets(radius):
		clear = see_from & _shift(~opaque, dx, dy, False)
		for mx, my in mids:
			clear &= ~_shift(opaque, mx, my, True)
			if not clear.any():
				break
		for i, wmask in enumerate(weights):
			acc[i] += clear & _shift(wmask, dx, dy, False)
	return acc


def can_see(opaque: np.ndarray, a, b, radius: float = SIGHT_TILES) -> bool:
	dx, dy = b[0] - a[0], b[1] - a[1]
	if dx * dx + dy * dy > radius * radius:
		return False
	h, w = opaque.shape
	n = int(max(abs(dx), abs(dy)) * 6) + 1
	for i in range(1, n):
		t = i / n
		cx = math.floor(a[0] + 0.5 + dx * t)
		cy = math.floor(a[1] + 0.5 + dy * t)
		if (cx, cy) in (tuple(a), tuple(b)):
			continue
		if not (0 <= cx < w and 0 <= cy < h) or opaque[cy, cx]:
			return False
	return True
