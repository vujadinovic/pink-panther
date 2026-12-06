extends Node
## Checks that the batched decoration (DecorItem draws one triangle list; MuseumDecor puts each
## row of pieces into one DecorItem) looks the same as the old way (one draw_* call per shape,
## one node per piece):
## 1. every kind and variant, rendered both ways at scale 1 and 0.75 (a 1440x810 window);
## 2. every map (walls, floor, doors, decor, y-sorted together), the camera at several spots.
## The pictures are compared pixel by pixel. Needs a real renderer (not --headless):
##   godot --display-driver x11 --disable-vsync res://tests/perf/decor_batch_test.tscn
## Prints DECOR BATCH TEST: PASS / FAIL. `-- save` writes the images to user://decor_batch/.

const ITEMS_SIZE := Vector2i(1600, 400)
const MAP_SIZE := Vector2i(1920, 1080)
## A pixel counts as different when a channel differs by more than this (0..255).
const CHANNEL_TOLERANCE: int = 5
## Allowed share of different pixels among the pixels the art covers (single edge pixels may
## fall the other way: triangles instead of rects).
const MAX_DIFF_SHARE: float = 0.003

var _failed: bool = false
var _save: bool = false


func _ready() -> void:
	_save = "save" in OS.get_cmdline_user_args()
	_run.call_deferred()


func _run() -> void:
	for scale: float in [1.0, 0.75]:
		var old_img: Image = await _render_items(false, scale)
		var new_img: Image = await _render_items(true, scale)
		_check("items scale %.2f" % scale, old_img, new_img, true)
	for entry: Dictionary in MapCatalog.list_maps():
		var scene := load(String(entry["path"])) as PackedScene
		for spot: Vector2 in [Vector2(0.15, 0.2), Vector2(0.5, 0.5), Vector2(0.85, 0.7), Vector2(0.3, 0.85)]:
			var zoom: float = 0.75 if spot.x == 0.5 else 1.0
			var old_img: Image = await _render_map(scene, false, spot, zoom)
			var new_img: Image = await _render_map(scene, true, spot, zoom)
			_check("%s %s" % [entry["id"], spot], old_img, new_img, false)
	DecorItem.batch_draw = true
	MuseumDecor.merge_rows = true
	print("DECOR BATCH TEST: %s" % ("FAIL" if _failed else "PASS"))
	get_tree().quit(1 if _failed else 0)


func _check(label: String, old_img: Image, new_img: Image, transparent: bool) -> void:
	var width: int = old_img.get_width()
	var height: int = old_img.get_height()
	var a: PackedByteArray = old_img.get_data()
	var b: PackedByteArray = new_img.get_data()
	var stride: int = width * 4
	var covered: int = 0
	var diff: int = 0
	for y in height:
		var row_a: PackedByteArray = a.slice(y * stride, (y + 1) * stride)
		var row_b: PackedByteArray = b.slice(y * stride, (y + 1) * stride)
		if not transparent:
			covered += width
			if row_a == row_b:
				continue
		for x in width:
			var i: int = x * 4
			if transparent and row_a[i + 3] == 0 and row_b[i + 3] == 0:
				continue
			if transparent:
				covered += 1
			if absi(row_a[i] - row_b[i]) > CHANNEL_TOLERANCE or absi(row_a[i + 1] - row_b[i + 1]) > CHANNEL_TOLERANCE \
					or absi(row_a[i + 2] - row_b[i + 2]) > CHANNEL_TOLERANCE or absi(row_a[i + 3] - row_b[i + 3]) > CHANNEL_TOLERANCE:
				diff += 1
	var share: float = float(diff) / float(maxi(covered, 1))
	var ok: bool = covered > 10000 and share <= MAX_DIFF_SHARE
	print("%s: %d px compared, %d different (%.3f%%) %s" % [label, covered, diff, share * 100.0, "ok" if ok else "TOO MANY"])
	if not ok:
		_failed = true
	if _save:
		DirAccess.make_dir_recursive_absolute("user://decor_batch")
		var file: String = label.validate_filename().replace(" ", "_")
		old_img.save_png("user://decor_batch/%s_old.png" % file)
		new_img.save_png("user://decor_batch/%s_new.png" % file)


func _viewport(size: Vector2i, transparent: bool) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.transparent_bg = transparent
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	return viewport


func _grab(viewport: SubViewport) -> Image:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	viewport.queue_free()
	return image


## Every kind, several variants and widths. Batched: each row of the grid is one DecorItem.
func _render_items(batched: bool, scale: float) -> Image:
	DecorItem.batch_draw = batched
	var viewport: SubViewport = _viewport(ITEMS_SIZE, true)
	var root := Node2D.new()
	root.scale = Vector2(scale, scale)
	viewport.add_child(root)
	var items: Array = []
	for variant in 15:
		items.append([DecorItem.Kind.PAINTING, 40.0 + float(variant % 5) * 25.0, variant])
	for variant in 3:
		items.append([DecorItem.Kind.TABLE, 50.0 + float(variant) * 22.0, variant])
	items.append([DecorItem.Kind.SCONCE, 0.0, 0])
	items.append([DecorItem.Kind.FLOOR_LAMP, 0.0, 0])
	items.append([DecorItem.Kind.PEDESTAL, 0.0, 0])
	var x: float = 40.0
	var y: float = 120.0
	var row: DecorItem = null
	for entry: Array in items:
		var width: float = maxf(float(entry[1]), 60.0)
		if x + width > float(ITEMS_SIZE.x) / scale - 40.0:
			x = 40.0
			y += 130.0
			row = null
		# Fractional positions too, like a camera that is not on whole pixels.
		var at := Vector2(x + width / 2.0 + 0.3, y + 0.6)
		if batched and row != null:
			row.add_part(entry[0], entry[1], entry[2], at - row.position)
		else:
			var item := DecorItem.new()
			item.position = at
			item.setup(entry[0], entry[1], entry[2])
			root.add_child(item)
			row = item
		x += width + 30.0
	return await _grab(viewport)


## A whole map scene (not a match: nothing moves), the camera at `spot` (0..1 of the map).
func _render_map(scene: PackedScene, batched: bool, spot: Vector2, zoom: float) -> Image:
	DecorItem.batch_draw = batched
	MuseumDecor.merge_rows = batched
	var viewport: SubViewport = _viewport(MAP_SIZE, false)
	var map := scene.instantiate() as Map
	# Nothing animates (diamond bob, exit pulse), so both pictures are the same moment.
	map.process_mode = Node.PROCESS_MODE_DISABLED
	viewport.add_child(map)
	var used: Rect2i = map.get_walls().get_used_rect()
	var camera := Camera2D.new()
	camera.position = (Vector2(used.position) + Vector2(used.size) * spot) * float(Map.TILE) + Vector2(0.4, 0.3)
	camera.zoom = Vector2(zoom, zoom)
	viewport.add_child(camera)
	camera.make_current()
	return await _grab(viewport)
