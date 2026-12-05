class_name PaintPuddle
extends Node2D
## World object of the Paint Spill ability: a flat triangle of paint on the floor.
## Every peer draws it. Only the authority judges if Clouseau stepped in it.
## Rule: Clouseau slips when he ENTERS the paint. To slip again he must leave it first,
## so he can always get up and walk out.
## A roll jumps over the paint: while Clouseau rolls he is not in it. If he lands in it, that is
## entering it, so he slips then.
## While Clouseau lies in the paint, the Panther cannot be caught (he can run into Clouseau freely).

## How far up the node is moved so the y-sorted World draws it before (under) everything.
## The paint itself is drawn back at the spill point by the child `Paint`.
const SORT_LIFT: float = 100000.0
## Seconds the paint takes to spread from the feet to the full shape. Clouseau slips only
## where the paint has already reached.
const SPREAD_TIME: float = 0.4
## Seconds of fading at the end of its life.
const FADE_TIME: float = 1.0

var _points := PackedVector2Array()
var _lifetime: float = 8.0
var _stun_time: float = 1.5
var _effect_id: StringName = &"paint_slip"
var _color := Color("ff4fa8")
var _age: float = 0.0
var _spill_point := Vector2.ZERO
## Effect put on the Panther while Clouseau lies in the paint: a touch does not catch him.
const SAFE_EFFECT: StringName = &"paint_safe"

var _clouseau_inside: bool = false
var _paint: Node2D = null


## data: points (PackedVector2Array, relative to the spill point), lifetime, stun_time,
## effect_id, color.
func setup(data: Dictionary) -> void:
	_points = data.get("points", PackedVector2Array()) as PackedVector2Array
	_lifetime = float(data.get("lifetime", _lifetime))
	_stun_time = float(data.get("stun_time", _stun_time))
	_effect_id = StringName(data.get("effect_id", _effect_id))
	_color = data.get("color", _color) as Color
	_spill_point = position
	# The throw animation (arm, pail, spray) on the Panther; it does not touch his movement.
	var throw_dir: Vector2 = data.get("dir", Vector2.ZERO) as Vector2
	var panther: Character = Character.find(get_tree(), Roles.PANTHER) if is_inside_tree() else null
	if panther != null and throw_dir != Vector2.ZERO:
		PaintThrowFx.play(panther, throw_dir, _spill_length())
	position = _spill_point + Vector2(0.0, -SORT_LIFT)
	_paint = Node2D.new()
	_paint.name = "Paint"
	_paint.position = Vector2(0.0, SORT_LIFT)
	_paint.draw.connect(_draw_paint)
	add_child(_paint)


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= _lifetime:
		queue_free()
		return
	if _paint != null:
		_paint.queue_redraw()
	if MatchState.is_authority and MatchState.is_playing():
		_judge_clouseau()


func _judge_clouseau() -> void:
	var clouseau: Character = Character.find(get_tree(), Roles.CLOUSEAU)
	if clouseau == null or _points.size() < 3:
		return
	# `anim` is synced, so the authority also sees a remote Clouseau's roll.
	var rolling: bool = clouseau.anim == &"roll" or clouseau.anim == &"slide"
	var inside: bool = not rolling and Geometry2D.is_point_in_polygon(clouseau.global_position - _spill_point, _spread_points())
	if inside and not _clouseau_inside:
		MatchState.request_effect(Roles.CLOUSEAU, _effect_id, _stun_time, {
			MatchTypes.PARAM_ROOTED: true,
			MatchTypes.PARAM_SILENCED: true,
		})
		MatchState.request_effect(Roles.PANTHER, SAFE_EFFECT, _stun_time, {MatchTypes.PARAM_UNCATCHABLE: true})
	_clouseau_inside = inside


## How far the paint reaches from the spill point (px): the throw's droplets fly this far.
func _spill_length() -> float:
	var longest: float = 0.0
	for point: Vector2 in _points:
		longest = maxf(longest, point.length())
	return maxf(longest, 96.0)


## 0 = just spilled, 1 = spread to the full shape.
func _get_spread() -> float:
	return clampf(_age / SPREAD_TIME, 0.0, 1.0)


## The part of the shape the paint covers now (the same shape scaled from the spill point).
## Used both for drawing and for judging, so Clouseau slips only when the paint reaches him.
func _spread_points() -> PackedVector2Array:
	var spread: float = _get_spread()
	var result := PackedVector2Array()
	for p: Vector2 in _points:
		result.append(p * spread)
	return result


func _draw_paint() -> void:
	if _points.size() < 3:
		return
	var spread: float = _get_spread()
	var alpha: float = clampf((_lifetime - _age) / FADE_TIME, 0.0, 1.0)
	# _points = [near -side corner, far edge (rays 0..n), near +side corner]. The shape is cut by
	# walls, so it can be concave: draw it as a strip of triangles (one quad per pair of rays)
	# instead of triangulating the whole polygon.
	var last: int = _points.size() - 1
	var near_a: Vector2 = _points[0] * spread
	var near_b: Vector2 = _points[last] * spread
	var ray_count: int = last - 1
	var fill := Color(_color, 0.85 * alpha)
	var shine := Color(_color.lightened(0.35), 0.55 * alpha)
	for k in ray_count - 1:
		var t0: float = float(k) / float(ray_count - 1)
		var t1: float = float(k + 1) / float(ray_count - 1)
		var n0: Vector2 = near_a.lerp(near_b, t0)
		var n1: Vector2 = near_a.lerp(near_b, t1)
		var f0: Vector2 = _points[k + 1] * spread
		var f1: Vector2 = _points[k + 2] * spread
		_draw_quad(n0, f0, f1, n1, fill)
		if t0 >= 0.2 and t1 <= 0.8:
			_draw_quad(n0.lerp(f0, 0.25), n0.lerp(f0, 0.7), n1.lerp(f1, 0.7), n1.lerp(f1, 0.25), shine)
	var outline := PackedVector2Array()
	for p: Vector2 in _points:
		outline.append(p * spread)
	outline.append(outline[0])
	_paint.draw_polyline(outline, Color(_color.darkened(0.45), alpha), 3.0)


## Two triangles. draw_primitive does not triangulate, so a thin or flat quad never fails.
func _draw_quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, color: Color) -> void:
	var colors := PackedColorArray([color, color, color])
	_paint.draw_primitive(PackedVector2Array([a, b, c]), colors, PackedVector2Array())
	_paint.draw_primitive(PackedVector2Array([a, c, d]), colors, PackedVector2Array())
