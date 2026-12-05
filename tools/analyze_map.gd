extends SceneTree
## Balance report for tools/map_layout.txt (walking distances and chokepoints).
## Run:  godot --headless --script res://tools/analyze_map.gd [-- layout=res://tools/map_layout.txt]  (default: the museum)
##
## Distances are shortest walking paths in tiles (8 directions, no corner cutting), then
## converted to seconds with the speeds from CLAUDE.md. Doors count as open floor.

var layout_path: String = "res://tools/maps/museum.txt"
const PANTHER_SPEED: float = 342.0 / 64.0   ## tiles per second
const CARRY_SPEED: float = 342.0 * 0.85 / 64.0
const CLOUSEAU_SPEED: float = 324.0 / 64.0
const SQRT2: float = 1.41421356

var _rows: PackedStringArray
var _w: int = 0
var _h: int = 0
var _marks: Dictionary = {}   # symbol -> Array[Vector2i]


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("layout="):
			layout_path = arg.trim_prefix("layout=")
	_rows = FileAccess.get_file_as_string(layout_path).replace("\r", "").trim_suffix("\n").split("\n")
	_h = _rows.size()
	_w = _rows[0].length()
	for y in _h:
		for x in _w:
			var c: String = _rows[y][x]
			if c != "#" and c != "." and c != " ":
				if not _marks.has(c):
					_marks[c] = []
				(_marks[c] as Array).append(Vector2i(x, y))

	var spawn_p: Vector2i = _marks["P"][0]
	var spawn_c: Vector2i = _marks["C"][0]
	var diamond: Vector2i = _marks["$"][0]
	var exits: Array[Vector2i] = []
	for digit in 10:
		if _marks.has(str(digit)):
			exits.append(_center(_marks[str(digit)]))

	print("Map %dx%d tiles" % [_w, _h])
	var d_p: Array = _dijkstra(spawn_p, {})
	var d_c: Array = _dijkstra(spawn_c, {})
	var d_d: Array = _dijkstra(diamond, {})
	print("Spawn -> diamond:  Panther %.1f s (%.0f tiles)   Clouseau %.1f s (%.0f tiles)" % [
		_at(d_p, diamond) / PANTHER_SPEED, _at(d_p, diamond), _at(d_c, diamond) / CLOUSEAU_SPEED, _at(d_c, diamond)])
	print("Diamond -> exit (Panther carrying | Clouseau free) and spawn -> exit:")
	for i in exits.size():
		print("  exit %d  Panther(carry) %.1f s   Clouseau from vault %.1f s   Clouseau from his spawn %.1f s   Panther from his spawn %.1f s" % [
			i, _at(d_d, exits[i]) / CARRY_SPEED, _at(d_d, exits[i]) / CLOUSEAU_SPEED,
			_at(d_c, exits[i]) / CLOUSEAU_SPEED, _at(d_p, exits[i]) / PANTHER_SPEED])

	# Chokepoints: block every door group in turn.
	var groups: Array = _door_groups()
	print("Doors: %d" % groups.size())
	var worst_detour: float = 0.0
	var bad: int = 0
	for group: Array in groups:
		var blocked: Dictionary = {}
		for cell: Vector2i in group:
			blocked[cell] = true
		var d: Array = _dijkstra(diamond, blocked)
		var reachable: bool = _at(_dijkstra(spawn_p, blocked), diamond) < 1e8 and _at(_dijkstra(spawn_c, blocked), diamond) < 1e8
		var detour: float = 0.0
		for e: Vector2i in exits:
			if _at(d, e) >= 1e8:
				reachable = false
			else:
				detour = maxf(detour, _at(d, e) - _at(d_d, e))
		if not reachable:
			bad += 1
			print("  CHOKEPOINT: door at %s cuts the map" % group[0])
		worst_detour = maxf(worst_detour, detour)
	print("Chokepoint doors: %d (want 0). Worst single-door detour to an exit: +%.0f tiles" % [bad, worst_detour])
	quit(0)


func _center(cells: Array) -> Vector2i:
	var sum := Vector2i.ZERO
	for cell: Vector2i in cells:
		sum += cell
	@warning_ignore("integer_division")
	return sum / cells.size()


func _at(dist: Array, cell: Vector2i) -> float:
	return dist[cell.y * _w + cell.x]


func _passable(cell: Vector2i, blocked: Dictionary) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= _w or cell.y >= _h:
		return false
	return _rows[cell.y][cell.x] != "#" and not blocked.has(cell)


func _dijkstra(start: Vector2i, blocked: Dictionary) -> Array:
	var dist: Array = []
	dist.resize(_w * _h)
	dist.fill(1e9)
	dist[start.y * _w + start.x] = 0.0
	var queue: Array[Vector2i] = [start]
	var steps: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		var here: float = _at(dist, cell)
		for step: Vector2i in steps:
			var next: Vector2i = cell + step
			if not _passable(next, blocked):
				continue
			var cost: float = 1.0
			if step.x != 0 and step.y != 0:
				if not _passable(cell + Vector2i(step.x, 0), blocked) or not _passable(cell + Vector2i(0, step.y), blocked):
					continue
				cost = SQRT2
			if here + cost < _at(dist, next) - 0.0001:
				dist[next.y * _w + next.x] = here + cost
				queue.append(next)
	return dist


func _door_groups() -> Array:
	var open: Dictionary = {}
	for cell: Vector2i in _marks.get("D", []):
		open[cell] = true
	var groups: Array = []
	for start: Vector2i in _marks.get("D", []):
		if not open.has(start):
			continue
		var group: Array = []
		var stack: Array[Vector2i] = [start]
		open.erase(start)
		while not stack.is_empty():
			var cell: Vector2i = stack.pop_back()
			group.append(cell)
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if open.has(cell + step):
					open.erase(cell + step)
					stack.append(cell + step)
		groups.append(group)
	return groups
