class_name ClouseauArmRig
extends Node2D
## Clouseau's throwing arm, drawn over his sprite: shoulder -> elbow -> hand with 2-bone IK, plus what he
## holds (net bundle, lasso coil, fake diamond). The sprite has no throwing frames, so the abilities pose
## this arm instead. A child of the Clouseau character, made on demand by `for_character()`.
## One ability at a time drives it (`begin(driver, aim)` ... `release(driver)`).

const NODE_NAME: String = "ThrowArm"
const OUTLINE := Color("1b1020")
const SLEEVE := Color("c5a063")
const SLEEVE_DARK := Color("8e562c")
const SKIN := Color("f5c18c")
const NET_COLOR := Color("efe3c4")
const ROPE_COLOR := Color("d9b878")
const GEM_COLOR := Color("7fe8ff")
## Shoulder position relative to the feet (the sprite is 90 px tall; the body is short and wide).
const SHOULDER := Vector2(0.0, -40.0)
## How far the shoulder sits to the side of the body, along the right-hand side of the aim (px).
const SHOULDER_SIDE := Vector2(13.0, 5.0)
const UPPER_ARM: float = 21.0
const FOREARM: float = 20.0

## Look direction of the throw (normalized).
var aim: Vector2 = Vector2.RIGHT
## Hand position along the aim: -1 = pulled back behind the shoulder, 0 = relaxed, 1 = arm fully out.
var reach: float = 0.0
## Hand height above the shoulder line (px; negative = down at the hip).
var lift: float = 0.0
## Hand offset to the side (px, along the right-hand side of the aim). For waving.
var sway: float = 0.0
## What the hand holds: &"" (nothing), &"net", &"lasso", &"diamond".
var prop: StringName = &""
## Size of the prop (the diamond grows out of the pocket).
var prop_scale: float = 1.0
## Spin of the lasso coil (radians), set by the ability.
var prop_spin: float = 0.0

var _driver: Object = null
## 0 = in front of the body, 1 = behind it, -1 = not placed yet.
var _layer: int = -1


## The rig of this character (made if it does not exist yet).
static func for_character(character: Character) -> ClouseauArmRig:
	var found := character.get_node_or_null(NODE_NAME) as ClouseauArmRig
	if found != null:
		return found
	var rig := ClouseauArmRig.new()
	rig.name = NODE_NAME
	character.add_child(rig)
	return rig


func _ready() -> void:
	visible = false


func _process(_delta: float) -> void:
	if visible:
		_update_layer()
		queue_redraw()


## `driver` starts to pose the arm (the last one to call this owns it).
func begin(driver: Object, look: Vector2) -> void:
	_driver = driver
	aim = look.normalized() if look != Vector2.ZERO else aim
	reach = 0.0
	lift = 0.0
	sway = 0.0
	prop = &""
	prop_scale = 1.0
	prop_spin = 0.0
	_layer = -1
	visible = true


func set_pose(new_reach: float, new_lift: float, new_sway: float = 0.0) -> void:
	reach = new_reach
	lift = new_lift
	sway = new_sway


## Only the driver that began the pose may hide the arm.
func release(driver: Object) -> void:
	if driver == _driver:
		_driver = null
		visible = false
		prop = &""


## Where the hand is, in world coordinates.
func get_hand_global() -> Vector2:
	return to_global(_hand_local())


func _right_side() -> Vector2:
	return aim.rotated(PI * 0.5)


func _shoulder_local() -> Vector2:
	var side: Vector2 = _right_side()
	return SHOULDER + Vector2(side.x * SHOULDER_SIDE.x, side.y * SHOULDER_SIDE.y)


func _hand_local() -> Vector2:
	var forward: float = 24.0 + 16.0 * reach if reach >= 0.0 else 24.0 + 38.0 * reach
	# The ground plane is squashed on screen, so a throw toward the camera looks shorter.
	var along: Vector2 = Vector2(aim.x, aim.y * 0.75) * forward
	return _shoulder_local() + along + Vector2(0.0, -lift) + _right_side() * sway


## An arm that points away from the camera is behind the body; otherwise it is in front of it.
func _update_layer() -> void:
	var layer: int = 1 if aim.y < -0.35 else 0
	if layer == _layer:
		return
	_layer = layer
	var parent: Node = get_parent()
	var visual: Node = parent.get_node_or_null("Visual")
	if layer == 1 and visual != null:
		parent.move_child(self, visual.get_index())
	else:
		parent.move_child(self, parent.get_child_count() - 1)


func _draw() -> void:
	var shoulder: Vector2 = _shoulder_local()
	var hand: Vector2 = _hand_local()
	var to_hand: Vector2 = hand - shoulder
	var reach_len: float = minf(to_hand.length(), UPPER_ARM + FOREARM - 0.5)
	reach_len = maxf(reach_len, 6.0)
	var u: Vector2 = to_hand.normalized() if to_hand.length() > 0.01 else Vector2.DOWN
	hand = shoulder + u * reach_len
	# Elbow: the point where the two bones meet. It bends down (or outward when the arm is vertical).
	var a: float = (UPPER_ARM * UPPER_ARM - FOREARM * FOREARM + reach_len * reach_len) / (2.0 * reach_len)
	var h: float = sqrt(maxf(UPPER_ARM * UPPER_ARM - a * a, 0.0))
	var bend: Vector2 = u.orthogonal()
	if absf(bend.y) < 0.3:
		if bend.x * _right_side().x < 0.0:
			bend = -bend
	elif bend.y < 0.0:
		bend = -bend
	var elbow: Vector2 = shoulder + u * a + bend * h
	_limb(shoulder, elbow, 13.0, SLEEVE)
	_limb(elbow, hand, 12.0, SLEEVE)
	# Dark cuff at the wrist and the hand.
	var wrist: Vector2 = hand - (hand - elbow).normalized() * 4.0
	draw_line(wrist, hand, OUTLINE, 12.0)
	draw_line(wrist, hand, SLEEVE_DARK, 8.0)
	draw_circle(hand, 6.5, OUTLINE)
	draw_circle(hand, 4.5, SKIN)
	_draw_prop(hand)


func _limb(from: Vector2, to: Vector2, width: float, color: Color) -> void:
	draw_line(from, to, OUTLINE, width + 4.0)
	draw_circle(from, (width + 4.0) * 0.5, OUTLINE)
	draw_circle(to, (width + 4.0) * 0.5, OUTLINE)
	draw_line(from, to, color, width)
	draw_circle(from, width * 0.5, color)
	draw_circle(to, width * 0.5, color)


func _draw_prop(hand: Vector2) -> void:
	match prop:
		&"net":
			_draw_net_bundle(hand + Vector2(0.0, -6.0))
		&"lasso":
			_draw_coil(hand + Vector2(0.0, -4.0))
		&"diamond":
			_draw_gem(hand + Vector2(0.0, -9.0 * prop_scale), prop_scale)


## A crumpled ball of net with a loose strand.
func _draw_net_bundle(center: Vector2) -> void:
	draw_circle(center, 8.0, OUTLINE)
	draw_circle(center, 6.0, NET_COLOR)
	for i in 3:
		var angle: float = 0.4 + float(i) * 1.1
		var offset := Vector2(cos(angle), sin(angle)) * 5.0
		draw_line(center - offset, center + offset, SLEEVE_DARK, 1.5)
	draw_arc(center, 3.2, 0.5, 4.5, 10, SLEEVE_DARK, 1.5)


## A coil of rope that spins above the hand.
func _draw_coil(center: Vector2) -> void:
	var squash: float = 0.55
	for ring in 2:
		var r: float = 11.0 - float(ring) * 4.0
		var points := PackedVector2Array()
		for i in 21:
			var angle: float = prop_spin + TAU * float(i) / 20.0
			points.append(center + Vector2(cos(angle) * r, sin(angle) * r * squash))
		draw_polyline(points, OUTLINE, 5.0)
		draw_polyline(points, ROPE_COLOR, 2.5)


func _draw_gem(center: Vector2, gem_scale: float) -> void:
	if gem_scale <= 0.05:
		return
	var points := PackedVector2Array([
		center + Vector2(-7.0, -10.0) * gem_scale, center + Vector2(7.0, -10.0) * gem_scale,
		center + Vector2(12.0, -2.0) * gem_scale, center + Vector2(0.0, 11.0) * gem_scale,
		center + Vector2(-12.0, -2.0) * gem_scale,
	])
	draw_colored_polygon(points, GEM_COLOR)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-7.0, -10.0) * gem_scale, center + Vector2(0.0, -2.0) * gem_scale,
		center + Vector2(-12.0, -2.0) * gem_scale,
	]), GEM_COLOR.lightened(0.5))
	var outline: PackedVector2Array = points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, OUTLINE, 2.5)
	var glint: float = (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.016)) * 6.0 * gem_scale
	var at: Vector2 = center + Vector2(11.0, -12.0) * gem_scale
	draw_line(at + Vector2(-glint, 0.0), at + Vector2(glint, 0.0), Color.WHITE, 2.0)
	draw_line(at + Vector2(0.0, -glint), at + Vector2(0.0, glint), Color.WHITE, 2.0)
