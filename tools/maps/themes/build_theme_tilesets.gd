extends SceneTree
## Builds assets/world/themes/<theme>_tileset.tres from every <theme>_tiles.png next to it (made by
## tools/maps/themes/theme_tiles.py). Same tiles, ids and collision as assets/world/world_tileset.tres
## (tools/build_tileset.gd), so WallsLayer and every map tool work with any theme.
## Run (after the PNGs are imported):
##   godot --headless --import && godot --headless --script res://tools/maps/themes/build_theme_tilesets.gd

const DIR := "res://assets/world/themes"
## Tile size in px (1 tile = 64 px).
const T := 64
const FLOORS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
const WALLS: Array[Vector2i] = [Vector2i(2, 0), Vector2i(3, 0)]


func _initialize() -> void:
	var failed: bool = false
	var count: int = 0
	for file: String in DirAccess.get_files_at(DIR):
		if not file.ends_with("_tiles.png"):
			continue
		var theme: String = file.trim_suffix("_tiles.png")
		var texture := load("%s/%s" % [DIR, file]) as Texture2D
		if texture == null:
			push_error("Import the PNG first: godot --headless --import (%s)" % file)
			failed = true
			continue
		var out: String = "%s/%s_tileset.tres" % [DIR, theme]
		var err: Error = ResourceSaver.save(_tile_set(texture, theme), out)
		if err != OK:
			push_error("cannot save %s: %s" % [out, error_string(err)])
			failed = true
		count += 1
	print("build_theme_tilesets: %d tile sets%s" % [count, " (with errors)" if failed else ""])
	quit(1 if failed else 0)


func _tile_set(texture: Texture2D, theme: String) -> TileSet:
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(T, T)
	tile_set.add_physics_layer()
	tile_set.set_physics_layer_collision_layer(0, 1)
	tile_set.set_physics_layer_collision_mask(0, 0)
	var source := TileSetAtlasSource.new()
	source.resource_name = theme
	source.texture = texture
	source.texture_region_size = Vector2i(T, T)
	tile_set.add_source(source, 0)
	for coords: Vector2i in FLOORS:
		source.create_tile(coords)
	var half := T / 2.0
	var square := PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half),
	])
	for coords: Vector2i in WALLS:
		source.create_tile(coords)
		var data := source.get_tile_data(coords, 0)
		data.add_collision_polygon(0)
		data.set_collision_polygon_points(0, 0, square)
	return tile_set
