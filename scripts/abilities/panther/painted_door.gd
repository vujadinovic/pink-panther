class_name PaintedDoor
extends Node2D
## World object of the Painted Door ability: a pink door painted on a wall.
## "entrance": the door the Panther paints (the outline grows over `draw_time`, then it opens).
## "exit": the door he steps out of, open from the start.
## Every peer draws it from `data` alone. Origin = the bottom edge of the wall cell, so the
## y-sorted World draws it over the wall and under characters standing in front of it.

const STYLE_FRONT: int = 0  ## upright on the wall's front face (Panther below the wall)
const STYLE_SIDE_LEFT: int = 1  ## on the left side of the wall (Panther to the left)
const STYLE_SIDE_RIGHT: int = 2  ## on the right side of the wall (Panther to the right)
const STYLE_TOP: int = 3  ## flat hatch on the wall top (Panther above the wall)

## Half width of the door (px). The wall cell is 64 px wide.
const HALF_WIDTH: float = 26.0
## Height of the straight sides before the round top (px). With the round top the door is
## 88 px tall: it covers the wall's front face (1 tile) and reaches onto its top, so the
## Panther standing in front of it does not hide it.
const SIDE_HEIGHT: float = 62.0
## Points on the round top.
const ARC_POINTS: int = 12
## Seconds of fading at the end of its life (or after a cancel).
const FADE_TIME: float = 0.5

var _kind: StringName = &"entrance"
var _style: int = STYLE_FRONT
var _draw_time: float = 0.8
var _lifetime: float = 2.5
var _color := Color("ff4fa8")
var _age: float = 0.0
## Age at which a cancel started the fade (-1 = not cancelled).
var _cancel_age: float = -1.0
var _outline := PackedVector2Array()
var _outline_lengths := PackedFloat32Array()


## data: kind (&"entrance" / &"exit"), style (STYLE_*), draw_time, lifetime, color.
func setup(data: Dictionary) -> void:
	_kind = StringName(data.get("kind", _kind))
	_style = int(data.get("style", _style))
	_draw_time = float(data.get("draw_time", _draw_time))
	_lifetime = float(data.get("lifetime", _lifetime))
	_color = data.get("color", _color) as Color
	_build_outline()


func _physics_process(delta: float) -> void:
	_age += delta
	if _is_drawing() and _cancel_age < 0.0 and _drawing_interrupted():
		cancel()
	var end_age: float = _lifetime if _cancel_age < 0.0 else _cancel_age + FADE_TIME
	if _age >= end_age:
		queue_free()
		return
	queue_redraw()


## Stop painting: the half-drawn door fades away.
func cancel() -> void:
	if _cancel_age < 0.0:
		_cancel_age = _age


func is_cancelled() -> bool:
	return _cancel_age >= 0.0


func _is_drawing() -> bool:
	return _kind == &"entrance" and _age < _draw_time


## The same rule on every peer: the painting stops if the Panther cannot move or the match is over.
func _drawing_interrupted() -> bool:
	return not MatchState.is_playing() or not MatchState.can_move(Roles.PANTHER)


## The door outline from the bottom-left corner, up, over the round top, down to the bottom-right.
func _build_outline() -> void:
	var points := PackedVector2Array()
	points.append(Vector2(-HALF_WIDTH, 0.0))
	points.append(Vector2(-HALF_WIDTH, -SIDE_HEIGHT))
	for i in range(1, ARC_POINTS):
		var angle: float = PI + PI * float(i) / float(ARC_POINTS)
		points.append(Vector2(0.0, -SIDE_HEIGHT) + Vector2(cos(angle), sin(angle)) * HALF_WIDTH)
	points.append(Vector2(HALF_WIDTH, -SIDE_HEIGHT))
	points.append(Vector2(HALF_WIDTH, 0.0))
	_outline = PackedVector2Array()
	for p: Vector2 in points:
		_outline.append(_shape_point(p))
	_outline_lengths = PackedFloat32Array([0.0])
	for i in range(1, _outline.size()):
		_outline_lengths.append(_outline_lengths[i - 1] + _outline[i].distance_to(_outline[i - 1]))


## Puts a point of the upright door into the style's place on the wall cell.
## The origin is the bottom-center of the wall cell (cell = 64 x 64 px).
func _shape_point(p: Vector2) -> Vector2:
	match _style:
		STYLE_SIDE_LEFT:
			# Narrow door on the left edge of the cell, as if seen from the side.
			return Vector2(-28.0 + p.x * 0.3, p.y * 0.7 - 4.0)
		STYLE_SIDE_RIGHT:
			return Vector2(28.0 + p.x * 0.3, p.y * 0.7 - 4.0)
		STYLE_TOP:
			# Flat hatch lying on the top of the wall, near its upper edge.
			return Vector2(p.x * 0.8, -12.0 + p.y * 0.5)
	return Vector2(p.x, p.y - 2.0)


func _draw() -> void:
	if _outline.size() < 2:
		return
	var alpha: float = 1.0
	if _cancel_age >= 0.0:
		alpha = clampf(1.0 - (_age - _cancel_age) / FADE_TIME, 0.0, 1.0)
	else:
		alpha = clampf((_lifetime - _age) / FADE_TIME, 0.0, 1.0)
	var progress: float = 1.0
	if _kind == &"entrance" and _draw_time > 0.0:
		progress = clampf(_age / _draw_time, 0.0, 1.0)
	if _cancel_age >= 0.0 and _kind == &"entrance" and _draw_time > 0.0:
		progress = clampf(_cancel_age / _draw_time, 0.0, 1.0)
	var opened: bool = progress >= 1.0 and _cancel_age < 0.0
	# Fill: a faint pink while painting, a dark doorway once it is done.
	var fill_color: Color = Color("2a0f22", 0.95 * alpha) if opened else Color(_color, 0.25 * progress * alpha)
	draw_colored_polygon(_outline, fill_color)
	if opened:
		# Pink glow at the bottom of the doorway.
		var glow := PackedVector2Array([_outline[0], _outline[_outline.size() - 1],
			_outline[_outline.size() - 1].lerp(_outline[_outline.size() - 2], 0.4),
			_outline[0].lerp(_outline[1], 0.4)])
		draw_colored_polygon(glow, Color(_color, 0.35 * alpha))
	# Outline painted up to `progress` of its length.
	var total: float = _outline_lengths[_outline_lengths.size() - 1]
	var reach: float = total * progress
	var drawn := PackedVector2Array([_outline[0]])
	var tip: Vector2 = _outline[0]
	for i in range(1, _outline.size()):
		if _outline_lengths[i] <= reach:
			drawn.append(_outline[i])
			tip = _outline[i]
		else:
			var seg: float = _outline_lengths[i] - _outline_lengths[i - 1]
			var t: float = (reach - _outline_lengths[i - 1]) / seg if seg > 0.0 else 0.0
			tip = _outline[i - 1].lerp(_outline[i], t)
			drawn.append(tip)
			break
	if drawn.size() >= 2:
		draw_polyline(drawn, Color(_color.darkened(0.5), alpha), 7.0)
		draw_polyline(drawn, Color(_color, alpha), 4.0)
	if _kind == &"entrance" and progress < 1.0 and _cancel_age < 0.0:
		# The brush tip.
		draw_circle(tip, 5.0, Color(_color.lightened(0.4), alpha))
	elif opened and _style == STYLE_FRONT:
		# Door knob.
		draw_circle(Vector2(HALF_WIDTH - 7.0, -SIDE_HEIGHT * 0.45), 3.0, Color(_color.lightened(0.3), alpha))
