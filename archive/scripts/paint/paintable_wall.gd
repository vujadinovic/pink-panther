@tool
class_name PaintableWall
extends Node2D
## A wall segment the player can paint pink and blend into (area A).
##
## Place it on the FRONT FACE of a horizontal wall: the origin is the bottom-left
## corner of the face, on the floor line (snap it to the tile grid, like a Door).
## The face is width_tiles wide and face_height tall, above the origin.
## Unpainted: a subtle dashed pink outline shows that painting is possible.
## F nearby (player): costs 1 paint the first time, paints it with a splash, and
## the player blends in. Painted walls stay pink and are free to reuse.
## In group "paintable_walls"; its Area child is on layer "paintable_walls".

## Emitted once, when it gets painted (for SFX).
signal painted

## Tile size in px (1 tile = 64 px).
const TILE: float = 64.0
## The blended player stands this far in front of the face (px), clear of the wall.
const BLEND_GAP: float = 30.0

## Width of the painted area, in tiles.
@export_range(1, 8) var width_tiles: int = 2:
	set(value):
		width_tiles = value
		_update_shape()
		queue_redraw()
## Height of the wall face (px). 64 = one tile, the face of a 2-tile wall.
@export var face_height: float = 64.0:
	set(value):
		face_height = value
		_update_shape()
		queue_redraw()
## Start painted (handy for testing and for level design).
@export var starts_painted: bool = false
## Length of the paint animation (s).
@export_range(0.05, 2.0, 0.05, "suffix:s") var paint_time: float = 0.35
@export var paint_color: Color = Color("ff6fb5"):
	set(value):
		paint_color = value
		queue_redraw()
## The "you can paint here" dashed outline.
@export var hint_color: Color = Color(1.0, 0.44, 0.71, 0.5):
	set(value):
		hint_color = value
		queue_redraw()

var is_painted: bool = false
## True while the player is blended into this wall.
var is_occupied: bool = false

var _paint_amount: float = 0.0
var _clock: float = 0.0

@onready var _shape: CollisionShape2D = $Area/CollisionShape2D


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_shape.shape = RectangleShape2D.new()
	_update_shape()
	if starts_painted:
		is_painted = true
		_paint_amount = 1.0


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_clock += delta
	if is_painted and _paint_amount < 1.0:
		_paint_amount = minf(_paint_amount + delta / maxf(paint_time, 0.01), 1.0)
	queue_redraw()


## The face rectangle in local coordinates.
func get_face_rect() -> Rect2:
	return Rect2(Vector2(0.0, -face_height), Vector2(width_tiles * TILE, face_height))


## Where the blended player's feet go (global).
func get_blend_point() -> Vector2:
	return global_position + Vector2(width_tiles * TILE * 0.5, BLEND_GAP)


## Distance from a global point to the bottom edge of the face (for "in reach").
func distance_to(point: Vector2) -> float:
	var left: Vector2 = global_position
	var right: Vector2 = global_position + Vector2(width_tiles * TILE, 0.0)
	return Geometry2D.get_closest_point_to_segment(point, left, right).distance_to(point)


## Paint it (once). The cost is the caller's business (see Player).
func paint() -> void:
	if is_painted:
		return
	is_painted = true
	_paint_amount = 0.0
	if is_inside_tree():
		PaintSplash.spawn(get_parent(), global_position + get_face_rect().get_center(), 72.0, paint_color)
	painted.emit()


func _update_shape() -> void:
	if not is_node_ready() or Engine.is_editor_hint():
		return
	var rect := _shape.shape as RectangleShape2D
	if rect != null:
		var face: Rect2 = get_face_rect()
		rect.size = face.size
		_shape.position = face.get_center()


func _draw() -> void:
	var face: Rect2 = get_face_rect()
	if _paint_amount < 1.0:
		_draw_hint(face)
	if not is_painted:
		return
	# The paint spreads out from the middle while it is being painted.
	var t: float = 1.0 - pow(1.0 - _paint_amount, 3.0)
	var covered := Rect2(face.get_center() - face.size * 0.5 * Vector2(t, 1.0), face.size * Vector2(t, 1.0))
	draw_rect(covered, paint_color)
	draw_rect(Rect2(covered.position, Vector2(covered.size.x, 6.0)), paint_color.lightened(0.3))
	draw_rect(Rect2(covered.position + Vector2(0.0, covered.size.y - 6.0), Vector2(covered.size.x, 6.0)), paint_color.darkened(0.2))
	# Brush strokes and drips.
	for i in width_tiles * 3:
		var x: float = covered.position.x + (i + 0.5) * covered.size.x / (width_tiles * 3.0)
		draw_line(Vector2(x, face.position.y + 10.0), Vector2(x + 6.0, face.end.y - 16.0), Color(paint_color.lightened(0.15), 0.6), 3.0)
		if i % 2 == 0:
			var drip: float = 6.0 + 4.0 * float(i % 3) + (2.0 * sin(_clock * 1.5 + i) if not is_occupied else 0.0)
			draw_rect(Rect2(Vector2(x - 2.0, face.end.y - 6.0), Vector2(4.0, drip)), paint_color.darkened(0.1))
	if is_occupied:
		# The thief's shape, faintly, inside the wall.
		var center := Vector2(face.get_center().x, face.end.y - 26.0)
		draw_colored_polygon(DrawUtil.ellipse(center, Vector2(26.0, 22.0), 20), Color(paint_color.darkened(0.12), 0.9))
		for side: float in [-1.0, 1.0]:
			draw_rect(Rect2(center + Vector2(side * 9.0 - 2.0, -6.0), Vector2(4.0, 6.0)), Color(paint_color.darkened(0.45), 0.8))


## A subtle dashed outline that breathes: "you can paint this".
func _draw_hint(face: Rect2) -> void:
	var pulse: float = 0.75 + 0.25 * sin(_clock * 2.5)
	var color := Color(hint_color, hint_color.a * pulse)
	var inner: Rect2 = face.grow(-4.0)
	var corners := PackedVector2Array([inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)])
	for i in 4:
		draw_dashed_line(corners[i], corners[(i + 1) % 4], color, 3.0, 10.0)
	# A small brush icon in the middle.
	var mid: Vector2 = face.get_center()
	draw_line(mid + Vector2(-8.0, 8.0), mid + Vector2(6.0, -6.0), color, 4.0)
	draw_rect(Rect2(mid + Vector2(4.0, -10.0), Vector2(8.0, 8.0)), color)
