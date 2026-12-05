class_name D1MapPreview
extends Control
## Menu design 1: the map picture in the map picker, in the light palette. It reuses
## MapPreview's renderer (one pixel per tile) and recolors walls and floor.

const FLOOR := Color("fde8f0")
const WALL := Color("e3a6c1")

## map path -> ImageTexture
static var _cache: Dictionary = {}

var _texture: Texture2D
var _locked: bool = false


func show_map(path: String) -> void:
	if not _cache.has(path):
		_cache[path] = _render(path)
	_texture = _cache[path] as Texture2D
	queue_redraw()


## A paid map this computer has not unlocked: shaded, with a padlock.
func set_locked(on: bool) -> void:
	_locked = on
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), D1Style.WHITE)
	if _texture != null:
		var tex_size: Vector2 = _texture.get_size()
		var fit: float = minf((size.x - 8.0) / tex_size.x, (size.y - 8.0) / tex_size.y)
		var draw_size: Vector2 = tex_size * fit
		draw_texture_rect(_texture, Rect2((size - draw_size) * 0.5, draw_size), false)
	draw_rect(Rect2(Vector2.ZERO, size), D1Style.GREY_LINE, false, 2.0)
	if _locked:
		draw_rect(Rect2(Vector2.ZERO, size), Color(D1Style.INK, 0.6))
		_draw_padlock(size * 0.5, size.y / 64.0)


## center = the middle of the padlock; unit 1.0 = about 48 px tall.
func _draw_padlock(center: Vector2, unit: float) -> void:
	var shackle := center + Vector2(0.0, -6.0) * unit
	draw_arc(shackle, 11.0 * unit, PI, TAU, 20, D1Style.WHITE, 6.0 * unit, true)
	for side: float in [-11.0, 11.0]:
		draw_line(shackle + Vector2(side, 0.0) * unit, shackle + Vector2(side, 7.0) * unit, D1Style.WHITE, 6.0 * unit)
	var body := StyleBoxFlat.new()
	body.bg_color = D1Style.PINK
	body.border_color = D1Style.WHITE
	body.set_border_width_all(2)
	body.set_corner_radius_all(int(5.0 * unit))
	draw_style_box(body, Rect2(center + Vector2(-18.0, -1.0) * unit, Vector2(36.0, 26.0) * unit))
	draw_circle(center + Vector2(0.0, 9.0) * unit, 4.0 * unit, D1Style.INK)
	draw_rect(Rect2(center + Vector2(-2.0, 10.0) * unit, Vector2(4.0, 9.0) * unit), D1Style.INK)


static func _render(path: String) -> Texture2D:
	var base: Texture2D = MapPreview._render(path)
	if base == null:
		return null
	var image: Image = base.get_image()
	for y in image.get_height():
		for x in image.get_width():
			var c: Color = image.get_pixel(x, y)
			if c.is_equal_approx(MapPreview.WALL):
				image.set_pixel(x, y, WALL)
			elif c.is_equal_approx(MapPreview.FLOOR):
				image.set_pixel(x, y, FLOOR)
			elif c.is_equal_approx(MapPreview.PANTHER):
				image.set_pixel(x, y, D1Style.PINK)
	return ImageTexture.create_from_image(image)
