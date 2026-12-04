extends SceneTree
## Draws the placeholder tile atlas (flat colors) and saves it as a PNG.
## Run from the project folder:
##   godot --headless --script res://tools/generate_tiles_png.gd
## then `godot --headless --import` and tools/build_tileset.gd.
##
## Atlas (16x16 tiles):
##   (0,0) floor A   (1,0) floor B   (2,0) wall top (dark)   (3,0) wall face (light)
##   (0,1) floor A + shadow  (1,1) floor B + shadow

const OUT_PATH := "res://assets/world/placeholder_tiles.png"
const T := 16

const FLOOR_A := Color("323750")
const FLOOR_B := Color("2e334a")
const FLOOR_SHADOW := Color("1f2236")
const WALL_TOP := Color("2b2140")
const WALL_TOP_EDGE := Color("3a2d55")
const WALL_FACE := Color("5b4580")
const WALL_FACE_HIGHLIGHT := Color("7a62a3")
const WALL_FACE_BASE := Color("3e2f5a")


func _initialize() -> void:
	var img := Image.create_empty(T * 4, T * 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	# Floors.
	_floor(img, Vector2i(0, 0), FLOOR_A, false)
	_floor(img, Vector2i(1, 0), FLOOR_B, false)
	_floor(img, Vector2i(0, 1), FLOOR_A, true)
	_floor(img, Vector2i(1, 1), FLOOR_B, true)

	# Wall top: dark, with a slightly lighter rim.
	var top := Rect2i(2 * T, 0, T, T)
	img.fill_rect(top, WALL_TOP)
	img.fill_rect(Rect2i(top.position, Vector2i(T, 1)), WALL_TOP_EDGE)

	# Wall face: light, highlight on top, dark base line, a few "panel" lines.
	var face := Rect2i(3 * T, 0, T, T)
	img.fill_rect(face, WALL_FACE)
	img.fill_rect(Rect2i(face.position, Vector2i(T, 1)), WALL_FACE_HIGHLIGHT)
	img.fill_rect(Rect2i(face.position + Vector2i(0, T - 2), Vector2i(T, 2)), WALL_FACE_BASE)
	img.fill_rect(Rect2i(face.position + Vector2i(0, 6), Vector2i(T, 1)), WALL_FACE.darkened(0.12))
	img.fill_rect(Rect2i(face.position + Vector2i(7, 1), Vector2i(1, 5)), WALL_FACE.darkened(0.12))

	var err := img.save_png(ProjectSettings.globalize_path(OUT_PATH))
	print("Saved %s (%s)" % [OUT_PATH, error_string(err)])
	quit(0 if err == OK else 1)


func _floor(img: Image, cell: Vector2i, color: Color, shadow: bool) -> void:
	var rect := Rect2i(cell * T, Vector2i(T, T))
	img.fill_rect(rect, color)
	# Tiny corner dot so the grid reads while moving.
	img.set_pixelv(rect.position, color.lightened(0.08))
	if shadow:
		img.fill_rect(Rect2i(rect.position, Vector2i(T, 4)), FLOOR_SHADOW)
		img.fill_rect(Rect2i(rect.position + Vector2i(0, 4), Vector2i(T, 1)), color.darkened(0.2))
