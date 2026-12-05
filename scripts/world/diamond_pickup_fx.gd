class_name DiamondPickupFx
extends Node2D
## The Panther takes the diamond (about 1 s): he stops for a moment (a short `rooted` effect the authority sends),
## squashes and reaches out a pink arm, the gem lifts off the pedestal in an arc into his paw, goes up over his
## head and snaps into its place there with a flash, a ring, a starburst of sparkles and a small hop.
## Visual only: every peer builds it when MatchState.diamond_holder_changed says the Panther has the diamond
## (Diamond.gd does that). It hides the diamond over his head (CarryIcon) until the gem has arrived there.

const OUTLINE := Color("1b1020")
const GEM := Color("7fe8ff")
const GEM_LIGHT := Color("d4fbff")
const PINK := Color("ff5fae")
const PINK_LIGHT := Color("ffa6d4")
const PINK_DARK := Color("c0306f")
const REACH_TIME: float = 0.2
const LIFT_END: float = 0.55
const TOTAL_TIME: float = 1.0
## Height of the arc the gem takes over the straight line (px).
const ARC_HEIGHT: float = 34.0
## Where the gem rides over the Panther's head (the CarryIcon's place, relative to his feet) and his shoulder.
const HEAD_POINT := Vector2(0.0, -112.0)
const SHOULDER := Vector2(0.0, -46.0)
const ARM_REACH: float = 46.0
const HOP_HEIGHT: float = 14.0

var time: float = 0.0

var _diamond: Diamond
var _panther: Character
var _start: Vector2 = Vector2.ZERO
var _shook: bool = false
var _flashed: bool = false


## Start the animation for this match's diamond and Panther. Null when there is no diamond.
static func play(match_node: Match) -> DiamondPickupFx:
	var diamond: Diamond = match_node.get_map().get_diamond()
	if diamond == null:
		return null
	var fx := DiamondPickupFx.new()
	fx.name = "DiamondPickupFx"
	fx._diamond = diamond
	fx._panther = match_node.get_character(Roles.PANTHER)
	match_node.get_map().get_node("World").add_child(fx)
	return fx


func _ready() -> void:
	z_index = 3
	_start = _diamond.global_position + Vector2(0.0, -58.0)


func _exit_tree() -> void:
	_set_carry_hidden(false)
	_set_body(0.0, Vector2.ONE)


func _process(delta: float) -> void:
	time += delta
	if time >= TOTAL_TIME:
		queue_free()
		return
	# The diamond over his head stays hidden until the gem has flown there.
	_set_carry_hidden(time < LIFT_END)
	_animate_body()
	if not _flashed and time >= LIFT_END:
		_flashed = true
		if is_instance_valid(_panther) and _panther.get_visual() != null:
			_panther.get_visual().call("flash", 0.18)
	if not _shook and time >= LIFT_END:
		_shook = true
		var camera: Camera2D = get_viewport().get_camera_2d()
		if camera != null and camera.has_method("shake"):
			camera.call("shake", 3.0)
	queue_redraw()


func _head_world() -> Vector2:
	if is_instance_valid(_panther):
		return _panther.global_position + HEAD_POINT
	return _diamond.global_position + HEAD_POINT


func _shoulder_world() -> Vector2:
	if is_instance_valid(_panther):
		return _panther.global_position + SHOULDER
	return _diamond.global_position + SHOULDER


func _set_carry_hidden(do_hide: bool) -> void:
	if not is_instance_valid(_panther):
		return
	var carry := _panther.get_node_or_null("CarryIcon") as Node2D
	if carry != null:
		carry.visible = not do_hide and MatchState.diamond_holder == Roles.PANTHER


## Squash while reaching, a hop when the gem lands on his head (the sprite node's scale and position only).
func _animate_body() -> void:
	var scale_value := Vector2.ONE
	var lift: float = 0.0
	if time < REACH_TIME:
		var u: float = time / REACH_TIME
		scale_value = Vector2(1.0 + 0.06 * u, 1.0 - 0.07 * u)
	elif time < LIFT_END:
		var u: float = (time - REACH_TIME) / (LIFT_END - REACH_TIME)
		scale_value = Vector2(1.06 - 0.10 * u, 0.93 + 0.12 * u)
	elif time < LIFT_END + 0.3:
		var u: float = (time - LIFT_END) / 0.3
		scale_value = Vector2(0.96 + 0.04 * u, 1.05 - 0.05 * u)
		lift = sin(u * PI) * HOP_HEIGHT
	_set_body(lift, scale_value)


func _set_body(lift: float, scale_value: Vector2) -> void:
	if not is_instance_valid(_panther) or _panther.get_visual() == null:
		return
	var visual: Node2D = _panther.get_visual()
	visual.position.y = -lift
	visual.scale = scale_value


## Where the gem is now (world), and whether it has arrived.
func get_gem_position() -> Vector2:
	if time < REACH_TIME:
		return _start + Vector2(0.0, -sin(time / REACH_TIME * PI) * 3.0)
	var u: float = clampf((time - REACH_TIME) / (LIFT_END - REACH_TIME), 0.0, 1.0)
	var eased: float = u * u * (3.0 - 2.0 * u)
	var pos: Vector2 = _start.lerp(_head_world(), eased)
	pos.y -= sin(u * PI) * ARC_HEIGHT
	return pos


func _draw() -> void:
	var gem_world: Vector2 = get_gem_position()
	_draw_glow()
	_draw_arm(gem_world)
	_draw_gem(to_local(gem_world))
	if time >= LIFT_END:
		_draw_burst(to_local(_head_world()), time - LIFT_END)


## A ring on the floor around the pedestal when the gem leaves it.
func _draw_glow() -> void:
	var u: float = clampf(time / 0.45, 0.0, 1.0)
	if u >= 1.0:
		return
	var center: Vector2 = to_local(_diamond.global_position)
	var points := DrawUtil.ellipse(center, Vector2(26.0 + 46.0 * u, 10.0 + 18.0 * u), 24)
	var closed := points.duplicate()
	closed.append(points[0])
	draw_polyline(closed, Color(GEM_LIGHT, 0.9 * (1.0 - u)), 3.0)


## The pink arm from his shoulder to the gem: it reaches out for it, and then straight up as the gem is tossed over
## his head. It is the same limb the paint throw uses (PantherArm).
func _draw_arm(gem_world: Vector2) -> void:
	if not is_instance_valid(_panther) or time > LIFT_END + 0.1:
		return
	var side: float = 1.0 if _diamond.global_position.x >= _panther.global_position.x else -1.0
	var shoulder: Vector2 = to_local(_shoulder_world()) + Vector2(side * 9.0, 0.0)
	var alpha: float = clampf((LIFT_END + 0.1 - time) / 0.1, 0.0, 1.0)
	PantherArm.draw_arm(self, shoulder, to_local(gem_world), -side, alpha)


func _draw_gem(center: Vector2) -> void:
	# It grows a little when it is lifted and pulses when it lands.
	var s: float = 1.0
	if time >= LIFT_END:
		s = 1.0 + 0.5 * maxf(1.0 - (time - LIFT_END) / 0.2, 0.0)
	var points := PackedVector2Array([
		center + Vector2(-8.0, -12.0) * s, center + Vector2(8.0, -12.0) * s, center + Vector2(14.0, -3.0) * s,
		center + Vector2(0.0, 12.0) * s, center + Vector2(-14.0, -3.0) * s,
	])
	if time >= LIFT_END + 0.25:
		return  # the CarryIcon shows it from here on
	var radius: float = 16.0 + 6.0 * sin(time * 24.0)
	draw_circle(center, radius * s, Color(GEM_LIGHT, 0.25))
	draw_colored_polygon(points, GEM)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-8.0, -12.0) * s, center + Vector2(0.0, -3.0) * s, center + Vector2(-14.0, -3.0) * s,
	]), GEM.lightened(0.55))
	var outline := points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, OUTLINE, 3.0)


## A starburst and a ring where the gem lands over his head.
func _draw_burst(center: Vector2, since: float) -> void:
	var u: float = clampf(since / 0.4, 0.0, 1.0)
	if u >= 1.0:
		return
	var fade: float = 1.0 - u
	draw_arc(center, 10.0 + 38.0 * u, 0.0, TAU, 28, Color(GEM_LIGHT, 0.9 * fade), 4.0 * fade + 1.0)
	for i in 8:
		var angle: float = TAU * float(i) / 8.0 + 0.3
		var length: float = (10.0 + 30.0 * u) * (1.0 if i % 2 == 0 else 0.65)
		var from: Vector2 = center + Vector2.from_angle(angle) * (8.0 + 10.0 * u)
		var to: Vector2 = center + Vector2.from_angle(angle) * (8.0 + length)
		draw_line(from, to, Color(OUTLINE, fade), 6.0)
		draw_line(from, to, Color(1.0, 1.0, 1.0, fade), 3.0)
