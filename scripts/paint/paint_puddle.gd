class_name PaintPuddle
extends Node2D
## A pink paint puddle on the floor (area A). A guard or Clouseau who steps in it
## slips: the puddle calls body.slip(slip_seconds). It fades away after lifetime.
## A floor decal: the origin is the TOP of the ellipse, so Y-sorting draws anyone
## standing in it on top. Use place_center() to put its middle on a point.
## Its Area is on layer "puddles", mask inspector + guards.

## Emitted when someone slips in it (local; for SFX).
signal slipped(body: Node2D)

const LAYER_PUDDLES: int = 1 << 8
const MASK_SLIPPERS: int = (1 << 2) | (1 << 9)

## Half width and half height of the puddle (px). 56 x 24 = almost 2 x 0.75 tiles.
@export var radii: Vector2 = Vector2(56.0, 24.0)
## How long it stays (s), fade included.
@export_range(0.5, 60.0, 0.5, "suffix:s") var lifetime: float = 8.0
## The last part of the lifetime it fades out (s).
@export_range(0.0, 10.0, 0.1, "suffix:s") var fade_time: float = 1.5
## How long a guard / Clouseau is stunned (s).
@export_range(0.1, 10.0, 0.1, "suffix:s") var slip_seconds: float = 1.6
@export var color: Color = Color("ff6fb5")

var _age: float = 0.0

@onready var _area: Area2D = $Area


func _ready() -> void:
	_area.collision_layer = LAYER_PUDDLES
	_area.collision_mask = MASK_SLIPPERS
	var points := PackedVector2Array()
	for point: Vector2 in DrawUtil.ellipse(Vector2(0.0, radii.y), radii * 0.85, 16):
		points.append(point)
	var shape := ConvexPolygonShape2D.new()
	shape.points = points
	($Area/CollisionShape2D as CollisionShape2D).shape = shape
	_area.body_entered.connect(_on_body_entered)


## Put the middle of the puddle on a global point.
func place_center(center: Vector2) -> void:
	global_position = center - Vector2(0.0, radii.y)


## Middle of the puddle (global).
func get_center() -> Vector2:
	return global_position + Vector2(0.0, radii.y)


func _process(delta: float) -> void:
	_age += delta
	if _age >= lifetime:
		queue_free()
		return
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if body.has_method("slip"):
		body.call("slip", slip_seconds)
		slipped.emit(body)
		PaintSplash.spawn(get_parent(), body.global_position, 40.0, color)


func _draw() -> void:
	var grow: float = clampf(_age / 0.15, 0.0, 1.0)
	var alpha: float = 1.0 if fade_time <= 0.0 else clampf((lifetime - _age) / fade_time, 0.0, 1.0)
	var center := Vector2(0.0, radii.y)
	var r: Vector2 = radii * (0.4 + 0.6 * grow)
	draw_colored_polygon(DrawUtil.ellipse(center, r, 24), Color(color.darkened(0.25), 0.85 * alpha))
	draw_colored_polygon(DrawUtil.ellipse(center + Vector2(-4.0, -2.0), r * Vector2(0.86, 0.78), 24), Color(color, 0.9 * alpha))
	# Splats around the edge and a wet shine.
	for i in 5:
		var angle: float = TAU * float(i) / 5.0 + 0.6
		var spot: Vector2 = center + Vector2(cos(angle) * r.x * 1.05, sin(angle) * r.y * 1.05)
		draw_colored_polygon(DrawUtil.ellipse(spot, Vector2(7.0, 4.0), 10), Color(color, 0.85 * alpha))
	draw_colored_polygon(DrawUtil.ellipse(center + Vector2(-r.x * 0.35, -r.y * 0.35), Vector2(r.x * 0.25, 3.0), 12),
		Color(1, 1, 1, 0.45 * alpha))
