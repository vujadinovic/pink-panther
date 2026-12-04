@tool
class_name Door
extends StaticBody2D
## Door that opens by itself when a character comes near, and closes behind it.
## A closed door is on the world layer, so it also blocks sight. The state is local on
## every peer (it follows from the character positions).
## Origin = BOTTOM-LEFT corner of the door rect, on the tile grid. The bottom tile row is
## drawn as the light front face, the rest as the dark top, like the walls.

signal opened
signal closed

## Tile size in px (1 tile = 64 px).
const TILE: int = 64
const THRESHOLD_HEIGHT: float = 8.0

## Door size in tiles (width, height). 2x2 in horizontal walls, 1x2 in vertical walls.
@export var size_tiles: Vector2i = Vector2i(2, 2):
	set(value):
		size_tiles = value
		_update_shapes()
		queue_redraw()
@export var door_color: Color = Color("7a4e2d"):
	set(value):
		door_color = value
		queue_redraw()
## The sensor is the door rect grown by this many tiles on every side.
@export var sensor_margin_tiles: float = 1.0:
	set(value):
		sensor_margin_tiles = value
		_update_shapes()
## Seconds with nobody near before the door closes.
@export var close_delay: float = 1.0
## Seconds of the visual slide.
@export var open_time: float = 0.15
## Start open.
@export var starts_open: bool = false
## Open and close by itself. False = only open() / close() move it.
@export var auto_open: bool = true

var is_open: bool = false

var _empty_time: float = 0.0
## 0 = closed, 1 = open (visual only).
var _open_amount: float = 0.0

@onready var _body_shape: CollisionShape2D = $CollisionShape2D
@onready var _sensor: Area2D = $Sensor
@onready var _sensor_shape: CollisionShape2D = $Sensor/CollisionShape2D


func _ready() -> void:
	_body_shape.shape = RectangleShape2D.new()
	_sensor_shape.shape = RectangleShape2D.new()
	_update_shapes()
	if starts_open and not Engine.is_editor_hint():
		open()
		_open_amount = 1.0
		queue_redraw()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if auto_open:
		if _sensor.has_overlapping_bodies():
			_empty_time = 0.0
			open()
		elif is_open:
			_empty_time += delta
			if _empty_time >= close_delay:
				close()
	var wanted: float = 1.0 if is_open else 0.0
	if _open_amount != wanted:
		_open_amount = move_toward(_open_amount, wanted, delta / maxf(open_time, 0.001))
		queue_redraw()


func open() -> void:
	if is_open:
		return
	is_open = true
	_empty_time = 0.0
	if _body_shape != null:
		_body_shape.set_deferred("disabled", true)
	opened.emit()


func close() -> void:
	if not is_open:
		return
	is_open = false
	if _body_shape != null:
		_body_shape.set_deferred("disabled", false)
	closed.emit()


## The door rect in local coordinates.
func get_rect() -> Rect2:
	var size: Vector2 = Vector2(size_tiles * TILE)
	return Rect2(Vector2(0.0, -size.y), size)


func _update_shapes() -> void:
	if not is_node_ready():
		return
	var rect: Rect2 = get_rect()
	var body_rect := _body_shape.shape as RectangleShape2D
	var sensor_rect := _sensor_shape.shape as RectangleShape2D
	if body_rect == null or sensor_rect == null:
		return
	body_rect.size = rect.size
	_body_shape.position = rect.get_center()
	sensor_rect.size = rect.size + Vector2.ONE * sensor_margin_tiles * TILE * 2.0
	_sensor_shape.position = rect.get_center()


func _draw() -> void:
	var rect: Rect2 = get_rect()
	if _open_amount > 0.0:
		# The threshold on the floor.
		draw_rect(Rect2(rect.position.x, -THRESHOLD_HEIGHT, rect.size.x, THRESHOLD_HEIGHT), door_color.darkened(0.5))
		draw_rect(Rect2(rect.position.x, -THRESHOLD_HEIGHT, rect.size.x, 2.0), door_color.darkened(0.25))
	if _open_amount >= 1.0:
		return
	# The panel shrinks upward while the door opens.
	draw_set_transform(Vector2(0.0, rect.position.y * _open_amount), 0.0, Vector2(1.0, 1.0 - _open_amount))
	var face_height: float = minf(TILE, rect.size.y)
	var top := Rect2(rect.position, Vector2(rect.size.x, rect.size.y - face_height))
	var face := Rect2(Vector2(rect.position.x, -face_height), Vector2(rect.size.x, face_height))
	draw_rect(top, door_color.darkened(0.55))
	draw_rect(Rect2(top.position, Vector2(top.size.x, 4.0)), door_color.darkened(0.4))
	draw_rect(face, door_color)
	draw_rect(Rect2(face.position, Vector2(face.size.x, 4.0)), door_color.lightened(0.35))
	draw_rect(Rect2(face.position + Vector2(0.0, face.size.y - 6.0), Vector2(face.size.x, 6.0)), door_color.darkened(0.35))
	var tiles: int = maxi(roundi(face.size.x / TILE), 1)
	for i in tiles:
		var panel := Rect2(face.position + Vector2(i * TILE + 8.0, 12.0), Vector2(TILE - 16.0, face.size.y - 26.0))
		draw_rect(panel, door_color.darkened(0.15))
		draw_rect(Rect2(panel.position, Vector2(panel.size.x, 2.0)), door_color.darkened(0.3))
		draw_rect(Rect2(panel.position + Vector2(0.0, panel.size.y - 2.0), Vector2(panel.size.x, 2.0)), door_color.lightened(0.2))
	draw_set_transform(Vector2.ZERO)
