extends Control
## Design 3 widget: a small picture of a map's layout (floor PAPER, walls INK, the diamond GEM, the
## exits GOOD, the spawns PINK = Panther / TRENCH = Inspector), in a poster frame. Built once per map
## from the map scene without adding it to the tree (like MapPreview, in the UiPalette colors) and
## cached. A locked map is dimmed and shows a padlock. No class_name: preload this script.

## Each map tile becomes this many image pixels (smooth when the picture is scaled down).
const TILE_PX: int = 4
## A spawn / diamond marker is this many tiles wide.
const MARKER_TILES: float = 3.0

## map path -> ImageTexture
static var _cache: Dictionary = {}

var _texture: Texture2D
var _locked: bool = false
var _frame: StyleBoxFlat


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_frame = StyleBoxFlat.new()
	_frame.bg_color = UiPalette.PAPER_2
	_frame.border_color = UiPalette.INK
	_frame.set_border_width_all(UiPalette.OUTLINE)
	_frame.set_corner_radius_all(UiPalette.R_MD)


func show_map(path: String) -> void:
	if not _cache.has(path):
		_cache[path] = _render(path)
	_texture = _cache[path] as Texture2D
	queue_redraw()


## A paid map this computer has not unlocked: dimmed, with a padlock.
func set_locked(on: bool) -> void:
	_locked = on
	queue_redraw()


func _draw() -> void:
	draw_style_box(_frame, Rect2(Vector2.ZERO, size))
	if _texture != null:
		var inner := Rect2(Vector2.ONE * float(UiPalette.M), size - Vector2.ONE * float(UiPalette.M * 2))
		var tex_size: Vector2 = _texture.get_size()
		var fit: float = minf(inner.size.x / tex_size.x, inner.size.y / tex_size.y)
		var draw_size: Vector2 = tex_size * fit
		draw_texture_rect(_texture, Rect2(inner.position + (inner.size - draw_size) * 0.5, draw_size), false)
	if _locked:
		draw_rect(Rect2(Vector2.ONE * float(UiPalette.OUTLINE), size - Vector2.ONE * float(UiPalette.OUTLINE * 2)),
			Color(UiPalette.PAPER_2, 0.8))
		_draw_padlock(size * 0.5, minf(size.y / 120.0, 1.6))


## center = the middle of the padlock; unit 1.0 = about 60 px tall.
func _draw_padlock(center: Vector2, unit: float) -> void:
	var shackle := center + Vector2(0.0, -4.0) * unit
	var width: float = 9.0 * unit
	draw_arc(shackle, 17.0 * unit, PI, TAU, 24, UiPalette.INK, width, true)
	for side: float in [-17.0, 17.0]:
		draw_line(shackle + Vector2(side, 0.0) * unit, shackle + Vector2(side, 12.0) * unit, UiPalette.INK, width)
	var body := Rect2(center + Vector2(-28.0, 6.0) * unit, Vector2(56.0, 42.0) * unit)
	draw_rect(Rect2(body.position + Vector2(4.0, 5.0) * unit, body.size), UiPalette.INK)
	draw_rect(body, UiPalette.PINK)
	draw_rect(body, UiPalette.INK, false, 4.0 * unit)
	draw_circle(body.get_center() + Vector2(0.0, -3.0) * unit, 6.0 * unit, UiPalette.INK)
	draw_rect(Rect2(body.get_center() + Vector2(-2.5, -2.0) * unit, Vector2(5.0, 14.0) * unit), UiPalette.INK)


## One tile = TILE_PX pixels. Void is transparent (the frame shows through).
static func _render(path: String) -> Texture2D:
	var scene := load(path) as PackedScene
	if scene == null:
		return null
	var map := scene.instantiate() as Map
	if map == null:
		return null
	var walls: WallsLayer = map.get_node("World/Walls") as WallsLayer
	var floor_layer: TileMapLayer = walls.floor_layer
	if floor_layer == null:
		floor_layer = map.get_node_or_null("Floor") as TileMapLayer
	var rect: Rect2i = walls.get_used_rect()
	if floor_layer != null:
		rect = rect.merge(floor_layer.get_used_rect())
	var image := Image.create_empty(maxi(rect.size.x, 1) * TILE_PX, maxi(rect.size.y, 1) * TILE_PX, true, Image.FORMAT_RGBA8)
	image.fill(UiPalette.CLEAR)
	if floor_layer != null:
		for cell: Vector2i in floor_layer.get_used_cells():
			_fill_tiles(image, Rect2(Vector2(cell - rect.position), Vector2.ONE), UiPalette.PAPER)
	for cell: Vector2i in walls.get_used_cells():
		_fill_tiles(image, Rect2(Vector2(cell - rect.position), Vector2.ONE), UiPalette.INK)
	for exit: ExitZone in map.get_exits():
		var r: Rect2 = exit.get_rect()
		_fill_world(image, rect, Rect2(exit.position + r.position, r.size), UiPalette.GOOD)
	# Local positions: the map is not in the tree (no global transforms); its layers sit at 0, 0.
	_marker(image, rect, (map.get_node("Spawns/PantherSpawn") as Node2D).position, UiPalette.PINK)
	_marker(image, rect, (map.get_node("Spawns/ClouseauSpawn") as Node2D).position, UiPalette.TRENCH)
	_marker(image, rect, (map.get_node("World/Diamond") as Node2D).position, UiPalette.GEM)
	map.free()
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## Fill a rectangle given in tiles (relative to the image's top left).
static func _fill_tiles(image: Image, tiles: Rect2, color: Color) -> void:
	var from := Vector2i((tiles.position * float(TILE_PX)).floor())
	var to := Vector2i((tiles.end * float(TILE_PX)).ceil())
	for y in range(maxi(from.y, 0), mini(to.y, image.get_height())):
		for x in range(maxi(from.x, 0), mini(to.x, image.get_width())):
			image.set_pixel(x, y, color)


static func _fill_world(image: Image, rect: Rect2i, world: Rect2, color: Color) -> void:
	_fill_tiles(image, Rect2(world.position / Map.TILE - Vector2(rect.position), world.size / Map.TILE), color)


static func _marker(image: Image, rect: Rect2i, world: Vector2, color: Color) -> void:
	var half := Vector2.ONE * MARKER_TILES * 0.5
	var center: Vector2 = world / Map.TILE - Vector2(rect.position)
	_fill_tiles(image, Rect2(center - half - Vector2.ONE * 0.5, Vector2.ONE * (MARKER_TILES + 1.0)), UiPalette.INK)
	_fill_tiles(image, Rect2(center - half, Vector2.ONE * MARKER_TILES), color)
