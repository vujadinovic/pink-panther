extends Node
## Checks that DecorItem's batched drawing (one triangle list) looks the same as the old way
## (one draw_* call per shape): every kind and variant is rendered both ways into a SubViewport,
## at scale 1 and at 0.75 (a 1440x810 window), and the pictures are compared pixel by pixel.
## Needs a real renderer (not --headless):
##   godot --display-driver x11 --disable-vsync res://tests/perf/decor_batch_test.tscn
## Prints DECOR BATCH TEST: PASS / FAIL. `-- save` also writes the images to user://decor_batch/.

const SIZE := Vector2i(1600, 400)
## A pixel counts as different when a channel differs by more than this (0..1).
const CHANNEL_TOLERANCE: float = 0.02
## Allowed share of different pixels among the pixels the art covers.
const MAX_DIFF_SHARE: float = 0.003

var _failed: bool = false


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var save: bool = "save" in OS.get_cmdline_user_args()
	for scale: float in [1.0, 0.75]:
		var old_img: Image = await _render(false, scale)
		var new_img: Image = await _render(true, scale)
		var covered: int = 0
		var diff: int = 0
		for y in SIZE.y:
			for x in SIZE.x:
				var a: Color = old_img.get_pixel(x, y)
				var b: Color = new_img.get_pixel(x, y)
				if a.a > 0.0 or b.a > 0.0:
					covered += 1
				if absf(a.r - b.r) > CHANNEL_TOLERANCE or absf(a.g - b.g) > CHANNEL_TOLERANCE \
						or absf(a.b - b.b) > CHANNEL_TOLERANCE or absf(a.a - b.a) > CHANNEL_TOLERANCE:
					diff += 1
		var share: float = float(diff) / float(maxi(covered, 1))
		var ok: bool = covered > 10000 and share <= MAX_DIFF_SHARE
		print("scale %.2f: covered %d px, different %d px (%.3f%%) %s" % [scale, covered, diff, share * 100.0, "ok" if ok else "TOO MANY"])
		if not ok:
			_failed = true
		if save:
			DirAccess.make_dir_recursive_absolute("user://decor_batch")
			old_img.save_png("user://decor_batch/old_%.2f.png" % scale)
			new_img.save_png("user://decor_batch/new_%.2f.png" % scale)
	DecorItem.batch_draw = true
	print("DECOR BATCH TEST: %s" % ("FAIL" if _failed else "PASS"))
	get_tree().quit(1 if _failed else 0)


## Every kind, several variants and widths, in a grid.
func _render(batched: bool, scale: float) -> Image:
	DecorItem.batch_draw = batched
	var viewport := SubViewport.new()
	viewport.size = SIZE
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var root := Node2D.new()
	root.scale = Vector2(scale, scale)
	viewport.add_child(root)
	var x: float = 40.0
	var y: float = 120.0
	var items: Array = []
	for variant in 15:
		items.append([DecorItem.Kind.PAINTING, 40.0 + float(variant % 5) * 25.0, variant])
	for variant in 3:
		items.append([DecorItem.Kind.TABLE, 50.0 + float(variant) * 22.0, variant])
	items.append([DecorItem.Kind.SCONCE, 0.0, 0])
	items.append([DecorItem.Kind.FLOOR_LAMP, 0.0, 0])
	items.append([DecorItem.Kind.PEDESTAL, 0.0, 0])
	for entry: Array in items:
		var item := DecorItem.new()
		var width: float = maxf(float(entry[1]), 60.0)
		if x + width > float(SIZE.x) / scale - 40.0:
			x = 40.0
			y += 130.0
		# Fractional positions too, like a camera that is not on whole pixels.
		item.position = Vector2(x + width / 2.0 + 0.3, y + 0.6)
		item.setup(entry[0], entry[1], entry[2])
		root.add_child(item)
		x += width + 30.0
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	viewport.queue_free()
	return image
