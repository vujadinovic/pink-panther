@tool
class_name MovingLaser
extends LaserTrap
## A laser beam that slides back and forth (area B). Everything of LaserTrap
## applies; the node moves from where it is placed to placed + travel and back.
## Don't let the emitter's path go through walls.

## Offset of the far end of the path (px). 400 = 6.25 tiles.
@export var travel: Vector2 = Vector2(400.0, 0.0):
	set(value):
		travel = value
		queue_redraw()
## Seconds for one way.
@export_range(0.2, 20.0, 0.05, "suffix:s") var travel_time: float = 2.5
## Shifts the movement cycle.
@export_range(0.0, 40.0, 0.05, "suffix:s") var travel_phase: float = 0.0

var _home: Vector2 = Vector2.ZERO
var _travel_clock: float = 0.0


func _ready() -> void:
	super()
	_home = position
	if not Engine.is_editor_hint():
		position = _home + _offset_at(0.0)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_travel_clock += delta
	position = _home + _offset_at(_travel_clock)
	super(delta)


## Global position of the first emitter `ahead` seconds from now (for bots).
func get_position_after(ahead: float) -> Vector2:
	return global_position - position + _home + _offset_at(_travel_clock + ahead)


func _offset_at(time: float) -> Vector2:
	return travel * pingpong((time + travel_phase) / travel_time, 1.0)


func _draw() -> void:
	super()
	if Engine.is_editor_hint():
		draw_line(Vector2.ZERO, travel, Color(1, 1, 1, 0.5), 3.0)
