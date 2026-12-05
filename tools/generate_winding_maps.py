#!/usr/bin/env python3
"""Writes three winding maps with big open spaces: tools/maps/serpent_gallery.txt,
tools/maps/sculpture_garden.txt and tools/maps/grand_atrium.txt.

Run:   python3 tools/generate_winding_maps.py
Then for each <id>:
       godot --headless --script res://tools/build_map.gd -- layout=res://tools/maps/<id>.txt out=res://scenes/world/maps/<id>.tscn
       godot --headless --script res://tools/analyze_map.gd -- layout=res://tools/maps/<id>.txt

Design rules (from multiplayer / stealth level design write-ups):
- loops everywhere: no single door or corridor cuts the map, so the Panther can always run around Clouseau;
- "prospect and refuge": big open halls (chase, read the other player) linked by winding corridors and
  side alcoves (hide, break line of sight);
- cover pillars inside every hall so the 8-tile sight circle is broken up;
- a mirror image (top = bottom): the Panther starts top-left, Clouseau bottom-left, the diamond is in a
  vault on the middle row at the right, so both have the same distances to everything.

Tile rules the builder needs: horizontal walls at least 2 tiles thick (the 3/4 wall drawing), corridors at
least 2 tiles wide, doors 2x2 in horizontal walls and 1x3 in vertical walls. `_clean()` enforces the first two.
Exits: 0 = Panther's corner, 1 = Clouseau's corner, 2 / 3 = top / bottom middle.
"""

import math
import os
from collections import deque

W = 100
H = 47
MID = H // 2  # 23: the middle row, its own mirror image
MIRROR_SYMBOL = {"P": "C", "C": "P", "0": "1", "1": "0", "2": "3", "3": "2", "n": "s", "s": "n"}
HERE = os.path.dirname(os.path.abspath(__file__))


class Grid:
	def __init__(self) -> None:
		self.g = [["#"] * W for _ in range(H)]

	def inside(self, x: int, y: int) -> bool:
		return 1 <= x < W - 1 and 2 <= y < H - 2

	def set(self, x: int, y: int, c: str) -> None:
		if self.inside(x, y):
			self.g[y][x] = c

	def rect(self, x: int, y: int, w: int, h: int, c: str = ".") -> None:
		for yy in range(y, y + h):
			for xx in range(x, x + w):
				self.set(xx, yy, c)

	def ellipse(self, cx: float, cy: float, rx: float, ry: float, c: str = ".") -> None:
		for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
			for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
				if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0:
					self.set(x, y, c)

	def brush(self, x: float, y: float, width: int) -> None:
		half = (width - 1) / 2.0
		x0 = int(math.floor(x - half + 0.5))
		y0 = int(math.floor(y - half + 0.5))
		self.rect(x0, y0, width, width)

	def path(self, points: list, width: int = 3, wave: float = 0.0, waves: float = 0.0) -> None:
		"""A smooth (Catmull-Rom) corridor through the points; `wave` adds a sideways sine wiggle
		of that many tiles, `waves` times along each segment."""
		pts = [points[0]] + list(points) + [points[-1]]
		for i in range(1, len(pts) - 2):
			p0, p1, p2, p3 = pts[i - 1], pts[i], pts[i + 1], pts[i + 2]
			seg_len = math.dist(p1, p2)
			steps = max(2, int(seg_len * 3))
			nx, ny = 0.0, 0.0
			if seg_len > 0:
				nx, ny = -(p2[1] - p1[1]) / seg_len, (p2[0] - p1[0]) / seg_len
			for s in range(steps + 1):
				t = s / steps
				t2, t3 = t * t, t * t * t
				x = 0.5 * ((2 * p1[0]) + (-p0[0] + p2[0]) * t + (2 * p0[0] - 5 * p1[0] + 4 * p2[0] - p3[0]) * t2
					+ (-p0[0] + 3 * p1[0] - 3 * p2[0] + p3[0]) * t3)
				y = 0.5 * ((2 * p1[1]) + (-p0[1] + p2[1]) * t + (2 * p0[1] - 5 * p1[1] + 4 * p2[1] - p3[1]) * t2
					+ (-p0[1] + 3 * p1[1] - 3 * p2[1] + p3[1]) * t3)
				if wave > 0.0:
					off = wave * math.sin(t * math.pi * 2.0 * waves)
					x += nx * off
					y += ny * off
				self.brush(x, y, width)

	def pillar(self, x: int, y: int, w: int = 2, h: int = 2) -> None:
		self.rect(x, y, w, h, "#")

	def camera(self, x: int, y: int) -> None:
		"""A camera looking down, on the floor cell right under the wall above (x, y)."""
		while self.g[y][x] == "#":
			y += 1
		while y > 2 and self.g[y - 1][x] != "#":
			y -= 1
		assert self.g[y][x] == ".", "camera at %d,%d is on '%s'" % (x, y, self.g[y][x])
		self.g[y][x] = "s"

	def vault(self, x: int, ring: int = 4) -> tuple:
		"""A vault on the middle row: 13x13 walls, 11x9 inside, a `ring`-wide floor ring around it,
		doors north / south (2x2) and west / east (1x3), two cover pillars and a laser gate.
		Returns the diamond cell."""
		top = MID - 6
		self.rect(x - ring, top - ring, 13 + 2 * ring, 13 + 2 * ring, ".")
		self.rect(x, top, 13, 13, "#")
		self.rect(x + 1, top + 2, 11, 9, ".")
		self.pillar(x + 2, top + 3)
		self.pillar(x + 9, top + 3)
		self.rect(x + 4, top + 4, 5, 1, "h")       # laser gate between the pillars (mirrored below)
		self.rect(x + 6, top, 2, 2, "D")            # north door (south by mirror)
		self.rect(x, MID - 1, 1, 3, "D")            # west door
		self.rect(x + 12, MID - 1, 1, 3, "D")       # east door
		self.rect(x + 3, top - ring, 1, ring, "v")  # lasers across the ring's north arm
		self.rect(x + 10, top - ring, 1, ring, "v")
		return (x + 6, MID)

	# --- finishing ---------------------------------------------------------------------------------

	def mirror(self) -> None:
		for y in range(MID + 1, H):
			src = self.g[H - 1 - y]
			self.g[y] = [MIRROR_SYMBOL.get(c, c) for c in src]

	def is_wall(self, x: int, y: int) -> bool:
		return not (0 <= x < W and 0 <= y < H) or self.g[y][x] == "#"

	def clean(self) -> None:
		"""Symmetric fix-ups until nothing changes: 1-tall walls become floor, 1-wide floor slits become
		wall, small wall crumbs become floor."""
		changed = True
		rounds = 0
		while changed:
			rounds += 1
			assert rounds < 200, "clean() does not settle"
			changed = False
			fixes = []   # decided on the unchanged grid, so the fix-ups stay a mirror image
			for y in range(2, H - 2):
				for x in range(1, W - 1):
					c = self.g[y][x]
					if c == "#":
						# (a wall notch between two walls stays, or it would flip back as a 1-wide slit)
						if not self.is_wall(x, y - 1) and not self.is_wall(x, y + 1) and not (
							self.is_wall(x - 1, y) and self.is_wall(x + 1, y)):
							fixes.append((x, y, "."))
					elif c == ".":
						if (self.is_wall(x - 1, y) and self.is_wall(x + 1, y)) or (
							self.is_wall(x, y - 1) and self.is_wall(x, y + 1)):
							fixes.append((x, y, "#"))
			for x, y, c in fixes:
				self.g[y][x] = c
			changed = bool(fixes)
			changed = self._remove_crumbs() or changed

	def _remove_crumbs(self) -> bool:
		seen = set()
		changed = False
		for y in range(2, H - 2):
			for x in range(1, W - 1):
				if self.g[y][x] != "#" or (x, y) in seen:
					continue
				comp, border = [], False
				q = deque([(x, y)])
				seen.add((x, y))
				while q:
					cx, cy = q.popleft()
					comp.append((cx, cy))
					if cx <= 0 or cy <= 1 or cx >= W - 1 or cy >= H - 2:
						border = True
					for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
						nx, ny = cx + dx, cy + dy
						if 0 <= nx < W and 0 <= ny < H and (nx, ny) not in seen and self.g[ny][nx] == "#":
							seen.add((nx, ny))
							q.append((nx, ny))
				if not border and len(comp) < 4:
					for cx, cy in comp:
						self.g[cy][cx] = "."
					changed = True
		return changed

	def find(self, c: str) -> list:
		return [(x, y) for y in range(H) for x in range(W) if self.g[y][x] == c]

	def distances(self, start: tuple) -> dict:
		"""Walking distance in tiles (8 directions, no corner cutting), like tools/analyze_map.gd."""
		dist = {start: 0.0}
		q = deque([start])
		while q:
			x, y = q.popleft()
			for dx in (-1, 0, 1):
				for dy in (-1, 0, 1):
					if dx == 0 and dy == 0:
						continue
					nx, ny = x + dx, y + dy
					if self.is_wall(nx, ny):
						continue
					if dx and dy and (self.is_wall(x + dx, y) or self.is_wall(x, y + dy)):
						continue
					d = dist[(x, y)] + (1.4142 if dx and dy else 1.0)
					if d < dist.get((nx, ny), 1e9) - 1e-4:
						dist[(nx, ny)] = d
						q.append((nx, ny))
		return dist

	def finish(self, name: str) -> None:
		self.mirror()
		self.clean()
		cameras = len(self.find("n")) + len(self.find("s"))
		p = self.find("P")[0]
		reach = self.distances(p)
		for y in range(H):
			for x in range(W):
				if self.g[y][x] != "#" and (x, y) not in reach:
					self.g[y][x] = "#"   # cut off pockets
		self.clean()
		reach = self.distances(p)
		for c in "C$0123":
			for cell in self.find(c):
				assert cell in reach, "%s: '%s' at %s cannot be reached" % (name, c, cell)
		for y in range(H):
			assert self.g[y] == [MIRROR_SYMBOL.get(c, c) for c in self.g[H - 1 - y]], "%s: not a mirror" % name
		assert len(self.find("n")) + len(self.find("s")) == cameras, "%s: a camera was lost" % name
		c = self.find("C")[0]
		d = self.find("$")[0]
		print("%-17s spawn->diamond %.0f tiles, Panther<->Clouseau %.0f tiles, floor %d%%" % (
			name, reach[d], reach[c], 100 * len(reach) // (W * H)))
		with open(os.path.join(HERE, "maps", name + ".txt"), "w", newline="\n") as f:
			f.write("\n".join("".join(row) for row in self.g) + "\n")


def corner_start(g: Grid, room_w: int = 9, room_h: int = 6) -> None:
	"""The Panther's corner room with exit 0 and the spawn (Clouseau's by mirror)."""
	g.rect(1, 2, room_w, room_h)
	g.rect(1, 2, 2, 2, "0")
	g.set(2, 6, "P")


# --- Map 1: Serpent Gallery -------------------------------------------------------------------------
# One gallery that snakes through each half like an S (right, back left, right again) with a hall at
# every bend. Short cuts through the walls between the snake's arms make loops, and both snakes end
# in one long central hall in front of the vault.
def serpent_gallery() -> None:
	g = Grid()
	corner_start(g, 8, 5)
	# the snake: three arms with 3-row walls between them
	g.path([(5, 4), (33, 4)], width=3, wave=1.0, waves=2.0)          # arm 1 (rows 2..6)
	g.rect(31, 2, 10, 11)                                              # bend hall east
	g.pillar(34, 5)
	g.pillar(37, 8)
	g.path([(33, 11), (9, 11)], width=3, wave=0.6, waves=2.0)         # arm 2 (rows 10..12)
	g.ellipse(7.5, 15, 6, 4.5)                                         # bend hall west
	g.pillar(7, 14)
	g.path([(10, 18), (36, 18)], width=3, wave=1.0, waves=2.5)        # arm 3 (rows 16..20)
	g.path([(4, 18), (4, MID)], width=3)                               # west link to the other snake
	# short cuts through the walls between the arms (loops)
	g.path([(19, 5), (19, 10)], width=3)
	g.path([(26, 11), (26, 17)], width=3)
	# the long central hall (prospect) with pillars (refuge)
	g.ellipse(50, MID, 13, 8.5)
	for px in (42, 48, 54):
		g.pillar(px, 17)
	g.pillar(44, 21, 3, 2)
	g.pillar(53, 21, 3, 2)
	g.path([(38, 12), (42, 16)], width=3)                              # bend hall east -> central hall
	# the upper route: over the top to a side gallery, then down to the vault ring
	g.path([(40, 4), (56, 4)], width=3, wave=1.0, waves=1.5)
	g.rect(56, 2, 13, 8)
	g.pillar(59, 4)
	g.pillar(65, 4)
	g.path([(67, 9), (72, 11), (77, 14)], width=3)
	g.path([(60, 9), (59, 15)], width=3, wave=1.0, waves=1.0)         # side gallery -> central hall
	# exit 2 alcove at the top middle
	g.rect(46, 2, 2, 2, "2")
	# central hall to the vault (middle row, its own mirror image)
	g.path([(62, MID), (78, MID)], width=3, wave=1.5, waves=1.0)
	diamond = g.vault(82)
	g.set(diamond[0], diamond[1], "$")
	g.camera(36, 4)
	g.camera(48, 16)
	g.camera(62, 4)
	g.finish("serpent_gallery")


# --- Map 2: Sculpture Garden ------------------------------------------------------------------------
# Round courtyards (big open spaces) with a sculpture or fountain in the middle, linked by
# meandering garden paths. Several paths into every courtyard, so it is all loops.
def sculpture_garden() -> None:
	g = Grid()
	corner_start(g, 8, 5)
	courts = [
		(14, 9, 5.5, 4.5),    # first courtyard near the Panther's start
		(33, 8, 7, 5.5),      # north courtyard
		(54, 7, 6.5, 4.5),    # top middle courtyard (exit 2)
		(36, MID, 9, 6),      # the great lawn on the middle row
		(60, MID, 7, 5.5),    # courtyard before the vault
		(70, 9, 5.5, 4.5),    # north-east courtyard
	]
	for cx, cy, rx, ry in courts:
		g.ellipse(cx, cy, rx, ry)
	# sculptures / fountains (cover)
	g.pillar(13, 8)
	g.ellipse(33, 8, 2.2, 1.6, "#")
	g.pillar(51, 6)
	g.pillar(56, 6)
	g.rect(33, MID - 3, 7, 2, "#")            # long hedge on the lawn (mirrored below the middle row)
	g.pillar(28, MID - 1, 2, 3)
	g.pillar(43, MID - 1, 2, 3)
	g.pillar(59, MID - 4, 3, 2)
	g.pillar(69, 8)
	# meandering paths (3 wide)
	g.path([(7, 5), (11, 7)], width=3)
	g.path([(19, 9), (26, 7)], width=3, wave=1.5, waves=1.0)
	g.path([(16, 13), (23, 16), (29, 12)], width=3, wave=1.0, waves=1.0)
	g.path([(40, 8), (48, 7)], width=3, wave=1.5, waves=1.0)
	g.path([(32, 13), (34, 17)], width=3, wave=1.0, waves=0.5)
	g.path([(11, 13), (8, 17), (14, MID - 1), (27, MID)], width=3, wave=1.0, waves=1.0)
	g.path([(55, 11), (58, 18)], width=3, wave=1.0, waves=1.0)
	g.path([(45, MID - 2), (53, MID)], width=3, wave=1.0, waves=0.5)
	g.path([(60, 6), (65, 8)], width=3, wave=1.0, waves=1.0)
	g.path([(69, 13), (66, 18)], width=3)
	g.path([(75, 10), (78, 13)], width=3)
	g.path([(66, MID), (78, MID)], width=3, wave=1.5, waves=1.0)
	g.path([(41, 13), (49, 11)], width=3)
	# exit 2 at the top middle
	g.rect(53, 2, 2, 2, "2")
	diamond = g.vault(82)
	g.set(diamond[0], diamond[1], "$")
	g.camera(33, 4)
	g.camera(36, 18)
	g.camera(60, 18)
	g.finish("sculpture_garden")


# --- Map 3: Grand Atrium ----------------------------------------------------------------------------
# One huge open atrium across the middle of the map, full of display cases and benches, ringed by
# winding switch-back corridors. The corridors are safe and slow, the atrium is fast and exposed.
def grand_atrium() -> None:
	g = Grid()
	corner_start(g, 6, 5)
	# the atrium (the two halves together make one big oval on the middle row)
	g.ellipse(45, MID, 23, 9)
	# display cases and benches: a loose grid, cover but no wall
	for px, py in ((31, 16), (39, 15), (47, 15), (55, 16), (27, 20), (35, 19), (43, 19), (51, 19), (59, 20)):
		g.pillar(px, py)
	g.pillar(39, MID - 1, 2, 3)
	g.pillar(51, MID - 1, 2, 3)
	# switch-back corridors along the top (refuge): zig-zags, 3 wide, with thick walls between
	g.path([(5, 4), (16, 4), (16, 9), (10, 9), (10, 13)], width=3)
	g.path([(16, 4), (28, 4), (28, 9), (22, 9), (22, 14), (27, 15)], width=3)
	g.path([(28, 4), (40, 4), (40, 9), (34, 9), (34, 13)], width=3)
	g.path([(40, 4), (54, 4), (54, 9), (46, 9), (46, 13)], width=3)
	g.path([(54, 4), (68, 4), (68, 9), (60, 9), (60, 14)], width=3)
	g.path([(68, 4), (74, 6), (78, 13)], width=3)
	# reading rooms off the corridors (hiding spots)
	g.rect(3, 9, 5, 5)
	g.path([(7, 11), (10, 11)], width=3)
	g.rect(30, 6, 3, 3)
	g.rect(62, 6, 3, 3)
	# west gallery: from the reading room down the left edge to the atrium's west tip
	g.path([(5, 13), (5, 19), (12, MID - 1), (23, MID)], width=3, wave=1.0, waves=1.0)
	g.path([(10, 13), (15, 18), (24, 18)], width=3)
	# exit 2 at the top middle
	g.rect(47, 2, 2, 2, "2")
	# atrium to the vault ring
	g.path([(67, MID), (78, MID)], width=3, wave=1.0, waves=1.0)
	g.path([(64, 16), (72, 15), (78, 15)], width=3)
	diamond = g.vault(82)
	g.set(diamond[0], diamond[1], "$")
	g.camera(31, 18)                          # cameras on the atrium's north edge
	g.camera(43, 15)
	g.camera(52, 15)
	g.finish("grand_atrium")


def preview(names: list) -> None:
	"""docs/winding_maps_preview.png: the three maps under each other (walls dark, floor light)."""
	try:
		from PIL import Image, ImageDraw
	except ImportError:
		print("no Pillow: skipping the preview")
		return
	colors = {"#": (52, 40, 56), ".": (226, 214, 190), "D": (150, 96, 50), "P": (240, 90, 170),
		"C": (120, 80, 40), "$": (60, 200, 230), "h": (230, 40, 40), "v": (230, 40, 40),
		"n": (250, 200, 40), "s": (250, 200, 40)}
	s = 6
	img = Image.new("RGB", (W * s, len(names) * (H * s + 24)), (20, 16, 24))
	draw = ImageDraw.Draw(img)
	for i, name in enumerate(names):
		oy = i * (H * s + 24) + 20
		draw.text((4, oy - 16), name, fill=(255, 255, 255))
		rows = open(os.path.join(HERE, "maps", name + ".txt")).read().split("\n")
		for y, row in enumerate(rows[:H]):
			for x, c in enumerate(row):
				col = colors.get(c, (90, 200, 90))  # exits green
				draw.rectangle([x * s, oy + y * s, x * s + s - 1, oy + y * s + s - 1], fill=col)
	img.save(os.path.join(HERE, "..", "docs", "winding_maps_preview.png"))


if __name__ == "__main__":
	serpent_gallery()
	sculpture_garden()
	grand_atrium()
	preview(["serpent_gallery", "sculpture_garden", "grand_atrium"])
