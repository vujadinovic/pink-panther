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
##
## A `theme: <name>` header line skins the map: the floor and wall tiles come from
## res://assets/world/themes/<name>_tileset.tres (tools/maps/themes/), the decoration draws that theme's
## props (ThemeArt), and the doors get the theme's colour. No theme = the museum look, unchanged.

const MAPS_OUT_DIR: String = "res://scenes/world/maps/"
## Symbols that only mean something to the map tools; the game gets plain floor.
const TOOL_ONLY_SYMBOLS: Dictionary = {"H": "."}
const THEME_DIR: String = "res://assets/world/themes/"
## Door colour per theme (Door.door_color; the museum's is 7a4e2d).
const THEME_DOOR_COLORS: Dictionary = {
	"temple": "7a5a30", "liner": "5b2c1c", "garden": "4a6a3a", "casino": "5a1a24", "theater": "6a1820",
	"funhouse": "7a3a9a", "greenhouse": "b8c8bc", "ice": "7fb0cc", "warehouse": "a07a28", "library": "4a2c1a",
	"pagoda": "6a4a32",
}
## Side-wall props per theme: one spot in this many (MuseumDecor.pedestal_rarity; the museum's is 9).
const THEME_SIDE_RARITY: Dictionary = {"garden": 5, "greenhouse": 5, "warehouse": 6, "funhouse": 7, "pagoda": 7}

var _theme: String = ""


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
	for i in range(0, maxi(start - 1, 0)):
		if lines[i].begins_with("theme:"):
			_theme = lines[i].trim_prefix("theme:").strip_edges()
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


## The scene from tools/build_map.gd, then the theme's tiles, props and door colour.
func _build(rows: PackedStringArray) -> Node2D:
	var map: Node2D = super._build(rows)
	if _theme.is_empty():
		return map
	if not ThemeArt.is_theme(StringName(_theme)):
		_fail("unknown theme '%s' (themes: %s)" % [_theme, ThemeArt.THEMES])
		return map
	var tile_set := load(THEME_DIR + _theme + "_tileset.tres") as TileSet
	if tile_set == null:
		_fail("no tile set for theme '%s': run tools/maps/themes/theme_tiles.py and build_theme_tilesets.gd" % _theme)
		return map
	(map.get_node("Floor") as TileMapLayer).tile_set = tile_set
	(map.get_node("World/Walls") as TileMapLayer).tile_set = tile_set
	var decor: Node = map.get_node("World/Decor")
	decor.set("theme", StringName(_theme))
	if THEME_SIDE_RARITY.has(_theme):
		decor.set("pedestal_rarity", THEME_SIDE_RARITY[_theme])
	for door: Node in map.get_node("World/Doors").get_children():
		door.set("door_color", Color(THEME_DOOR_COLORS.get(_theme, "7a4e2d")))
	return map
