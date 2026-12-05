extends SceneTree
## Writes three small, mirror-symmetric (top = bottom) maps: tools/maps/gallery.txt, arena.txt, crossroads.txt.
## Run:  godot --headless --script res://tools/generate_small_maps.gd
## Then build each one, for example:
##   godot --headless --script res://tools/build_map.gd -- layout=res://tools/maps/gallery.txt out=res://scenes/world/maps/gallery.tscn
## Every shape is drawn once in the top half; `_put` mirrors it into the bottom half (P -> C, 0 -> 1, 2 -> 3, n <-> s),
## so both players always have the same distances. Rooms are 9-10 tiles tall, corridors 4-5 wide,
## horizontal walls 2 thick (doors 2x2), vertical walls 1 thick (doors 1x2 / 1x3).

const H: int = 31   ## odd: row 15 is the axis of the mirror

var _grid: Array = []
var _w: int = 0


func _initialize() -> void:
	_gallery()
	_save("gallery")
	_arena()
	_save("arena")
	_crossroads()
	_save("crossroads")
	quit(0)


func _begin(width: int) -> void:
	_w = width
	_grid = []
	for y in H:
		var row: Array = []
		row.resize(_w)
		row.fill("#")
		_grid.append(row)


## Fill a rectangle with `c` and its mirror image in the bottom half.
func _put(c: String, x: int, y: int, w: int, h: int) -> void:
	_fill(c, x, y, w, h)
	_fill(_mirror_char(c), x, H - y - h, w, h)


func _fill(c: String, x: int, y: int, w: int, h: int) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			_grid[yy][xx] = c


func _mirror_char(c: String) -> String:
	match c:
		"P":
			return "C"
		"0":
			return "1"
		"2":
			return "3"
		"s":
			return "n"
	return c


func _save(id: String) -> void:
	var lines: PackedStringArray = []
	for row: Array in _grid:
		lines.append("".join(row))
	var file := FileAccess.open("res://tools/maps/%s.txt" % id, FileAccess.WRITE)
	file.store_string("\n".join(lines) + "\n")
	file.close()
	print("%s: %dx%d" % [id, _w, H])


## Gallery: a row of rooms above a central corridor (like the standard map, but shorter), vault on the right.
func _gallery() -> void:
	_begin(66)
	for room: Array in [[1, 13], [15, 16], [32, 13], [46, 6]]:
		_put(".", room[0], 1, room[1], 10)
	for door_x: int in [14, 31, 45]:
		_put("D", door_x, 4, 1, 3)
	_put(".", 1, 13, 51, 5)                     # the central corridor
	for door_x: int in [6, 22, 37, 48]:
		_put("D", door_x, 11, 2, 2)             # rooms <-> corridor
	_put(".", 53, 7, 12, 17)                    # the vault
	_put("D", 52, 14, 1, 3)
	_put("D", 52, 8, 1, 2)
	_put("#", 60, 11, 2, 2)
	_put("#", 19, 4, 2, 2)
	_put("#", 25, 4, 2, 2)
	_put("#", 22, 7, 2, 2)
	_put("#", 37, 5, 2, 2)
	_put("v", 50, 13, 1, 5)                     # laser across the corridor in front of the vault
	_put("s", 22, 1, 1, 1)
	_put("s", 38, 1, 1, 1)
	_put("P", 7, 5, 1, 1)
	_put("0", 2, 2, 2, 2)
	_put("2", 40, 2, 2, 2)
	_fill("$", 59, 15, 1, 1)


## Arena: a big middle arena, a top corridor from the Panther's room to the vault, a dead-end side room.
func _arena() -> void:
	_begin(63)
	_put(".", 1, 1, 13, 9)                      # spawn room
	_put("D", 14, 3, 1, 3)
	_put(".", 15, 2, 44, 4)                     # the corridor along the top edge
	_put(".", 22, 8, 17, 15)                    # the arena
	_put("D", 26, 6, 2, 2)
	_put("D", 33, 6, 2, 2)
	_put(".", 50, 8, 12, 15)                    # the vault
	_put("D", 54, 6, 2, 2)
	_put(".", 40, 13, 9, 5)                     # arena -> vault
	_put("D", 39, 14, 1, 3)
	_put("D", 49, 14, 1, 3)
	_put(".", 1, 12, 20, 7)                     # side room west of the arena
	_put("D", 21, 14, 1, 3)
	_put("D", 14, 8, 1, 2)                      # second way out of the spawn room
	_put(".", 15, 8, 6, 2)
	_put("D", 21, 8, 1, 2)
	_put("#", 26, 11, 2, 2)
	_put("#", 33, 11, 2, 2)
	_put("#", 29, 14, 2, 2)
	_put("#", 54, 11, 2, 2)
	_put("v", 46, 13, 1, 5)
	_put("s", 30, 8, 1, 1)
	_put("P", 7, 5, 1, 1)
	_put("0", 2, 2, 2, 2)
	_put("2", 23, 9, 2, 2)
	_fill("$", 58, 15, 1, 1)


## Crossroads: a plaza in the middle joined to the top and bottom corridors, a hall before the vault.
func _crossroads() -> void:
	_begin(61)
	_put(".", 1, 1, 13, 9)                      # spawn room
	_put("D", 14, 3, 1, 3)
	_put(".", 15, 2, 18, 4)                     # top corridor
	_put(".", 26, 6, 4, 4)                      # corridor down to the plaza
	_put(".", 20, 10, 16, 11)                   # the plaza
	_put(".", 1, 12, 18, 7)                     # side room west of the plaza
	_put("D", 19, 14, 1, 3)
	_put("D", 14, 8, 1, 2)                      # second way out of the spawn room
	_put(".", 15, 8, 11, 2)
	_put("D", 33, 3, 1, 3)
	_put(".", 34, 1, 25, 5)                     # the hall before the vault
	_put(".", 49, 8, 11, 15)                    # the vault
	_put("D", 52, 6, 2, 2)
	_put("D", 36, 14, 1, 3)
	_put(".", 37, 13, 11, 5)                    # plaza -> vault
	_put("D", 48, 14, 1, 3)
	_put("#", 23, 12, 2, 2)
	_put("#", 31, 12, 2, 2)
	_put("#", 27, 14, 2, 2)
	_put("#", 40, 2, 2, 2)
	_put("#", 46, 2, 2, 2)
	_put("v", 43, 13, 1, 5)
	_put("s", 27, 10, 1, 1)
	_put("s", 45, 1, 1, 1)
	_put("P", 7, 5, 1, 1)
	_put("0", 2, 2, 2, 2)
	_put("2", 21, 11, 2, 2)
	_fill("$", 54, 15, 1, 1)
