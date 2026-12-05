extends SceneTree
## Draws the tile atlas (a marble museum, like the Louvre: ivory walls, grey marble, no strong
## colors) and saves it as a PNG.
## Run from the project folder:
##   godot --headless --script res://tools/generate_tiles_png.gd
## then `godot --headless --import` and tools/build_tileset.gd.
##
## Atlas (64x64 tiles; 1 tile = 64 px, details are drawn in P = 4 px "art pixels"):
##   (0,0) floor A   (1,0) floor B   (2,0) wall top   (3,0) wall face
##   (0,1) floor A + shadow  (1,1) floor B + shadow
## The marble textures are seamless, so long walls and floors show no tile seams.
## Paintings, lamps and tables are not tiles: see scripts/world/museum_decor.gd.

const OUT_PATH := "res://assets/world/placeholder_tiles.png"
const T := 64
## One "art pixel" of the old 16 px look. Details are multiples of it.
const P := 4
const HALF_P := 2

# Floor: dark polished grey marble in a checker.
const FLOOR_A := Color("2f2e2c")
const FLOOR_B := Color("292826")
const FLOOR_SHADOW := Color("1e1d1c")
# Wall top: warm grey stone, seen from above.
const WALL_TOP := Color("5f5a53")
# Wall face: ivory marble with panels, a cornice, a thin muted gilt line and a dark skirting.
const WALL_FACE := Color("ded7c8")
const WALL_FACE_PANEL := Color("cfc7b6")
const WALL_FACE_LINE := Color("b3aa98")
const WALL_FACE_HIGHLIGHT := Color("f3efe5")
const GILT := Color("b09a66")
const SKIRTING := Color("4a4642")
const SKIRTING_TOP := Color("6a655e")


func _initialize() -> void:
	var img := Image.create_empty(T * 4, T * 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var floor_veins: Image = _vein_map(11, 0.018)
	var top_veins: Image = _vein_map(23, 0.03)
	var face_veins: Image = _vein_map(37, 0.025)

	_floor(img, Vector2i(0, 0), FLOOR_A, false, floor_veins)
	_floor(img, Vector2i(1, 0), FLOOR_B, false, floor_veins)
	_floor(img, Vector2i(0, 1), FLOOR_A, true, floor_veins)
	_floor(img, Vector2i(1, 1), FLOOR_B, true, floor_veins)
	_wall_top(img, Rect2i(2 * T, 0, T, T), top_veins)
	_wall_face(img, Rect2i(3 * T, 0, T, T), face_veins)

	var err := img.save_png(ProjectSettings.globalize_path(OUT_PATH))
	print("Saved %s (%s)" % [OUT_PATH, error_string(err)])
	quit(0 if err == OK else 1)


## A seamless 64x64 marble vein map: 0 = plain stone, 1 = the middle of a vein.
func _vein_map(seed_value: int, frequency: float) -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 4
	var raw: Image = noise.get_seamless_image(T, T)
	var veins := Image.create_empty(T, T, false, Image.FORMAT_RGBA8)
	for y in T:
		for x in T:
			var v: float = raw.get_pixel(x, y).r
			# Thin bright lines where the noise crosses a few levels: classic marble veins.
			var band: float = absf(sin(v * TAU * 2.5))
			var vein: float = clampf(1.0 - band * 6.0, 0.0, 1.0)
			veins.set_pixel(x, y, Color(vein, v, 0.0))
	return veins


## Marble color at a pixel: the base, a soft cloud and the veins.
func _marble(base: Color, veins: Image, x: int, y: int, cloud: float, vein: float) -> Color:
	var px: Color = veins.get_pixel(posmod(x, T), posmod(y, T))
	var color: Color = base.lerp(base.lightened(0.5), (px.g - 0.5) * cloud)
	return color.lerp(color.lightened(0.35), px.r * vein)


func _floor(img: Image, cell: Vector2i, color: Color, shadow: bool, veins: Image) -> void:
	var rect := Rect2i(cell * T, Vector2i(T, T))
	for y in T:
		for x in T:
			# The two checker tiles use the vein map shifted, so they do not look the same.
			var shift: int = 0 if color == FLOOR_A else 29
			img.set_pixel(rect.position.x + x, rect.position.y + y, _marble(color, veins, x + shift, y + shift, 0.12, 0.16))
	# Polished slab edges: light top and left, dark bottom and right.
	img.fill_rect(Rect2i(rect.position, Vector2i(T, 1)), color.lightened(0.06))
	img.fill_rect(Rect2i(rect.position, Vector2i(1, T)), color.lightened(0.06))
	img.fill_rect(Rect2i(rect.position + Vector2i(0, T - 1), Vector2i(T, 1)), color.darkened(0.18))
	img.fill_rect(Rect2i(rect.position + Vector2i(T - 1, 0), Vector2i(1, T)), color.darkened(0.18))
	if shadow:
		# Soft shadow under the wall: dark at the top, fading out over 5 art pixels.
		for y in 5 * P:
			var strength: float = 0.75 * (1.0 - float(y) / float(5 * P))
			for x in T:
				var at := Vector2i(rect.position.x + x, rect.position.y + y)
				img.set_pixelv(at, img.get_pixelv(at).lerp(FLOOR_SHADOW, strength))


func _wall_top(img: Image, rect: Rect2i, veins: Image) -> void:
	for y in T:
		for x in T:
			img.set_pixel(rect.position.x + x, rect.position.y + y, _marble(WALL_TOP, veins, x, y, 0.2, 0.25))


func _wall_face(img: Image, rect: Rect2i, veins: Image) -> void:
	var o: Vector2i = rect.position
	for y in T:
		for x in T:
			img.set_pixel(o.x + x, o.y + y, _marble(WALL_FACE, veins, x, y, 0.12, 0.18))
	# Cornice: bright moulding on top with a shadow line under it, then a thin gilt line.
	img.fill_rect(Rect2i(o, Vector2i(T, P)), WALL_FACE_HIGHLIGHT)
	img.fill_rect(Rect2i(o + Vector2i(0, P), Vector2i(T, 1)), WALL_FACE_LINE)
	img.fill_rect(Rect2i(o + Vector2i(0, P + HALF_P), Vector2i(T, 1)), GILT)
	img.fill_rect(Rect2i(o + Vector2i(0, P + HALF_P + 1), Vector2i(T, 1)), WALL_FACE_HIGHLIGHT.darkened(0.05))
	# A recessed panel: shadow on its top and left edge, light on its bottom and right edge.
	var panel := Rect2i(o + Vector2i(3 * P, 3 * P), Vector2i(T - 6 * P, T - 7 * P))
	for y in panel.size.y:
		for x in panel.size.x:
			var at := panel.position + Vector2i(x, y)
			img.set_pixelv(at, img.get_pixelv(at).lerp(WALL_FACE_PANEL, 0.55))
	img.fill_rect(Rect2i(panel.position, Vector2i(panel.size.x, 1)), WALL_FACE_LINE)
	img.fill_rect(Rect2i(panel.position, Vector2i(1, panel.size.y)), WALL_FACE_LINE)
	img.fill_rect(Rect2i(panel.position + Vector2i(0, panel.size.y - 1), Vector2i(panel.size.x, 1)), WALL_FACE_HIGHLIGHT)
	img.fill_rect(Rect2i(panel.position + Vector2i(panel.size.x - 1, 0), Vector2i(1, panel.size.y)), WALL_FACE_HIGHLIGHT)
	# Pilaster joints between tiles: a thin line at each tile edge, so a long wall reads as bays.
	img.fill_rect(Rect2i(o + Vector2i(0, P + HALF_P + 2), Vector2i(1, T - 2 * P - P - HALF_P - 2)), WALL_FACE_LINE)
	img.fill_rect(Rect2i(o + Vector2i(1, P + HALF_P + 2), Vector2i(1, T - 2 * P - P - HALF_P - 2)), WALL_FACE_HIGHLIGHT)
	# Skirting: dark marble with a light top edge.
	img.fill_rect(Rect2i(o + Vector2i(0, T - 2 * P), Vector2i(T, 2 * P)), SKIRTING)
	img.fill_rect(Rect2i(o + Vector2i(0, T - 2 * P), Vector2i(T, 1)), SKIRTING_TOP)
	img.fill_rect(Rect2i(o + Vector2i(0, T - 2 * P + 1), Vector2i(T, 1)), GILT.darkened(0.25))
	img.fill_rect(Rect2i(o + Vector2i(0, T - 1), Vector2i(T, 1)), SKIRTING.darkened(0.4))
