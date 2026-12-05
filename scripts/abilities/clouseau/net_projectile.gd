class_name NetProjectile
extends ClouseauThrow
## The thrown net: wind-up, a net that opens in flight, then it reaches the Panther and closes around him.
## If he does not cut it in time he is caught (Clouseau wins). A miss is hauled back by its rope.
##
## The cut (Panther's Scissors, slot I): T = the moment the net reaches him (its center is `contact_px` = 0.5 tile
## from him). The net is cut if the scissors were pressed up to 0.5 s before T (their effect is still
## running at T) or up to 0.5 s after T (the net needs 0.5 s to close; a press during that time cuts it).

enum Stage { WINDUP, FLIGHT, HOLD, RETURN, CLOSING, CAUGHT, CUT }

## Arm raised back before the throw (s).
const WINDUP_TIME: float = 0.16
## The arm snaps forward in this time at the start of the flight (s).
const SNAP_TIME: float = 0.09
## The net hangs at the end of its flight before it is hauled back (s).
const HOLD_TIME: float = 0.08
## The net closes around the Panther this long (s). A cut during this time still saves him.
const CLOSE_TIME: float = 0.5
## The cut net falls apart this long (s).
const CUT_TIME: float = 0.75
const RADIUS_START: float = 10.0
## The net opens to this radius (px; 44 = 0.7 tile).
const RADIUS_END: float = 44.0
## Where on the Panther the net closes (radius, px).
const RADIUS_CLOSED: float = 24.0
## Where the net leaves the hand, in front of Clouseau (px).
const START_OFFSET: float = 30.0
const RETURN_SPEED: float = 900.0
## The object disappears this long after the catch (s).
const LINGER_TIME: float = 3.0
## Effect on the Panther that tells every peer "the net reached him" (no params: it changes nothing itself).
const EFFECT_ID: StringName = &"netted"
const ROPE_RETRACT_SPEED: float = 1500.0

var range_px: float = 192.0
var speed: float = 700.0
## The net counts as arrived (and catches) when its center is this close to the Panther (px; 32 = 0.5 tile).
var contact_px: float = 32.0

var _origin: Vector2 = Vector2.ZERO
var _radius: float = RADIUS_START
var _spin: float = 0.0
## Cut state: where the net was cut, how the cut line runs, where the loose rope end is.
var _cut_center: Vector2 = Vector2.ZERO
var _cut_angle: float = 0.0
var _rope_end: Vector2 = Vector2.ZERO


func _begin(data: Dictionary) -> void:
	range_px = float(data.get("range", range_px))
	speed = float(data.get("speed", speed))
	contact_px = float(data.get("contact", contact_px))
	_origin = global_position
	head = _origin + dir * START_OFFSET
	rig.begin(self, dir)
	rig.prop = &"net"
	if clouseau.is_locally_controlled():
		var total: float = WINDUP_TIME + range_px / speed + HOLD_TIME + 0.4
		# He keeps walking at full speed while he throws (no slowdown); only his look stays along the throw.
		clouseau.set_facing_lock(dir, total)
	MatchState.effect_started.connect(_on_effect_started)
	_enter(Stage.WINDUP)


func _tick(delta: float) -> void:
	_spin += delta * 6.0
	match stage:
		Stage.WINDUP:
			var t: float = clampf(stage_time / WINDUP_TIME, 0.0, 1.0)
			rig.set_pose(lerpf(0.0, -1.0, smoothstep(0.0, 1.0, t)), lerpf(0.0, 16.0, t))
			head = _origin + dir * START_OFFSET
			if stage_time >= WINDUP_TIME:
				_enter(Stage.FLIGHT)
		Stage.FLIGHT:
			_fly(delta)
		Stage.HOLD:
			rig.set_pose(1.0, 2.0)
			if stage_time >= HOLD_TIME:
				_enter(Stage.RETURN)
		Stage.RETURN:
			_return(delta)
		Stage.CLOSING:
			_closing()
		Stage.CAUGHT:
			_caught()
		Stage.CUT:
			_cut_tick(delta)


func _fly(delta: float) -> void:
	var snap: float = smoothstep(0.0, 1.0, clampf(stage_time / SNAP_TIME, 0.0, 1.0))
	rig.set_pose(lerpf(-1.0, 1.0, snap), lerpf(16.0, 2.0, snap))
	var swept: Dictionary = _sweep(head, head + dir * speed * delta)
	head = swept["point"] as Vector2
	var flown: float = clampf((head - _origin).length() / range_px, 0.0, 1.0)
	_radius = lerpf(RADIUS_START, RADIUS_END, smoothstep(0.0, 1.0, flown))
	if MatchState.is_authority and _panther_hittable() and panther.global_position.distance_to(head) <= contact_px:
		# The net reached him: this effect starts CLOSING on every peer (see _on_effect_started).
		MatchState.request_effect(Roles.PANTHER, EFFECT_ID, CLOSE_TIME + 0.1, {})
		if stage == Stage.CLOSING or stage == Stage.CUT:
			return
	if bool(swept["blocked"]) or (head - _origin).length() >= range_px:
		_enter(Stage.HOLD)


func _return(delta: float) -> void:
	var hand: Vector2 = _hand()
	var to_hand: Vector2 = hand - head
	var step: float = RETURN_SPEED * delta
	_radius = lerpf(_radius, 6.0, 0.25)
	rig.set_pose(lerpf(rig.reach, 0.1, 0.18), lerpf(rig.lift, 4.0, 0.18))
	if to_hand.length() <= step + 10.0:
		_finish()
		return
	head += to_hand.normalized() * step


## The net closes around the Panther. A cut during this time saves him.
func _closing() -> void:
	var t: float = clampf(stage_time / CLOSE_TIME, 0.0, 1.0)
	_radius = lerpf(RADIUS_END, RADIUS_CLOSED, smoothstep(0.0, 1.0, t))
	# Clouseau hauls the net in while it closes.
	rig.set_pose(lerpf(1.0, -0.4, smoothstep(0.0, 1.0, t)), 4.0)
	if stage_time >= CLOSE_TIME:
		_enter(Stage.CAUGHT)
		# Everyone reports, only the authority counts it.
		MatchState.report_catch()


func _caught() -> void:
	_radius = RADIUS_CLOSED
	rig.set_pose(-0.4, 4.0)
	if stage_time >= LINGER_TIME:
		_finish()


func _on_effect_started(role: StringName, effect_id: StringName, _duration: float, _params: Dictionary) -> void:
	if role != Roles.PANTHER:
		return
	if effect_id == EFFECT_ID and stage < Stage.CLOSING:
		_enter(Stage.CLOSING)
		if panther != null:
			panther.get_visual().call("flash", 0.15)
		# Scissors pressed up to 0.5 s before the net arrived are still out (their effect runs 0.5 s).
		if MatchState.has_effect(Roles.PANTHER, ScissorsAbility.CUT_EFFECT):
			_cut()
	elif effect_id == ScissorsAbility.CUT_EFFECT and stage == Stage.CLOSING:
		# Scissors pressed up to 0.5 s after the net arrived.
		_cut()


## The Panther cut the net: it falls apart in two halves and the loose rope snaps back to Clouseau.
func _cut() -> void:
	_cut_center = _panther_body()
	_rope_end = _cut_center
	_cut_angle = dir.angle() + PI * 0.5 + 0.5
	_enter(Stage.CUT)
	if clouseau != null:
		clouseau.get_visual().call("flash", 0.15)


func _cut_tick(delta: float) -> void:
	# The cut rope end flies back to the hand, and the arm recoils.
	var hand: Vector2 = _hand()
	var to_hand: Vector2 = hand - _rope_end
	var step: float = ROPE_RETRACT_SPEED * delta
	if to_hand.length() > step:
		_rope_end += to_hand.normalized() * step
	else:
		_rope_end = hand
	var recoil: float = smoothstep(0.0, 1.0, clampf(stage_time / 0.15, 0.0, 1.0))
	rig.set_pose(lerpf(rig.reach, lerpf(1.0, -0.3, recoil), 0.4), lerpf(rig.lift, 6.0, 0.3))
	if stage_time >= CUT_TIME:
		_finish()


func _draw() -> void:
	if stage == Stage.WINDUP:
		return
	var hand: Vector2 = _hand()
	match stage:
		Stage.CLOSING, Stage.CAUGHT:
			var body: Vector2 = _panther_body()
			_draw_rope(hand, body, 4.0)
			_draw_net(body, _radius, 0.3, 1.0)
		Stage.CUT:
			_draw_cut()
		_:
			var center: Vector2 = head + Vector2(0.0, -AIR_HEIGHT)
			var sag: float = 14.0 if stage == Stage.FLIGHT else 6.0
			_draw_rope(hand, center, sag)
			_draw_net(center, _radius, _spin, 0.75)


## Two halves drift apart and drop, the rope end whips back, and a few sparks fly where the blades met.
func _draw_cut() -> void:
	var t: float = clampf(stage_time / CUT_TIME, 0.0, 1.0)
	var alpha: float = 1.0 - t * t
	var drift: Vector2 = Vector2.from_angle(_cut_angle + PI * 0.5)
	for side in 2:
		var sign_: float = 1.0 if side == 0 else -1.0
		var offset: Vector2 = drift * sign_ * stage_time * 70.0 + Vector2(0.0, stage_time * stage_time * 140.0)
		_draw_net_part(_cut_center + offset, RADIUS_END * 0.8, 0.3 + sign_ * stage_time * 2.0, 1.0, alpha,
				_cut_angle + (0.0 if side == 0 else PI), PI)
	if _rope_end.distance_to(_hand()) > 4.0:
		_draw_rope(_hand(), _rope_end, 10.0 * (1.0 - t))
	if stage_time < 0.2:
		var flash_alpha: float = 1.0 - stage_time / 0.2
		var center: Vector2 = to_local(_cut_center)
		for i in 6:
			var angle: float = TAU * float(i) / 6.0 + 0.3
			var from: Vector2 = center + Vector2.from_angle(angle) * 8.0
			var to: Vector2 = center + Vector2.from_angle(angle) * (16.0 + 22.0 * (1.0 - flash_alpha))
			draw_line(from, to, Color(1.0, 1.0, 1.0, flash_alpha), 3.0)
