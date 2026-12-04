class_name LightPulse
extends Node2D
## One slow light pulse fired by a LaserTurret (area B). Carries its own
## HazardArea and frees itself on a hit or at the end of its flight.
## Created in code by the turret; its position is the point ON THE FLOOR.

## Hitbox radius on the floor (px).
const RADIUS: float = 12.0
## How high above the floor the pulse is drawn (px).
const HEIGHT: float = 20.0

var _turret: LaserTurret
var _direction: Vector2 = Vector2.RIGHT
var _distance: float = 0.0
var _fire_time: float = 0.0


func setup(turret: LaserTurret, direction: Vector2, distance: float, fire_time: float) -> void:
	_turret = turret
	_direction = direction
	_distance = distance
	_fire_time = fire_time
	position = direction * LaserTurret.MUZZLE


func _ready() -> void:
	var hazard := HazardArea.new()
	hazard.source = _turret
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	hazard.add_child(shape)
	add_child(hazard)
	hazard.hit_player.connect(_on_hit_player)


func _physics_process(_delta: float) -> void:
	var traveled: float = (_turret.get_clock() - _fire_time) * _turret.pulse_speed
	if traveled > _distance:
		queue_free()
		return
	position = _direction * (LaserTurret.MUZZLE + traveled)


func _draw() -> void:
	var color: Color = _turret.pulse_color
	draw_colored_polygon(DrawUtil.ellipse(Vector2.ZERO, Vector2(9.0, 4.0), 10), Color(color, 0.3))
	draw_circle(Vector2(0.0, -HEIGHT), RADIUS + 8.0, Color(color, 0.18))
	draw_circle(Vector2(0.0, -HEIGHT), RADIUS + 4.0, Color(color, 0.35))
	draw_circle(Vector2(0.0, -HEIGHT), RADIUS, color)
	draw_circle(Vector2(0.0, -HEIGHT), RADIUS * 0.55, color.lightened(0.5))
	draw_circle(Vector2(-3.0, -HEIGHT - 3.0), 3.0, Color.WHITE)


func _on_hit_player(_player: Node2D) -> void:
	queue_free()
