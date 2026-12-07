extends "res://tools/build_map.gd"
## Imports a map file (maps/<id>.map, format in maps/MAP_RULES.md) into a playable map scene with the
## existing tileset and scene objects (walls, doors, exits, diamond, lasers, cameras, decor, spawns).
## It is tools/build_map.gd with a reader for the .map format, so a map file and the same grid in the
## old .txt layout give byte-identical scenes.
##
## Run:  godot --headless --script res://tools/maps/import_map.gd -- map=res://maps/<id>.map
##       (writes res://scenes/world/maps/<id>.tscn; the menu's Map picker and the series rotation
##        pick it up by themselves through MapCatalog)
## Options: out=res://some/other.tscn  (the id "standard" goes to res://scenes/world/map.tscn by default)
## Then run `godot --headless --import` once so the editor knows the new scene.

const MAPS_OUT_DIR: String = "res://scenes/world/maps/"
## Symbols that only mean something to the map tools; the game gets plain floor.
const TOOL_ONLY_SYMBOLS: Dictionary = {"H": "."}


func _initialize() -> void:
	var map_path: String = ""
	var out_given: bool = false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("map="):
			map_path = arg.trim_prefix("map=")
		elif arg.begins_with("out="):
			out_given = true
	if map_path.is_empty():
		push_error("import_map: give the map file, e.g. -- map=res://maps/twin_courts.map")
		quit(1)
		return
	_layout_path = map_path
	if not out_given:
		var id: String = map_path.get_file().get_basename()
		_out_path = OUT_PATH if id == MapCatalog.DEFAULT_ID else MAPS_OUT_DIR + id + ".tscn"
	super._initialize()


## Reads the .map format: optional "key: value" header lines and ';' comments, a "---" line, then the
## grid. A file without "---" is a bare grid (like tools/maps/*.txt).
func _read_layout() -> PackedStringArray:
	var text: String = FileAccess.get_file_as_string(_layout_path)
	if text.is_empty():
		_fail("cannot read " + _layout_path)
		return PackedStringArray()
	var lines: PackedStringArray = text.replace("\r", "").trim_suffix("\n").split("\n")
	var start: int = lines.find("---") + 1  # 0 when there is no header
	var rows := PackedStringArray()
	for i in range(start, lines.size()):
		var row: String = lines[i]
		for symbol: String in TOOL_ONLY_SYMBOLS:
			row = row.replace(symbol, TOOL_ONLY_SYMBOLS[symbol])
		rows.append(row)
	if rows.is_empty():
		_fail("no grid in " + _layout_path)
		return rows
	for y in rows.size():
		if rows[y].length() != rows[0].length():
			_fail("row %d has length %d, expected %d" % [y, rows[y].length(), rows[0].length()])
	return rows
