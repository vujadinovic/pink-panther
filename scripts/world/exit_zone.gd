@tool
class_name ExitZone
extends Area2D
## One exit candidate: a mat lying flat on the floor. Origin = BOTTOM-LEFT corner.
## Trigger logic and the per-viewer look are added with the match rules.

## Tile size in px (1 tile = 64 px).
const TILE: int = 64
const UNKNOWN_COLOR := Color("8a8a96")

## Id of this exit (0..N-1). Exit 0 is the one in the Panther spawn room.
@export var exit_id: int = 0
## Size in tiles (width, height).
@export var size_tiles: Vector2i = Vector2i(2, 2):
	set(value):
		size_tiles = value
		_update_shape()
		queue_redraw()

@onready var _shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	_shape.shape = RectangleShape2D.new()
	_update_shape()


## The mat rect in local coordinates.
func get_rect() -> Rect2:
	var size: Vector2 = Vector2(size_tiles * TILE)
	return Rect2(Vector2(0.0, -size.y), size)


func _update_shape() -> void:
	if not is_node_ready():
		return
	var rectangle := _shape.shape as RectangleShape2D
	if rectangle == null:
		return
	rectangle.size = get_rect().size
	_shape.position = get_rect().get_center()


func _draw() -> void:
	_draw_unknown(get_rect().grow(-4.0))


## Neutral grey hatch with a "?": the viewer cannot tell whether this exit is real.
func _draw_unknown(rect: Rect2) -> void:
	draw_rect(rect, Color(UNKNOWN_COLOR, 0.22))
	var step: float = 24.0
	var offset: float = step
	while offset < rect.size.x + rect.size.y:
		var from := Vector2(minf(offset, rect.size.x), maxf(offset - rect.size.x, 0.0))
		var to := Vector2(maxf(offset - rect.size.y, 0.0), minf(offset, rect.size.y))
		draw_line(rect.position + from, rect.position + to, Color(UNKNOWN_COLOR, 0.5), 4.0)
		offset += step
	draw_rect(rect, UNKNOWN_COLOR, false, 3.0)
	_draw_text(rect, "?", 48, Color.WHITE)


func _draw_text(rect: Rect2, text: String, font_size: int, color: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	var origin := Vector2(rect.position.x, rect.get_center().y + font_size * 0.35)
	draw_string_outline(font, origin, text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, 8, Color("1b1020"))
	draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, color)
