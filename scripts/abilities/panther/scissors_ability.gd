class_name ScissorsAbility
extends Ability
## Panther, slot 1 (key I): pulls out a big pair of scissors and snips for a short window.
## The direct counter to Clouseau's net (his I) and lasso (his O): a net or lasso that hits the Panther
## while the window is open is cut and does not hold him.
## The net (NetProjectile) and the lasso (LassoProjectile) check the window: the net is cut if the scissors
## are pressed up to 0.5 s before or up to 0.5 s after it reaches the Panther, the lasso up to 0.2 s before
## or up to 0.4 s after.

## Effect id put on the Panther while the scissors are out. No params, so it changes nothing by
## itself; it only tells the authority (and the net) that the Panther is cutting right now.
const CUT_EFFECT: StringName = &"scissors_cut"
## Scissors hand position: in front of the feet, at hand height (px).
const HAND_FORWARD: float = 26.0
const HAND_HEIGHT: float = -44.0
## Blade length and handle ring radius (px).
const BLADE_LENGTH: float = 34.0
const RING_RADIUS: float = 5.0
## Widest opening of the blades (radians, about 50 degrees).
const MAX_OPEN: float = 0.9
## Drawing scale of the scissors (the sprites are shown at 1.4).
const DRAW_SCALE: float = 1.4

## Seconds the scissors are out: the cut window.
@export var cut_window: float = 0.5
## How many snips the animation shows in the window.
@export var snips: int = 3

## Seconds since the scissors came out; < 0 = put away.
var _anim_time: float = -1.0
## Facing when the scissors came out; the animation turns with the Panther.
var _dir: Vector2 = Vector2.RIGHT


func _init() -> void:
	ability_id = &"scissors"
	display_name = "Scissors"
	description = "Pull out scissors. Cuts a net (press up to 0.5 s before or after it reaches you) or a lasso (up to 0.2 s before or 0.4 s after)."
	cooldown = 2.5
	hud_color = Color("c9d3e0")


func _ready() -> void:
	z_index = 1


func _physics_process(delta: float) -> void:
	super(delta)
	if _anim_time < 0.0:
		return
	_anim_time += delta
	if _anim_time >= cut_window:
		_anim_time = -1.0
	queue_redraw()


## True while the scissors are out (on this peer).
func is_cutting() -> bool:
	return _anim_time >= 0.0


func _activate() -> void:
	_start_anim()
	MatchState.request_effect(character.role, CUT_EFFECT, cut_window)


func _on_remote_activated() -> void:
	_start_anim()


func _start_anim() -> void:
	_anim_time = 0.0
	queue_redraw()


func _draw() -> void:
	if _anim_time < 0.0 or character == null:
		return
	var t: float = clampf(_anim_time / cut_window, 0.0, 1.0)
	# Pop out over the first 15 %, put away over the last 15 %.
	var grow: float = minf(smoothstep(0.0, 0.15, t), 1.0 - smoothstep(0.85, 1.0, t))
	# Snips in the middle 70 %: open, close, open, close...
	var snip_t: float = clampf((t - 0.15) / 0.7, 0.0, 1.0)
	var open: float = absf(sin(snip_t * PI * float(snips))) * MAX_OPEN
	if t < 0.15:
		open = MAX_OPEN * grow
	var dir: Vector2 = character.facing.normalized() if character.facing != Vector2.ZERO else _dir
	_dir = dir
	var hand := Vector2(dir.x * HAND_FORWARD, HAND_HEIGHT + dir.y * HAND_FORWARD * 0.5)
	draw_set_transform(hand, dir.angle(), Vector2(grow, grow) * DRAW_SCALE)
	_draw_scissors(open)
	# A white "snip" flash at the tips each time the blades close.
	var closing: float = 1.0 - open / MAX_OPEN
	if t > 0.15 and t < 0.85 and closing > 0.85:
		var tip := Vector2(BLADE_LENGTH + 6.0, 0.0)
		var flash := Color(1.0, 1.0, 1.0, (closing - 0.85) / 0.15)
		for i in 3:
			var a: float = -0.7 + 0.7 * float(i)
			draw_line(tip, tip + Vector2(cos(a), sin(a)) * 12.0, flash, 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Scissors pointing along +x, pivot at the origin, blades `open` radians apart.
func _draw_scissors(open: float) -> void:
	var outline := Color("1e1a24")
	var steel := Color("dfe6ee")
	var handle := Color("ff4fa8")
	for side: float in [-1.0, 1.0]:
		var angle: float = side * open * 0.5
		# Blade: a long thin wedge from the pivot to the tip.
		var blade := PackedVector2Array([
			Vector2(-2.0, -3.5), Vector2(BLADE_LENGTH, 0.0), Vector2(-2.0, 3.5)])
		var rotated := PackedVector2Array()
		for p in blade:
			rotated.append(p.rotated(angle))
		var closed := rotated.duplicate()
		closed.append(rotated[0])
		draw_polyline(closed, outline, 4.0)
		draw_colored_polygon(rotated, steel)
		# Handle: a ring behind the pivot, on the same lever as its blade (so it opens the other way).
		var ring: Vector2 = Vector2(-RING_RADIUS - 5.0, 0.0).rotated(angle)
		draw_line(Vector2.ZERO, ring, outline, 5.0)
		draw_line(Vector2.ZERO, ring, handle, 3.0)
		draw_arc(ring, RING_RADIUS, 0.0, TAU, 16, outline, 5.0)
		draw_arc(ring, RING_RADIUS, 0.0, TAU, 16, handle, 3.0)
	# Pivot screw.
	draw_circle(Vector2.ZERO, 3.5, outline)
	draw_circle(Vector2.ZERO, 2.0, Color("ffe14d"))
