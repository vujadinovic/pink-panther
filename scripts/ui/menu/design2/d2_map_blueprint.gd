class_name D2MapBlueprint
extends Control
## Menu design 2: the map picker as a blueprint. ‹ [map drawing] NAME / size, exits, hazards / dots ›.
## The drawing is built once per map from the map scene (walls, exits, spawns, diamond), like
## scripts/ui/menu/map_preview.gd but in blueprint colors, plus a few facts for the text.

signal step_requested(step: int)

const BOX_SIZE := Vector2(948.0, 180.0)
const IMAGE_BOX := Rect2(108.0, 15.0, 420.0, 150.0)
const INFO_X: float = 556.0
const INFO_WIDTH: float = 290.0
const NAME_SIZE: int = 40

const WALL := Color(0.59, 0.80, 1.0, 0.92)
const FLOOR := Color(1.0, 1.0, 1.0, 0.07)
const EXIT := Color("6effaa")
const PANTHER := Color("ff4fa8")
const CLOUSEAU := Color("d8b26e")
const DIAMOND := Color.WHITE

## map path -> {"texture": Texture2D, "tiles": Vector2i, "exits": int, "lasers": int, "cameras": int}
static var _cache: Dictionary = {}

var prev_button: Button
var next_button: Button

var _info: Dictionary = {}
var _index: int = 0
var _count: int = 1
var _join_mode: bool = false
var _locked: bool = false
var _name: Label
var _meta: Label


func _ready() -> void:
	size = BOX_SIZE
	custom_minimum_size = BOX_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	prev_button = _arrow("‹", -1, 18.0)
	next_button = _arrow("›", 1, BOX_SIZE.x - 18.0 - 64.0)
	_name = D2Style.label("", D2Style.BLACK, NAME_SIZE, Color("e6f2ff"), 2)
	D2Style.place(_name, Vector2(INFO_X, 24.0))
	add_child(_name)
	_meta = D2Style.label("", D2Style.MONO, 19, D2Style.BLUE)
	_meta.add_theme_constant_override("line_spacing", 4)
	D2Style.place(_meta, Vector2(INFO_X + 2.0, 80.0))
	add_child(_meta)


## index / count: where this map is in the list (the dots).
func show_map(path: String, display_name: String, index: int, count: int) -> void:
	if not _cache.has(path):
		_cache[path] = _render(path)
	_info = _cache[path] as Dictionary
	_index = index
	_count = count
	_set_name(display_name.to_upper())
	_meta.text = _facts()
	queue_redraw()


## Join: the host picks the map, so the blueprint is shown faded with a note.
func set_join_mode(on: bool) -> void:
	_join_mode = on
	modulate = Color(1, 1, 1, 0.55) if on else Color.WHITE
	if on:
		_set_name("HOST PICKS IT")
		_meta.text = "the host chooses\nthe scene of the crime"
	queue_redraw()


## A paid map this computer has not unlocked: the drawing is shaded and gets a padlock.
func set_locked(on: bool) -> void:
	_locked = on
	queue_redraw()


func _facts() -> String:
	if _info.is_empty():
		return ""
	var tiles: Vector2i = _info["tiles"]
	var lines: Array[String] = ["%d × %d tiles · %d exits" % [tiles.x, tiles.y, _info["exits"]]]
	var hazards: Array[String] = []
	if int(_info["lasers"]) > 0:
		hazards.append("lasers")
	if int(_info["cameras"]) > 0:
		hazards.append("cameras")
	lines.append(" · ".join(hazards) if not hazards.is_empty() else "no hazards")
	return "\n".join(lines)


## The name gets smaller until it fits next to the drawing.
func _set_name(text: String) -> void:
	_name.text = text
	var font: Font = _name.get_theme_font("font")
	var font_size: int = NAME_SIZE
	while font_size > 20 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > INFO_WIDTH:
		font_size -= 2
	_name.add_theme_font_size_override("font_size", font_size)
	_name.position.y = 24.0 + (NAME_SIZE - font_size) * 0.6


func _draw() -> void:
	var area := Rect2(Vector2.ZERO, BOX_SIZE)
	draw_rect(area, D2Style.BLUEPRINT)
	var x: float = 20.0
	while x < BOX_SIZE.x:
		draw_line(Vector2(x, 0.0), Vector2(x, BOX_SIZE.y), Color(1, 1, 1, 0.08), 1.0)
		x += 20.0
	var y: float = 20.0
	while y < BOX_SIZE.y:
		draw_line(Vector2(0.0, y), Vector2(BOX_SIZE.x, y), Color(1, 1, 1, 0.08), 1.0)
		y += 20.0
	draw_rect(area, Color("123a66"), false, 3.0)
	var texture: Texture2D = _info.get("texture") as Texture2D
	if texture != null:
		var tex_size: Vector2 = texture.get_size()
		var fit: float = minf(IMAGE_BOX.size.x / tex_size.x, IMAGE_BOX.size.y / tex_size.y)
		var draw_size: Vector2 = tex_size * fit
		draw_texture_rect(texture, Rect2(IMAGE_BOX.position + (IMAGE_BOX.size - draw_size) * 0.5, draw_size), false)
	if _locked:
		draw_rect(IMAGE_BOX, Color(D2Style.NIGHT, 0.65))
		_draw_padlock(IMAGE_BOX.get_center(), 1.8)
	if not _join_mode and _count > 1:
		for i in _count:
			var center := Vector2(INFO_X + 8.0 + i * 20.0, 152.0)
			draw_circle(center, 6.0, Color.WHITE if i == _index else Color(D2Style.BLUE, 0.35))


## center = the middle of the padlock; unit 1.0 = about 48 px tall.
func _draw_padlock(center: Vector2, unit: float) -> void:
	var shackle := center + Vector2(0.0, -6.0) * unit
	draw_arc(shackle, 11.0 * unit, PI, TAU, 24, D2Style.CREAM, 5.0 * unit, true)
	for side: float in [-11.0, 11.0]:
		draw_line(shackle + Vector2(side, 0.0) * unit, shackle + Vector2(side, 7.0) * unit, D2Style.CREAM, 5.0 * unit)
	var body: StyleBoxFlat = D2Style.box(D2Style.PINK, int(5.0 * unit), D2Style.CREAM, 3)
	draw_style_box(body, Rect2(center + Vector2(-18.0, -1.0) * unit, Vector2(36.0, 26.0) * unit))
	draw_circle(center + Vector2(0.0, 9.0) * unit, 4.0 * unit, D2Style.INK)
	draw_rect(Rect2(center + Vector2(-2.0, 10.0) * unit, Vector2(4.0, 9.0) * unit), D2Style.INK)


func _arrow(text: String, step: int, x: float) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_ALL
	D2Style.place(button, Vector2(x, 30.0), Vector2(64.0, 120.0))
	var normal := D2Style.box(Color.TRANSPARENT, 8, Color(D2Style.BLUE, 0.7), 3)
	var hover := D2Style.box(Color(D2Style.BLUE, 0.15), 8, D2Style.BLUE, 3)
	var focus := D2Style.box(Color.TRANSPARENT, 10, Color.WHITE, 3)
	focus.set_expand_margin_all(4.0)
	var off := D2Style.box(Color.TRANSPARENT, 8, Color(D2Style.BLUE, 0.2), 3)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_stylebox_override("disabled", off)
	button.add_theme_font_override("font", D2Style.BLACK)
	button.add_theme_font_size_override("font_size", 48)
	for key: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		button.add_theme_color_override(key, D2Style.BLUE)
	button.add_theme_color_override("font_disabled_color", Color(D2Style.BLUE, 0.25))
	button.pressed.connect(func() -> void: step_requested.emit(step))
	add_child(button)
	return button


## One pixel per tile.
static func _render(path: String) -> Dictionary:
	var info: Dictionary = {"texture": null, "tiles": Vector2i.ZERO, "exits": 0, "lasers": 0, "cameras": 0}
	var scene := load(path) as PackedScene
	if scene == null:
		return info
	var map := scene.instantiate() as Map
	if map == null:
		return info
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
	var exits: Array = map.get_exits()
	for exit: ExitZone in exits:
		var r: Rect2 = exit.get_rect()
		_fill(image, rect, Rect2(exit.position + r.position, r.size), EXIT)
	_dot(image, rect, (map.get_node("Spawns/PantherSpawn") as Node2D).position, PANTHER)
	_dot(image, rect, (map.get_node("Spawns/ClouseauSpawn") as Node2D).position, CLOUSEAU)
	_dot(image, rect, (map.get_node("World/Diamond") as Node2D).position, DIAMOND)
	var hazards: Node = map.get_node_or_null("World/Hazards")
	if hazards != null:
		for hazard: Node in hazards.get_children():
			if hazard is LaserBarrier:
				info["lasers"] = int(info["lasers"]) + 1
			elif hazard is SecurityCamera:
				info["cameras"] = int(info["cameras"]) + 1
	map.free()
	info["texture"] = ImageTexture.create_from_image(image)
	info["tiles"] = rect.size
	info["exits"] = exits.size()
	return info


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
