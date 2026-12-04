extends SceneTree
## Builds assets/world/world_tileset.tres from the placeholder atlas PNG.
## Run (after the PNG is imported):
##   godot --headless --script res://tools/build_tileset.gd
## Physics layer 0 = collision layer "world" (bit 1). Both wall tiles collide.

const TEXTURE_PATH := "res://assets/world/placeholder_tiles.png"
const OUT_PATH := "res://assets/world/world_tileset.tres"
## Tile size in px (1 tile = 64 px).
const T := 64
const FLOORS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
const WALLS: Array[Vector2i] = [Vector2i(2, 0), Vector2i(3, 0)]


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
	source.resource_name = "placeholder"
	source.texture = texture
	source.texture_region_size = Vector2i(T, T)
	tile_set.add_source(source, 0)

	for coords in FLOORS:
		source.create_tile(coords)
	var half := T / 2.0
	var square := PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half),
	])
	for coords in WALLS:
		source.create_tile(coords)
		var data := source.get_tile_data(coords, 0)
		data.add_collision_polygon(0)
		data.set_collision_polygon_points(0, 0, square)

	var err := ResourceSaver.save(tile_set, OUT_PATH)
	print("Saved %s (%s)" % [OUT_PATH, error_string(err)])
	quit(0 if err == OK else 1)
