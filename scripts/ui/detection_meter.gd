@tool
class_name DetectionMeter
extends Control
## Detections as eyes (owned by area D): one eye per detection up to
## GameState.MAX_DETECTIONS (3). A detection opens the next eye, red; an extra
## life closes it again. Three open eyes = LOCKDOWN: they pulse, every guard hunts.
## It only reads GameState and listens to Events.

## Seconds an eye that just changed keeps pulsing.
const POP_TIME: float = 0.45

## Size of one eye (px).
@export var eye_size: Vector2 = Vector2(64.0, 36.0):
	set(value):
		eye_size = value
		_update_size()
## Space between two eyes (px).
@export var gap: float = 16.0:
	set(value):
		gap = value
		_update_size()
@export var open_color: Color = Color("ff3348")
@export var closed_color: Color = Color("6c6485")
@export var outline_color: Color = Color("1b1020")

var _count: int = 0
var _max: int = 3
var _pop_index: int = -1
var _pop_left: float = 0.0
var _clock: float = 0.0


func _ready() -> void:
	_update_size()
	if Engine.is_editor_hint():
		return
	_max = GameState.MAX_DETECTIONS
	_count = GameState.detections
	Events.detections_changed.connect(_on_detections_changed)


func _process(delta: float) -> void:
	if _pop_left > 0.0:
		_pop_left = maxf(_pop_left - delta, 0.0)
		queue_redraw()
	if not Engine.is_editor_hint() and GameState.is_lockdown:
		_clock += delta
		queue_redraw()


func _update_size() -> void:
	custom_minimum_size = Vector2(_max * eye_size.x + (_max - 1) * gap, eye_size.y + 8.0)
	size = custom_minimum_size
	queue_redraw()


func _on_detections_changed(detections: int) -> void:
	if detections != _count:
		_pop_index = maxi(detections, _count) - 1
		_pop_left = POP_TIME
	_count = detections
	queue_redraw()


func _draw() -> void:
	for i in _max:
		var center := Vector2(eye_size.x * 0.5 + i * (eye_size.x + gap), eye_size.y * 0.5 + 4.0)
		var scale_factor: float = 1.0
		if i == _pop_index and _pop_left > 0.0:
			scale_factor = 1.0 + 0.35 * sin(_pop_left / POP_TIME * PI)
		elif not Engine.is_editor_hint() and GameState.is_lockdown:
			scale_factor = 1.0 + 0.12 * absf(sin(_clock * 6.0))
		_draw_eye(center, eye_size * 0.5 * scale_factor, i < _count)


## An almond eye: open = white with a red iris, closed = a grey shut lid.
func _draw_eye(center: Vector2, half: Vector2, is_open: bool) -> void:
	var outline := _almond(center, half + Vector2(4.0, 4.0))
	var body := _almond(center, half)
	draw_colored_polygon(outline, outline_color)
	if not is_open:
		draw_colored_polygon(body, closed_color.darkened(0.35))
		# The shut lid: a curved line with lashes.
		var lid := PackedVector2Array()
		for n in 9:
			var t: float = float(n) / 8.0
			lid.append(center + Vector2((t * 2.0 - 1.0) * half.x * 0.85, sin(t * PI) * half.y * 0.35))
		draw_polyline(lid, closed_color.lightened(0.2), 4.0)
		for t: float in [0.25, 0.5, 0.75]:
			var root := center + Vector2((t * 2.0 - 1.0) * half.x * 0.85, sin(t * PI) * half.y * 0.35)
			draw_line(root, root + Vector2((t - 0.5) * 10.0, 8.0), closed_color.lightened(0.2), 3.0)
		return
	draw_colored_polygon(_almond(center, half + Vector2(14.0, 10.0)), Color(open_color, 0.25))
	draw_colored_polygon(outline, outline_color)
	draw_colored_polygon(body, Color("f4f1e8"))
	var iris: float = half.y * 0.8
	draw_circle(center, iris, open_color)
	draw_circle(center, iris * 0.62, open_color.darkened(0.3))
	draw_circle(center, iris * 0.45, outline_color)
	draw_rect(Rect2(center + Vector2(-iris * 0.55, -iris * 0.6), Vector2(5.0, 5.0)), Color.WHITE)


func _almond(center: Vector2, half: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for n in 24:
		var angle: float = TAU * float(n) / 24.0
		# Pointed at the corners: |cos| keeps the width, sin^0.8 rounds the lids.
		var y: float = signf(sin(angle)) * pow(absf(sin(angle)), 0.8) * half.y
		points.append(center + Vector2(cos(angle) * half.x, y))
	return points
