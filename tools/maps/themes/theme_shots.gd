extends Node
## Screenshots of the themes, to look at them (needs a real renderer, not --headless):
##   godot --display-driver x11 --disable-vsync --fixed-fps 60 res://tools/maps/themes/theme_shots.tscn -- maps=rose_garden,ring_wing out=/tmp/shots
## For every map: the 1920x1080 view (zoom 1) where its decoration is densest, plus a second spot.
## `props` (alone or with maps=) also draws a sheet of every theme's props: props.png.
## Writes <out>/<id>_1.png, <id>_2.png; prints "THEME SHOTS: DONE".

const SIZE := Vector2i(1920, 1080)

var _out: String = "user://theme_shots"


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var ids: PackedStringArray = []
	var props: bool = false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("maps="):
			ids = arg.trim_prefix("maps=").split(",")
		elif arg.begins_with("out="):
			_out = arg.trim_prefix("out=")
		elif arg == "props":
			props = true
	DirAccess.make_dir_recursive_absolute(_out)
	if props:
		(await _props_sheet()).save_png(_out + "/props.png")
	for id: String in ids:
		var path: String = MapCatalog.DEFAULT_PATH if id == MapCatalog.DEFAULT_ID else "res://scenes/world/maps/%s.tscn" % id
		var scene := load(path) as PackedScene
		var spots: Array[Vector2] = await _best_spots(scene)
		for i in spots.size():
			(await _render(scene, spots[i])).save_png("%s/%s_%d.png" % [_out, id, i + 1])
	print("THEME SHOTS: DONE")
	get_tree().quit(0)


func _viewport() -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	return viewport


func _grab(viewport: SubViewport) -> Image:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	viewport.queue_free()
	return image


## The window with the most decoration, and the second best one far from it.
func _best_spots(scene: PackedScene) -> Array[Vector2]:
	var map := scene.instantiate() as Map
	add_child(map)
	await get_tree().process_frame
	var points: Array[Vector2] = []
	for row: Node in map.get_node("World/Decor").get_children():
		points.append((row as Node2D).position)
	var used: Rect2i = map.get_walls().get_used_rect()
	map.queue_free()
	var half := Vector2(SIZE) / 2.0
	var scored: Array = []
	for gy in range(0, used.size.y * Map.TILE, 128):
		for gx in range(0, used.size.x * Map.TILE, 128):
			var c := Vector2(gx, gy) + Vector2(used.position) * Map.TILE
			var n: int = 0
			for p: Vector2 in points:
				if absf(p.x - c.x) < half.x * 0.9 and absf(p.y - c.y) < half.y * 0.9:
					n += 1
			scored.append([n, c])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var spots: Array[Vector2] = [scored[0][1]]
	for entry: Array in scored:
		if (entry[1] as Vector2).distance_to(spots[0]) > 1800.0:
			spots.append(entry[1])
			break
	return spots


func _render(scene: PackedScene, at: Vector2) -> Image:
	var viewport: SubViewport = _viewport()
	var map := scene.instantiate() as Map
	map.process_mode = Node.PROCESS_MODE_DISABLED
	viewport.add_child(map)
	var camera := Camera2D.new()
	camera.position = at
	viewport.add_child(camera)
	camera.make_current()
	return await _grab(viewport)


## Every theme's five props, a row per theme, drawn at 1.5x in front of that theme's wall face.
func _props_sheet() -> Image:
	var viewport: SubViewport = _viewport()
	viewport.size = Vector2i(1920, 192 * ((ThemeArt.THEMES.size() + 1) >> 1) + 20)
	var root := Node2D.new()
	root.scale = Vector2(1.5, 1.5)
	viewport.add_child(root)
	var kinds: Array = [[DecorItem.Kind.PAINTING, 120.0], [DecorItem.Kind.PAINTING, 50.0], [DecorItem.Kind.SCONCE, 0.0],
		[DecorItem.Kind.TABLE, 80.0], [DecorItem.Kind.PEDESTAL, 0.0], [DecorItem.Kind.FLOOR_LAMP, 0.0]]
	for t in ThemeArt.THEMES.size():
		var theme: StringName = ThemeArt.THEMES[t]
		var tile_set := load("res://assets/world/themes/%s_tileset.tres" % theme) as TileSet
		var layer := TileMapLayer.new()
		layer.tile_set = tile_set
		var col0: int = 0 if t % 2 == 0 else 10
		var row0: int = (t >> 1) * 2
		for x in range(col0, col0 + 10):
			layer.set_cell(Vector2i(x, row0), 0, Vector2i(3, 0))
			layer.set_cell(Vector2i(x, row0 + 1), 0, Vector2i(0, 0) if x % 2 == 0 else Vector2i(1, 0))
		root.add_child(layer)
		var x: float = col0 * 64.0 + 40.0
		for k: Array in kinds:
			var item := DecorItem.new()
			item.theme = theme
			var floor_piece: bool = k[0] in [DecorItem.Kind.TABLE, DecorItem.Kind.PEDESTAL, DecorItem.Kind.FLOOR_LAMP]
			var w: float = maxf(float(k[1]), 40.0)
			item.position = Vector2(x + w / 2.0, row0 * 64.0 + 64.0 + (40.0 if floor_piece else 0.0))
			item.setup(k[0], k[1], t * 3 + 1)
			root.add_child(item)
			x += w + 22.0
	return await _grab(viewport)
