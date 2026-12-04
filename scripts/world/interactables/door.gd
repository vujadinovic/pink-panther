@tool
class_name Door
extends StaticBody2D
## Colored door STUB (owned by area A).
##
## Blocks the way (world layer) until opened. Press E next to it: it opens if
## GameState has the matching key, then emits Events.door_opened(color).
## Origin = BOTTOM-LEFT corner, on the tile grid. Size is in tiles. The bottom
## tile row is drawn as the light "front face", the rest as the dark top, like
## the walls.

const TILE: int = 16

## Which key opens this door (see KeyColors).
@export_enum("red", "blue", "green", "yellow") var color_name: String = "red":
	set(value):
		color_name = value
		queue_redraw()
## Door size in tiles (width, height). Match the wall gap it fills.
@export var size_tiles: Vector2i = Vector2i(2, 2):
	set(value):
		size_tiles = value
		_update_shapes()
		queue_redraw()
## Start open (useful for testing).
@export var starts_open: bool = false

var is_open: bool = false

@onready var _body_shape: CollisionShape2D = $CollisionShape2D
@onready var _zone_shape: CollisionShape2D = $InteractZone/CollisionShape2D


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_body_shape.shape = RectangleShape2D.new()
	_zone_shape.shape = RectangleShape2D.new()
	_update_shapes()
	if starts_open:
		open()


## Called by the player (E) through the InteractZone child.
func interact(_player: Node) -> void:
	if is_open:
		return
	if GameState.has_key(StringName(color_name)):
		open()
	else:
		# TODO(A/D): "locked" feedback (shake, sound, prompt).
		print_debug("Door %s is locked: needs the %s key" % [name, color_name])


func open() -> void:
	if is_open:
		return
	is_open = true
	_body_shape.set_deferred("disabled", true)
	queue_redraw()
	Events.door_opened.emit(StringName(color_name))


func _rect() -> Rect2:
	var size: Vector2 = Vector2(size_tiles * TILE)
	return Rect2(Vector2(0.0, -size.y), size)


func _update_shapes() -> void:
	if not is_node_ready() or Engine.is_editor_hint():
		return
	var rect: Rect2 = _rect()
	var body_rect := _body_shape.shape as RectangleShape2D
	var zone_rect := _zone_shape.shape as RectangleShape2D
	if body_rect == null or zone_rect == null:
		return
	body_rect.size = rect.size
	_body_shape.position = rect.get_center()
	# The E zone reaches one tile beyond the door on every side.
	zone_rect.size = rect.size + Vector2(TILE * 2, TILE * 2)
	_zone_shape.position = rect.get_center()


func _draw() -> void:
	var rect: Rect2 = _rect()
	var color: Color = KeyColors.get_color(StringName(color_name))
	if is_open:
		# Just the threshold on the floor.
		draw_rect(Rect2(rect.position.x, -2.0, rect.size.x, 2.0), color.darkened(0.5))
		return
	var face_height: float = minf(TILE, rect.size.y)
	var top := Rect2(rect.position, Vector2(rect.size.x, rect.size.y - face_height))
	var face := Rect2(Vector2(rect.position.x, -face_height), Vector2(rect.size.x, face_height))
	draw_rect(top, color.darkened(0.55))
	draw_rect(face, color)
	draw_rect(Rect2(face.position, Vector2(face.size.x, 1.0)), color.lightened(0.35))
	draw_rect(Rect2(face.position + Vector2(0.0, face.size.y - 1.0), Vector2(face.size.x, 1.0)), color.darkened(0.35))
	# Keyhole.
	var hole: Vector2 = face.get_center().floor()
	draw_rect(Rect2(hole + Vector2(-1.0, -3.0), Vector2(2.0, 2.0)), Color("1b1020"))
	draw_rect(Rect2(hole + Vector2(-0.5, -1.0), Vector2(1.0, 3.0)), Color("1b1020"))
