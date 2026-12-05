class_name NetProjectile
extends ClouseauThrow
## The thrown net: wind-up, a net that opens in flight, then either it closes around the Panther (the
## Panther is caught and Clouseau wins) or it is hauled back by its rope.

enum Stage { WINDUP, FLIGHT, HOLD, RETURN, CAUGHT }

## Arm raised back before the throw (s).
const WINDUP_TIME: float = 0.16
## The arm snaps forward in this time at the start of the flight (s).
const SNAP_TIME: float = 0.09
## The net hangs at the end of its flight before it is hauled back (s).
const HOLD_TIME: float = 0.08
## The net closes around the Panther this long before the catch counts (s).
const CAUGHT_TIME: float = 0.45
const RADIUS_START: float = 10.0
## The net opens to this radius (px; 44 = 0.7 tile).
const RADIUS_END: float = 44.0
## Extra reach of the Panther's body (px).
const HIT_PAD: float = 12.0
## Where the net leaves the hand, in front of Clouseau (px).
const START_OFFSET: float = 30.0
const RETURN_SPEED: float = 900.0
## The object disappears this long after the catch (s).
const LINGER_TIME: float = 3.0
const EFFECT_ID: StringName = &"netted"

var range_px: float = 192.0
var speed: float = 700.0

var _origin: Vector2 = Vector2.ZERO
var _radius: float = RADIUS_START
var _spin: float = 0.0
var _reported: bool = false


func _begin(data: Dictionary) -> void:
	range_px = float(data.get("range", range_px))
	speed = float(data.get("speed", speed))
	_origin = global_position
	head = _origin + dir * START_OFFSET
	rig.begin(self, dir)
	rig.prop = &"net"
	if clouseau.is_locally_controlled():
		var total: float = WINDUP_TIME + range_px / speed + HOLD_TIME + 0.4
		clouseau.set_facing_lock(dir, total)
		clouseau.add_speed_modifier(&"throw", 0.4, total)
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
		Stage.CAUGHT:
			_caught()


func _fly(delta: float) -> void:
	var snap: float = smoothstep(0.0, 1.0, clampf(stage_time / SNAP_TIME, 0.0, 1.0))
	rig.set_pose(lerpf(-1.0, 1.0, snap), lerpf(16.0, 2.0, snap))
	var swept: Dictionary = _sweep(head, head + dir * speed * delta)
	head = swept["point"] as Vector2
	var flown: float = clampf((head - _origin).length() / range_px, 0.0, 1.0)
	_radius = lerpf(RADIUS_START, RADIUS_END, smoothstep(0.0, 1.0, flown))
	if MatchState.is_authority and _panther_hittable() and panther.global_position.distance_to(head) <= _radius + HIT_PAD:
		# The effect starts CAUGHT on every peer (see _on_effect_started).
		MatchState.request_effect(Roles.PANTHER, EFFECT_ID, LINGER_TIME, {
			MatchTypes.PARAM_ROOTED: true, MatchTypes.PARAM_SILENCED: true,
		})
		if stage == Stage.CAUGHT:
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


func _caught() -> void:
	var t: float = clampf(stage_time / CAUGHT_TIME, 0.0, 1.0)
	_radius = lerpf(RADIUS_END, 24.0, smoothstep(0.0, 1.0, t))
	# Clouseau hauls the net in while it closes.
	rig.set_pose(lerpf(1.0, -0.4, smoothstep(0.0, 1.0, t)), 4.0)
	if stage_time >= CAUGHT_TIME and not _reported:
		_reported = true
		# Everyone reports, only the authority counts it.
		MatchState.report_catch()
	if stage_time >= LINGER_TIME:
		_finish()


func _on_effect_started(role: StringName, effect_id: StringName, _duration: float, _params: Dictionary) -> void:
	if role != Roles.PANTHER or effect_id != EFFECT_ID or stage == Stage.CAUGHT:
		return
	_enter(Stage.CAUGHT)
	if panther != null:
		panther.get_visual().call("flash", 0.25)


func _draw() -> void:
	if stage == Stage.WINDUP:
		return
	var hand: Vector2 = _hand()
	if stage == Stage.CAUGHT:
		var body: Vector2 = _panther_body()
		_draw_rope(hand, body, 4.0)
		_draw_net(body, _radius, 0.3, 1.0)
		return
	var center: Vector2 = head + Vector2(0.0, -AIR_HEIGHT)
	var sag: float = 14.0 if stage == Stage.FLIGHT else 6.0
	_draw_rope(hand, center, sag)
	_draw_net(center, _radius, _spin, 0.75)
