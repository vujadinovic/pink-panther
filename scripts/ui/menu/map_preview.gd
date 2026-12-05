class_name MapPreview
extends Control
## Small top-down picture of a map for the main menu: floor, walls, the diamond (cyan), the spawns
## (Panther pink, Clouseau tan) and the exits (green). Built once per map from the map scene's
## tile layers and markers, without adding the map to the tree.

const WALL := Color("5b4a8a")
const FLOOR := Color("2a2540")
const DIAMOND := Color("7fe8ff")
const PANTHER := Color("ff4fa8")
const CLOUSEAU := Color("d8b26e")
const EXIT := Color("3fbf6a")

## map path -> ImageTexture
static var _cache: Dictionary = {}

var _texture: Texture2D


func show_map(path: String) -> void:
	if not _cache.has(path):
		_cache[path] = _render(path)
	_texture = _cache[path] as Texture2D
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("120d22"))
	if _texture != null:
		# Keep the map's shape: fit it into the box, centered.
		var tex_size: Vector2 = _texture.get_size()
		var fit: float = minf(size.x / tex_size.x, size.y / tex_size.y)
		var draw_size: Vector2 = tex_size * fit
		draw_texture_rect(_texture, Rect2((size - draw_size) * 0.5, draw_size), false)
	draw_rect(Rect2(Vector2.ZERO, size), Color("8a6aa8"), false, 3.0)


## One pixel per tile.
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
	var image := Image.create_empty(maxi(rect.size.x, 1), maxi(rect.size.y, 1), false, Image.FORMAT_RGBA8)
	if floor_layer != null:
		for cell: Vector2i in floor_layer.get_used_cells():
			image.set_pixelv(cell - rect.position, FLOOR)
	for cell: Vector2i in walls.get_used_cells():
		image.set_pixelv(cell - rect.position, WALL)
	for exit: ExitZone in map.get_exits():
		var r: Rect2 = exit.get_rect()
		_fill(image, rect, Rect2(exit.position + r.position, r.size), EXIT)
	# Local positions: the map is not in the tree (no global transforms); its layers sit at 0, 0.
	_dot(image, rect, (map.get_node("Spawns/PantherSpawn") as Node2D).position, PANTHER)
	_dot(image, rect, (map.get_node("Spawns/ClouseauSpawn") as Node2D).position, CLOUSEAU)
	_dot(image, rect, (map.get_node("World/Diamond") as Node2D).position, DIAMOND)
	map.free()
	return ImageTexture.create_from_image(image)


static func _fill(image: Image, rect: Rect2i, world: Rect2, color: Color) -> void:
	var from: Vector2i = Vector2i((world.position / Map.TILE).floor()) - rect.position
	var to: Vector2i = Vector2i((world.end / Map.TILE).ceil()) - rect.position
	for y in range(from.y, to.y):
		for x in range(from.x, to.x):
			if x >= 0 and y >= 0 and x < image.get_width() and y < image.get_height():
				image.set_pixel(x, y, color)


## A 2x2 dot around a world position.
static func _dot(image: Image, rect: Rect2i, world: Vector2, color: Color) -> void:
	var center: Vector2 = world / Map.TILE
	_fill(image, rect, Rect2((center - Vector2(1.0, 1.0)) * Map.TILE, Vector2(2.0, 2.0) * Map.TILE), color)
