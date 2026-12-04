@tool
class_name LevelExit
extends Node2D
## The level exit zone (owned by area A).
##
## While the player stands on it:
##  - with the diamond: emits Events.player_reached_exit, and GameState then
##    emits Events.game_won;
##  - without it: shows a hint.
## It is a floor decal: the origin is the CENTER OF THE TOP EDGE of the zone, so
## that Y-sorting draws the player on top of it.

## Size of the zone on the floor (px). It extends down from the origin. 128 = 2 tiles.
@export var size: Vector2 = Vector2(128.0, 128.0):
	set(value):
		size = value
		_update_shape()
		queue_redraw()
## Shown while the player stands here without the diamond.
@export var locked_hint: String = "Steal the diamond first":
	set(value):
		locked_hint = value
		_update_labels()
## Moves the hint, e.g. to keep it on screen next to a level edge.
@export var hint_offset: Vector2 = Vector2.ZERO:
	set(value):
		hint_offset = value
		_update_labels()
## The hint stays this long after the player steps off.
@export_range(0.0, 5.0, 0.1, "suffix:s") var hint_linger: float = 1.5
@export var open_color: Color = Color("4cc96a")
@export var closed_color: Color = Color("7d8299")

var _hint_left: float = 0.0
var _clock: float = 0.0
var _has_reported: bool = false

@onready var _area: Area2D = $Area
@onready var _shape: CollisionShape2D = $Area/CollisionShape2D
@onready var _label: Label = $Label
@onready var _hint: Label = $Hint


func _ready() -> void:
	_hint.visible = false
	if Engine.is_editor_hint():
		_update_labels()
		return
	_shape.shape = RectangleShape2D.new()
	_update_shape()
	_update_labels()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_clock += delta
	_hint_left = maxf(_hint_left - delta, 0.0)
	var occupied: bool = false
	for body: Node2D in _area.get_overlapping_bodies():
		if body.is_in_group("player"):
			occupied = true
	if occupied and not GameState.is_game_over:
		if not GameState.has_diamond:
			_hint_left = maxf(hint_linger, 0.05)
		elif not _has_reported:
			_has_reported = true
			Events.player_reached_exit.emit()
	_hint.visible = _hint_left > 0.0 and not GameState.has_diamond
	queue_redraw()


## True while the "steal the diamond first" hint is on screen.
func is_hint_visible() -> bool:
	return _hint.visible


func _update_shape() -> void:
	if not is_node_ready():
		return
	_update_labels()
	if Engine.is_editor_hint():
		return
	var rect := _shape.shape as RectangleShape2D
	if rect != null:
		rect.size = size
		_shape.position = Vector2(0.0, size.y * 0.5)


func _update_labels() -> void:
	if not is_node_ready():
		return
	_label.position = Vector2(-120.0, size.y * 0.5 - 28.0)
	_label.size = Vector2(240.0, 56.0)
	_hint.text = locked_hint
	_hint.position = Vector2(-280.0, -72.0) + hint_offset
	_hint.size = Vector2(560.0, 56.0)


func _draw() -> void:
	var rect := Rect2(Vector2(-size.x * 0.5, 0.0), size)
	var open: bool = not Engine.is_editor_hint() and GameState.has_diamond
	var color: Color = open_color if open else closed_color
	var pulse: float = 0.12 * (sin(_clock * 5.0) + 1.0) if open else 0.0
	draw_rect(rect, Color(color, 0.22 + pulse))
	draw_rect(rect.grow(-2.0), color, false, 4.0)
	draw_rect(rect.grow(-14.0), Color(color, 0.5), false, 4.0)
	# Arrow chevrons on the floor, pointing out.
	var mid: Vector2 = rect.get_center()
	for i in 2:
		var tip := mid + Vector2(10.0 + i * 20.0, 0.0)
		draw_polyline(PackedVector2Array([tip + Vector2(-12.0, -14.0), tip, tip + Vector2(-12.0, 14.0)]),
			Color(color, 0.45), 4.0)
