extends SceneTree
## Builds assets/world/world_tileset.tres from the tile atlas PNG (assets/world/world_tiles.png).
## Run (after the PNG is imported):
##   godot --headless --script res://tools/build_tileset.gd
## The atlas has 32 px tiles; the TileMapLayers using this set are scaled 0.5 (cell = 16 world units).
## Floors: columns 0..3, rows 0..10. Walls: columns 4..6 (top, upper face, lower face), rows 0..3.
## Physics layer 0 = collision layer "world" (bit 1). All wall tiles collide.

const TEXTURE_PATH := "res://assets/world/world_tiles.png"
const OUT_PATH := "res://assets/world/world_tileset.tres"
const T := 32
const FLOOR_ROWS := 11
const WALL_ROWS := 4


func _initialize() -> void:
	var texture := load(TEXTURE_PATH) as Texture2D
	if texture == null:
		push_error("Import the PNG first: godot --headless --import")
		quit(1)
		return

	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(T, T)
	tile_set.add_physics_layer()
	tile_set.set_physics_layer_collision_layer(0, 1)
	tile_set.set_physics_layer_collision_mask(0, 0)

	var source := TileSetAtlasSource.new()
	source.resource_name = "world"
	source.texture = texture
	source.texture_region_size = Vector2i(T, T)
	tile_set.add_source(source, 0)

	for row in FLOOR_ROWS:
		for col in 4:
			source.create_tile(Vector2i(col, row))
	var half := T / 2.0
	var square := PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half),
	])
	for row in WALL_ROWS:
		for col in range(4, 7):
			var coords := Vector2i(col, row)
			source.create_tile(coords)
			var data := source.get_tile_data(coords, 0)
			data.add_collision_polygon(0)
			data.set_collision_polygon_points(0, 0, square)

	var err := ResourceSaver.save(tile_set, OUT_PATH)
	print("Saved %s (%s)" % [OUT_PATH, error_string(err)])
	quit(0 if err == OK else 1)
