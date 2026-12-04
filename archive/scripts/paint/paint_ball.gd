class_name PaintBall
extends Node2D
## A thrown ball of paint (area A). Flies in a short arc along the floor and lands
## at its range or in front of the first wall / prop (world layer). On landing:
## Events.noise_made(position, noise_radius), a PaintPuddle, Events.puddle_created.
## Created by the player with setup(); its position is the point ON THE FLOOR.

## Emitted when it lands (local; for SFX).
signal landed(landing_position: Vector2)

const WORLD_MASK: int = 1
## Height the ball starts at (px above the floor: the player's paws).
const LAUNCH_HEIGHT: float = 24.0
## It lands this far before a wall it would hit (px).
const WALL_MARGIN: float = 20.0

## Flight speed along the floor (px/s). 900 = ~14 tiles/s.
@export var speed: float = 900.0
## Highest point of the arc on a full-range throw (px).
@export var arc_height: float = 56.0
## Guards and Clouseau within this distance of the landing point hear it (px). 448 = 7 tiles.
@export var noise_radius: float = 448.0
@export var puddle_scene: PackedScene = preload("res://scenes/paint/paint_puddle.tscn")
@export var color: Color = Color("ff6fb5")

var _from: Vector2 = Vector2.ZERO
var _to: Vector2 = Vector2.ZERO
var _direction: Vector2 = Vector2.RIGHT
var _max_range: float = 320.0
var _flight_time: float = 0.1
var _time: float = 0.0
var _arc: float = 0.0


## Call before adding it to the tree: start point (floor, global), direction and range (px).
func setup(from: Vector2, direction: Vector2, max_range: float) -> void:
	_from = from
	_direction = direction.normalized() if direction != Vector2.ZERO else Vector2.RIGHT
	_max_range = max_range


func _ready() -> void:
	global_position = _from
	_to = _find_landing()
	var distance: float = _from.distance_to(_to)
	_flight_time = maxf(distance / speed, 0.12)
	_arc = arc_height * clampf(distance / maxf(_max_range, 1.0), 0.35, 1.0)
	z_index = 5


## Where it comes down: max range, or just before the first wall on the way.
func _find_landing() -> Vector2:
	var end: Vector2 = _from + _direction * _max_range
	var query := PhysicsRayQueryParameters2D.create(_from, end, WORLD_MASK)
	query.hit_from_inside = true
	var hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return end
	var wall: Vector2 = hit["position"]
	return _from + _direction * maxf(_from.distance_to(wall) - WALL_MARGIN, 0.0)


## Landing point (global), known once it is in the tree.
func get_landing_point() -> Vector2:
	return _to


func _physics_process(delta: float) -> void:
	_time += delta
	var t: float = clampf(_time / _flight_time, 0.0, 1.0)
	global_position = _from.lerp(_to, t)
	queue_redraw()
	if t >= 1.0:
		_land()


func _land() -> void:
	var at: Vector2 = _to
	Events.noise_made.emit(at, noise_radius)
	if puddle_scene != null:
		var puddle := puddle_scene.instantiate() as PaintPuddle
		get_parent().add_child(puddle)
		puddle.place_center(at)
	Events.puddle_created.emit(at)
	PaintSplash.spawn(get_parent(), at, 64.0, color)
	landed.emit(at)
	queue_free()


func _draw() -> void:
	var t: float = clampf(_time / _flight_time, 0.0, 1.0)
	var height: float = LAUNCH_HEIGHT * (1.0 - t) + _arc * 4.0 * t * (1.0 - t)
	var ball := Vector2(0.0, -height)
	# Shadow on the floor, smaller the higher the ball.
	var shadow: float = 1.0 - 0.4 * height / maxf(_arc + LAUNCH_HEIGHT, 1.0)
	draw_colored_polygon(DrawUtil.ellipse(Vector2.ZERO, Vector2(10.0, 4.0) * shadow, 12), Color(0, 0, 0, 0.3))
	# A short trail, then the ball with an outline and a shine.
	draw_line(ball, ball - _direction * 18.0 + Vector2(0.0, 4.0), Color(color, 0.45), 6.0)
	draw_circle(ball, 11.0, color.darkened(0.55))
	draw_circle(ball, 9.0, color)
	draw_circle(ball + Vector2(-3.0, -3.0), 3.0, Color(1, 1, 1, 0.8))
