extends SceneTree
## Writes tools/maps/museum.txt: one big labyrinth, vault with the diamond at the far right.
## Run:  godot --headless --script res://tools/generate_museum.gd [-- seed=N]
## Then: godot --headless --script res://tools/build_map.gd -- layout=res://tools/maps/museum.txt out=res://scenes/world/maps/museum.tscn
##       godot --headless --script res://tools/analyze_map.gd (distances and chokepoints)
##
## The Panther starts in the top-left corner, Clouseau in the bottom-left corner, the diamond is in the vault
## on the right, on the middle row. The map is a mirror image (top = bottom), so both players have the same
## distances to everything. The labyrinth is a grid of 2-tile-wide corridors (walls are 1 tile thick
## vertically and 2 tiles thick horizontally, which the tile drawing needs). It is a random spanning tree
## (forks and dead ends) plus extra openings (loops, so there is more than one route).
## Without `seed=N` the script tries SEEDS seeds and keeps the one closest to the targets below.

const W: int = 105
const H: int = 47
const SEEDS: int = 300
## Maze size in cells. Rows 0..4 mirror rows 10..6; row 5 is the middle row (3 tiles tall).
const COLS: int = 28
const ROWS: int = 11
const MID_ROW: int = 5
## Extra wall openings as a share of the cells (loops).
const LOOP_SHARE: float = 0.18
## Targets in tiles of walking distance.
const TARGET_SPAWN_TO_DIAMOND: float = 130.0
const TARGET_DIAMOND_TO_NEAR_EXIT: float = 80.0    # exits 2 and 3 (top / bottom middle)
const TARGET_DIAMOND_TO_FAR_EXIT: float = 135.0    # exits 0 and 1 (the start corners)

var _g: Array = []
var _row_y: Array[int] = []
var _row_h: Array[int] = []

## Open arenas where the fights happen: [first col, last col, first row, last row, kind]. A cell block is cleared of
## all inner walls and gets cover pillars. "hall" blocks sit on the middle row (they are their own mirror image);
## "room" blocks are in the top rows and get a mirrored twin at the bottom. Every arena gets openings on its sides.
const ARENAS: Array = [
	[5, 9, 4, 6, "hall", false],      # west hall, a first place to meet
	[12, 17, 3, 7, "hall", true],     # the big plaza in the middle
	[21, 25, 3, 7, "hall", true],     # the hall in front of the vault
	[11, 15, 0, 1, "room", false],    # side rooms (exit 2 / 3 is in this one)
	[20, 24, 0, 1, "room", false],
]


func _initialize() -> void:
	# Row positions: rows 0..4 are 2 tall with 2-tile walls, row 5 is 3 tall, rows 6..10 mirror 4..0.
	var y: int = 2
	for r in ROWS:
		var h: int = 3 if r == MID_ROW else 2
		_row_y.append(y)
		_row_h.append(h)
		y += h + 2

	var fixed_seed: int = -1
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("seed="):
			fixed_seed = int(arg.get_slice("=", 1))
	var best_seed: int = 1
	var best_score: float = INF
	var seeds: Array = [fixed_seed] if fixed_seed >= 0 else range(1, SEEDS + 1)
	for s: int in seeds:
		_build(s)
		var score: float = _score()
		if score < best_score:
			best_score = score
			best_seed = s
	_build(best_seed)
	var lines: PackedStringArray = []
	for row in H:
		lines.append("".join(_g[row]))
	var file := FileAccess.open("res://tools/maps/museum.txt", FileAccess.WRITE)
	file.store_string("\n".join(lines) + "\n")
	file.close()
	print("generate_museum: seed %d, score %.1f -> tools/maps/museum.txt" % [best_seed, best_score])
	quit(0)


func _build(seed_value: int) -> void:
	_g = []
	for row in H:
		var cells: Array = []
		cells.resize(W)
		cells.fill("#")
		_g.append(cells)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_carve_maze(rng)
	_carve_arenas()

	# Vault wing on the right: a 4-wide ring corridor around the vault.
	_fill(Rect2i(85, 13, 19, 21), ".")            # ring + vault area
	_fill(Rect2i(89, 17, 11, 13), "#")            # vault walls
	_fill(Rect2i(90, 19, 9, 9), ".")              # vault interior
	_both(Rect2i(91, 20, 2, 2), "#")              # vault pillars (mirrored below)
	_both(Rect2i(96, 20, 2, 2), "#")

	# Doors (mirrored copies are added automatically).
	_both(Rect2i(93, 17, 3, 2), "D")              # vault north (south by mirror)
	_fill(Rect2i(89, 22, 1, 3), "D")              # vault west
	_fill(Rect2i(99, 22, 1, 3), "D")              # vault east
	_both(Rect2i(84, 14, 1, 2), "D")              # maze - ring
	_fill(Rect2i(84, 22, 1, 3), "D")              # maze - ring, middle

	# Hazards: laser barriers (h / v) and cameras (n s e w = look direction).
	_both(Rect2i(91, 13, 1, 4), "v")              # ring north arm, left of the vault door
	_both(Rect2i(97, 13, 1, 4), "v")              # ring north arm, right of the vault door
	_both(Rect2i(93, 21, 3, 1), "h")              # gate between the pillars in front of the diamond
	_camera(85, 13, "s")                          # ring corners look down the side arms
	_camera(103, 13, "s")
	_camera(45, 14, "s")                          # arena cameras (the middle plaza and the hall before the vault)
	_camera(70, 14, "s")

	# Exits, spawns, diamond.
	_fill(Rect2i(1, 2, 2, 2), "0", false)         # Panther's corner
	_fill(Rect2i(1, 43, 2, 2), "1", false)        # Clouseau's corner
	_fill(Rect2i(40, 2, 2, 2), "2", false)        # top middle
	_fill(Rect2i(40, 43, 2, 2), "3", false)       # bottom middle
	_g[6][1] = "P"
	_g[H - 1 - 6][1] = "C"
	_g[23][94] = "$"


func _cell_x(c: int) -> int:
	return 1 + 3 * c


func _carve_maze(rng: RandomNumberGenerator) -> void:
	for r in ROWS:
		for c in COLS:
			_fill(Rect2i(_cell_x(c), _row_y[r], 2, _row_h[r]), ".")

	# Random spanning tree over rows 0..MID_ROW (depth first: long winding corridors with forks and
	# dead ends). Every opening is also made in the mirrored rows.
	var open: Dictionary = {}
	var visited: Dictionary = {}
	var stack: Array[Vector2i] = [Vector2i(rng.randi_range(0, COLS - 1), rng.randi_range(0, MID_ROW))]
	visited[stack[0]] = true
	while not stack.is_empty():
		var cell: Vector2i = stack[stack.size() - 1]
		var options: Array[Vector2i] = []
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + step
			if next.x >= 0 and next.y >= 0 and next.x < COLS and next.y <= MID_ROW and not visited.has(next):
				options.append(next)
		if options.is_empty():
			stack.pop_back()
			continue
		var chosen: Vector2i = options[rng.randi_range(0, options.size() - 1)]
		visited[chosen] = true
		_open_mirrored(cell, chosen)
		open[_edge_key(cell, chosen)] = true
		stack.append(chosen)

	# The Panther's start cell (0,1) always opens onto his exit mat (0,0).
	_open_mirrored(Vector2i(0, 0), Vector2i(0, 1))
	open[_edge_key(Vector2i(0, 0), Vector2i(0, 1))] = true

	# Extra openings: loops.
	var closed: Array = []
	for r in MID_ROW + 1:
		for c in COLS:
			for step: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
				var next := Vector2i(c, r) + step
				if next.x < COLS and next.y <= MID_ROW and not open.has(_edge_key(Vector2i(c, r), next)):
					closed.append([Vector2i(c, r), next])
	var extra: int = roundi(COLS * (MID_ROW + 1) * LOOP_SHARE)
	for i in mini(extra, closed.size()):
		var pick: int = rng.randi_range(0, closed.size() - 1)
		var pair: Array = closed[pick]
		closed.remove_at(pick)
		_open_mirrored(pair[0], pair[1])


func _edge_key(a: Vector2i, b: Vector2i) -> String:
	return "%d,%d,%d,%d" % [mini(a.x, b.x), mini(a.y, b.y), maxi(a.x, b.x), maxi(a.y, b.y)]


func _open_mirrored(a: Vector2i, b: Vector2i) -> void:
	_open_between(a, b)
	_open_between(Vector2i(a.x, ROWS - 1 - a.y), Vector2i(b.x, ROWS - 1 - b.y))


## Carve the wall between two neighbouring cells.
func _open_between(a: Vector2i, b: Vector2i) -> void:
	var first: Vector2i = a if (a.x < b.x or a.y < b.y) else b
	if a.y == b.y:
		_fill(Rect2i(_cell_x(first.x) + 2, _row_y[first.y], 1, _row_h[first.y]), ".")
	else:
		_fill(Rect2i(_cell_x(first.x), _row_y[first.y] + _row_h[first.y], 2, 2), ".")


## Fill a rectangle; `mirrored_copy` also fills its mirror image (top <-> bottom).
func _fill(rect: Rect2i, symbol: String, mirrored_copy: bool = false) -> void:
	for yy in range(rect.position.y, rect.end.y):
		for xx in range(rect.position.x, rect.end.x):
			_g[yy][xx] = symbol
	if mirrored_copy:
		_fill(Rect2i(rect.position.x, H - rect.end.y, rect.size.x, rect.size.y), symbol, false)


func _both(rect: Rect2i, symbol: String) -> void:
	_fill(rect, symbol, true)


func _camera(x: int, y: int, look: String) -> void:
	var mirrored: Dictionary = {"n": "s", "s": "n", "e": "e", "w": "w"}
	_g[y][x] = look
	_g[H - 1 - y][x] = mirrored[look]


## Lower is better: distances close to the targets.
func _score() -> float:
	var from_spawn: Array = _dijkstra(Vector2i(1, 6))
	var spawn_to_diamond: float = from_spawn[23 * W + 94]
	if spawn_to_diamond >= 1e8:
		return INF
	var from_diamond: Array = _dijkstra(Vector2i(94, 23))
	var total: float = 2.0 * absf(spawn_to_diamond - TARGET_SPAWN_TO_DIAMOND)
	for exit_cell: Vector2i in [Vector2i(2, 3), Vector2i(2, 43)]:
		var far: float = from_diamond[exit_cell.y * W + exit_cell.x]
		if far >= 1e8:
			return INF
		total += absf(far - TARGET_DIAMOND_TO_FAR_EXIT)
	for exit_cell: Vector2i in [Vector2i(41, 3), Vector2i(41, 43)]:
		var near: float = from_diamond[exit_cell.y * W + exit_cell.x]
		if near >= 1e8:
			return INF
		total += absf(near - TARGET_DIAMOND_TO_NEAR_EXIT)
	return total


func _dijkstra(start: Vector2i) -> Array:
	var dist: Array = []
	dist.resize(W * H)
	dist.fill(1e9)
	dist[start.y * W + start.x] = 0.0
	var queue: Array[Vector2i] = [start]
	var steps: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		var here: float = dist[cell.y * W + cell.x]
		for step: Vector2i in steps:
			var next: Vector2i = cell + step
			if next.x < 0 or next.y < 0 or next.x >= W or next.y >= H or _g[next.y][next.x] == "#":
				continue
			var cost: float = 1.0
			if step.x != 0 and step.y != 0:
				if _g[cell.y][cell.x + step.x] == "#" or _g[cell.y + step.y][cell.x] == "#":
					continue
				cost = 1.41421356
			if here + cost < dist[next.y * W + next.x] - 0.0001:
				dist[next.y * W + next.x] = here + cost
				queue.append(next)
	return dist


## Clear every arena of inner walls, open its sides, and put cover pillars in it.
func _carve_arenas() -> void:
	for arena: Array in ARENAS:
		var c0: int = arena[0]
		var c1: int = arena[1]
		var r0: int = arena[2]
		var r1: int = arena[3]
		var is_hall: bool = arena[4] == "hall"
		var x0: int = _cell_x(c0)
		var y0: int = _row_y[r0]
		var width: int = (c1 - c0) * 3 + 2
		var height: int = _row_y[r1] + _row_h[r1] - y0
		_fill(Rect2i(x0, y0, width, height), ".", not is_hall)
		# Openings on the sides (the mirrored twin gets its own).
		@warning_ignore("integer_division")
		var cm: int = (c0 + c1) / 2
		@warning_ignore("integer_division")
		var rm: int = (r0 + r1) / 2
		_open_mirrored(Vector2i(c0, rm), Vector2i(c0 - 1, rm))
		_open_mirrored(Vector2i(c1, rm), Vector2i(c1 + 1, rm))
		if r1 < ROWS - 1:
			_open_mirrored(Vector2i(cm, r1), Vector2i(cm, r1 + 1))
		if r0 > 0:
			_open_mirrored(Vector2i(cm, r0), Vector2i(cm, r0 - 1))
		# Cover: 2x2 pillars (mirrored), and a tall block in the middle of the big halls.
		if is_hall:
			var px: int = x0 + 3
			while px + 2 <= x0 + width - 3:
				_both(Rect2i(px, y0 + 2, 2, 2), "#")
				px += 6
			if arena[5]:
				@warning_ignore("integer_division")
				_fill(Rect2i(x0 + (width - 2) / 2, 21, 2, 5), "#")
		else:
			_both(Rect2i(x0 + 3, y0 + 2, 2, 2), "#")
			_both(Rect2i(x0 + width - 5, y0 + 2, 2, 2), "#")
