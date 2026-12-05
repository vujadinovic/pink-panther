class_name PaintThrowFx
extends Node2D
## The Panther's paint throw, drawn over his sprite (it has no throwing frames): about 0.45 s. A pink arm swings a
## small paint pail from behind him through an arc, and when it points where he throws the paint flies out in a
## spray of droplets that land where the puddle spreads. His body squashes a little for the wind-up and stretches
## for the throw (the sprite node's scale only).
## It never touches his movement, input or animation state: he keeps walking or rolling while it plays, and the
## droplets fly in world space, so they stay where they were thrown. A child of the Panther, made on demand.
## PaintPuddle.setup() starts it on every peer (the puddle spawn is replicated), so both players see the throw.

const NODE_NAME: String = "PaintThrow"
const OUTLINE := Color("1b1020")
const PINK := Color("ff5fae")
const PINK_LIGHT := Color("ffa6d4")
const PINK_DARK := Color("c0306f")
const PAIL := Color("aebbd3")
const PAIL_DARK := Color("6f7d99")
## Seconds: wind-up (arm goes back), swing (arm throws), release moment, end of the spray.
const WIND_TIME: float = 0.07
const SWING_TIME: float = 0.09
const SPRAY_TIME: float = 0.34
const TOTAL_TIME: float = WIND_TIME + SWING_TIME + SPRAY_TIME
## Shoulder over the feet and the reach of the arm (px).
const SHOULDER := Vector2(0.0, -46.0)
const ARM_LENGTH: float = 30.0
const DROPLETS: int = 16

var _time: float = TOTAL_TIME
var _dir: Vector2 = Vector2.RIGHT
## Droplets: {from (world), to (world), delay, speed, size, lift}.
var _drops: Array[Dictionary] = []
var _released: bool = false
var _reach: float = 256.0
var _character: Character


## Play a throw toward `direction` for this character (the throw's range is how far the droplets fly).
static func play(character: Character, direction: Vector2, throw_range: float = 256.0) -> void:
	if character == null or not is_instance_valid(character):
		return
	var fx := character.get_node_or_null(NODE_NAME) as PaintThrowFx
	if fx == null:
		fx = PaintThrowFx.new()
		fx.name = NODE_NAME
		fx._character = character
		character.add_child(fx)
	fx.start(direction, throw_range)


func start(direction: Vector2, throw_range: float) -> void:
	_dir = direction.normalized() if direction != Vector2.ZERO else Vector2.RIGHT
	_reach = throw_range
	_time = 0.0
	_released = false
	_drops.clear()
	# Behind him when he throws away from the camera, in front otherwise.
	show_behind_parent = _dir.y < -0.5
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	if _time >= TOTAL_TIME:
		_reset_body()
		set_process(false)
		queue_redraw()
		return
	_time += delta
	if not _released and _time >= WIND_TIME + SWING_TIME * 0.8:
		_released = true
		_make_drops()
	_squash()
	queue_redraw()


func _exit_tree() -> void:
	_reset_body()


## The sprite node of the character squashes for the wind-up and stretches for the throw.
func _squash() -> void:
	var visual: Node2D = _character.get_visual() if is_instance_valid(_character) else null
	if visual == null:
		return
	var s := Vector2.ONE
	if _time < WIND_TIME:
		var u: float = _time / WIND_TIME
		s = Vector2(1.0 + 0.07 * u, 1.0 - 0.07 * u)
	elif _time < WIND_TIME + SWING_TIME:
		var u: float = (_time - WIND_TIME) / SWING_TIME
		s = Vector2(1.07 - 0.13 * u, 0.93 + 0.14 * u)
	else:
		var u: float = clampf((_time - WIND_TIME - SWING_TIME) / 0.15, 0.0, 1.0)
		s = Vector2(0.94 + 0.06 * u, 1.07 - 0.07 * u)
	visual.scale = s


func _reset_body() -> void:
	if is_instance_valid(_character) and _character.get_visual() != null:
		_character.get_visual().scale = Vector2.ONE


func _make_drops() -> void:
	var origin: Vector2 = global_position + SHOULDER + _dir * ARM_LENGTH
	var rng := RandomNumberGenerator.new()
	rng.seed = int(origin.x * 31.0 + origin.y * 17.0)
	for i in DROPLETS:
		var angle: float = rng.randf_range(-0.42, 0.42)
		var distance: float = _reach * rng.randf_range(0.25, 1.0)
		_drops.append({
			"from": origin,
			"to": global_position + _dir.rotated(angle) * distance,
			"delay": rng.randf_range(0.0, 0.07),
			"speed": rng.randf_range(0.7, 1.0),
			"size": rng.randf_range(3.0, 6.5),
			"lift": rng.randf_range(20.0, 44.0),
		})


## Arm angle relative to the throw direction: from far behind to straight ahead.
func _arm_angle() -> float:
	var side: float = 1.0 if _dir.x >= 0.0 else -1.0
	if _time < WIND_TIME:
		var wind: float = _time / WIND_TIME
		return side * lerpf(-1.1, -2.2, wind * (2.0 - wind))  # winds back
	var u: float = clampf((_time - WIND_TIME) / SWING_TIME, 0.0, 1.0)
	return side * lerpf(-2.2, 0.0, u * u * (3.0 - 2.0 * u))


func _draw() -> void:
	if _time >= TOTAL_TIME:
		return
	_draw_drops()
	if _time < WIND_TIME + SWING_TIME + 0.12:
		_draw_arm()


func _draw_arm() -> void:
	var side: float = 1.0 if _dir.x >= 0.0 else -1.0
	var shoulder: Vector2 = SHOULDER + Vector2(side * 9.0, 0.0)
	var hand: Vector2 = shoulder + _dir.rotated(_arm_angle()) * PantherArm.REACH
	var alpha: float = clampf((WIND_TIME + SWING_TIME + 0.12 - _time) / 0.1, 0.0, 1.0)
	# The pail goes behind the paw (it hangs from it), the arm over it.
	var axis: Vector2 = (hand - shoulder).normalized()
	_draw_pail(hand, axis, alpha)
	PantherArm.draw_arm(self, shoulder, hand, -side, alpha)


## A small paint pail held by the paw: a tapered tub with a band, a lip, a wire handle to the paw, and the paint
## in its mouth until it is thrown. One piece with one outline.
func _draw_pail(paw: Vector2, axis: Vector2, alpha: float) -> void:
	var side: Vector2 = axis.orthogonal()
	var bottom: Vector2 = paw + axis * 3.0
	var mouth: Vector2 = paw + axis * 19.0
	var body := PackedVector2Array([bottom - side * 5.5, mouth - side * 9.5, mouth + side * 9.5, bottom + side * 5.5])
	var outline := body.duplicate()
	outline.append(body[0])
	# wire handle: from both sides of the mouth back to the paw
	draw_line(mouth - side * 9.0, paw - axis * 1.0, Color(OUTLINE, alpha), 3.0)
	draw_line(mouth + side * 9.0, paw - axis * 1.0, Color(OUTLINE, alpha), 3.0)
	draw_colored_polygon(body, Color(PAIL, alpha))
	draw_polyline(outline, Color(OUTLINE, alpha), 2.5)
	var band_a: Vector2 = bottom.lerp(mouth, 0.45)
	draw_line(band_a - side * 7.4, band_a + side * 7.4, Color(PAIL_DARK, alpha), 3.0)
	draw_line(mouth - side * 9.5, mouth + side * 9.5, Color(Color("dfe6f3"), alpha), 3.0)  # the lip
	# the paint in its mouth until it is thrown
	if _time < WIND_TIME + SWING_TIME * 0.8:
		draw_circle(mouth + axis * 1.5, 7.5, Color(OUTLINE, alpha))
		draw_circle(mouth + axis * 1.5, 6.0, Color(PINK, alpha))
		draw_circle(mouth + axis * 2.5 - side * 2.0, 2.0, Color(PINK_LIGHT, alpha))
	else:
		# a dribble down the front after the throw
		draw_line(mouth - side * 3.0, mouth - side * 3.0 - axis * 7.0, Color(PINK, alpha), 3.0)


func _draw_drops() -> void:
	var since: float = _time - (WIND_TIME + SWING_TIME * 0.8)
	for drop: Dictionary in _drops:
		var u: float = (since - float(drop["delay"])) / (SPRAY_TIME * float(drop["speed"]))
		if u <= 0.0:
			continue
		var fade: float = clampf((1.0 - u) * 4.0, 0.0, 1.0)
		if u >= 1.0:
			continue
		var at: Vector2 = (drop["from"] as Vector2).lerp(drop["to"] as Vector2, u)
		at.y -= sin(u * PI) * float(drop["lift"])
		var r: float = float(drop["size"]) * (1.0 - 0.45 * u)
		var local: Vector2 = to_local(at)
		draw_circle(local, r + 1.5, Color(OUTLINE, fade))
		draw_circle(local, r, Color(PINK, fade))
		draw_circle(local + Vector2(-r * 0.3, -r * 0.3), maxf(r * 0.35, 1.0), Color(PINK_LIGHT, fade))
