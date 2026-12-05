class_name D1MapPreview
extends Control
## Menu design 1: the map picture in the map picker, in the light palette. It reuses
## MapPreview's renderer (one pixel per tile) and recolors walls and floor.

const FLOOR := Color("fde8f0")
const WALL := Color("e3a6c1")

## map path -> ImageTexture
static var _cache: Dictionary = {}

var _texture: Texture2D


func show_map(path: String) -> void:
	if not _cache.has(path):
		_cache[path] = _render(path)
	_texture = _cache[path] as Texture2D
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), D1Style.WHITE)
	if _texture != null:
		var tex_size: Vector2 = _texture.get_size()
		var fit: float = minf((size.x - 8.0) / tex_size.x, (size.y - 8.0) / tex_size.y)
		var draw_size: Vector2 = tex_size * fit
		draw_texture_rect(_texture, Rect2((size - draw_size) * 0.5, draw_size), false)
	draw_rect(Rect2(Vector2.ZERO, size), D1Style.GREY_LINE, false, 2.0)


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
