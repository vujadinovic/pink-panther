class_name LassoProjectile
extends ClouseauThrow
## The thrown lasso: Clouseau swings a loop overhead and throws it. If the loop lands on the Panther it
## tightens and Clouseau hauls him in (like a charm): for `hold_time` the Panther walks toward Clouseau at
## `pull_mult` of his speed, ignoring his keys, and cannot use abilities; Clouseau stands still and pulls.
## The pull stops `stop_px` from Clouseau, so it does not walk him into a catch. A miss is hauled back.

enum Stage { WINDUP, FLIGHT, HOLD, RETURN }

## The loop spins overhead this long before the throw (s).
const WINDUP_TIME: float = 0.22
const RADIUS_START: float = 8.0
## The loop opens to this radius (px).
const RADIUS_END: float = 30.0
## Radius of the loop when it is tight around the Panther.
const RADIUS_TIGHT: float = 17.0
## Extra reach of the Panther's body (px).
const HIT_PAD: float = 10.0
const START_OFFSET: float = 30.0
const RETURN_SPEED: float = 1200.0
const EFFECT_ID: StringName = &"lasso"
## Clouseau stands still (rooted) while he hauls the rope in.
const SELF_EFFECT_ID: StringName = &"lasso_pose"

var range_px: float = 512.0
var speed: float = 1100.0
var hold_time: float = 1.2
## Speed of the pulled Panther as a part of his own (0.35 = 35%).
var pull_mult: float = 0.35
## The pull stops this close to Clouseau (px).
var stop_px: float = 96.0

var _origin: Vector2 = Vector2.ZERO
var _radius: float = RADIUS_START
var _spin: float = 0.0


func _init() -> void:
	super()
	# Before the characters move: the pulled Panther's walk direction is set for this frame.
	process_physics_priority = -10


func _begin(data: Dictionary) -> void:
	range_px = float(data.get("range", range_px))
	speed = float(data.get("speed", speed))
	hold_time = float(data.get("hold_time", hold_time))
	pull_mult = float(data.get("pull_mult", pull_mult))
	stop_px = float(data.get("stop", stop_px))
	_origin = global_position
	head = _origin + dir * START_OFFSET
	rig.begin(self, dir)
	rig.prop = &"lasso"
	if clouseau.is_locally_controlled():
		clouseau.set_facing_lock(dir, WINDUP_TIME + range_px / speed + 0.2)
		clouseau.add_speed_modifier(&"throw", 0.6, WINDUP_TIME + 0.2)
	MatchState.effect_started.connect(_on_effect_started)
	MatchState.effect_ended.connect(_on_effect_ended)
	_enter(Stage.WINDUP)


func _tick(delta: float) -> void:
	_spin += delta * 14.0
	match stage:
		Stage.WINDUP:
			var t: float = clampf(stage_time / WINDUP_TIME, 0.0, 1.0)
			# The hand goes up and swings the coil in circles.
			rig.set_pose(lerpf(0.0, 0.2, t), lerpf(0.0, 26.0, smoothstep(0.0, 1.0, t)), sin(_spin) * 4.0)
			rig.prop_spin = _spin
			head = _origin + dir * START_OFFSET
			if stage_time >= WINDUP_TIME:
				rig.prop = &""
				_enter(Stage.FLIGHT)
		Stage.FLIGHT:
			_fly(delta)
		Stage.HOLD:
			_hold(delta)
		Stage.RETURN:
			_return(delta)


func _fly(delta: float) -> void:
	var snap: float = smoothstep(0.0, 1.0, clampf(stage_time / 0.1, 0.0, 1.0))
	rig.set_pose(lerpf(0.2, 1.0, snap), lerpf(26.0, 4.0, snap), 0.0)
	var swept: Dictionary = _sweep(head, head + dir * speed * delta)
	head = swept["point"] as Vector2
	var flown: float = clampf((head - _origin).length() / range_px, 0.0, 1.0)
	_radius = lerpf(RADIUS_START, RADIUS_END, smoothstep(0.0, 0.5, flown))
	if MatchState.is_authority and _panther_hittable() and panther.global_position.distance_to(head) <= _radius + HIT_PAD:
		MatchState.request_effect(Roles.PANTHER, EFFECT_ID, hold_time, {
			MatchTypes.PARAM_SPEED_MULT: pull_mult, MatchTypes.PARAM_SILENCED: true,
		})
		if stage == Stage.HOLD:
			return
	if bool(swept["blocked"]) or (head - _origin).length() >= range_px:
		_enter(Stage.RETURN)


func _hold(_delta: float) -> void:
	if panther == null:
		_enter(Stage.RETURN)
		return
	head = panther.global_position
	_radius = lerpf(_radius, RADIUS_TIGHT, 0.3)
	# Hauling the rope in, hand over hand: the arm goes out and back.
	var haul: float = 0.5 + 0.5 * sin(stage_time * 14.0)
	rig.set_pose(lerpf(0.55, 0.0, haul), 4.0 + haul * 4.0, 0.0)
	var to_clouseau: Vector2 = clouseau.global_position - panther.global_position
	if clouseau.is_locally_controlled() and to_clouseau != Vector2.ZERO:
		clouseau.set_facing_lock(-to_clouseau, 0.1)
	if to_clouseau != Vector2.ZERO:
		rig.aim = (-to_clouseau).normalized()
	# The Panther's own peer walks him toward Clouseau (movement is owner-authoritative).
	if panther.is_locally_controlled():
		panther.set_move_override(to_clouseau.normalized() if to_clouseau.length() > stop_px else Vector2.ZERO)
	# Safety net: the effect is gone (for example the match ended) without the end signal reaching us.
	if stage_time > hold_time + 0.6:
		_release()


func _release() -> void:
	if panther != null and panther.is_locally_controlled():
		panther.clear_move_override()
	_enter(Stage.RETURN)


func _return(delta: float) -> void:
	var hand: Vector2 = _hand()
	var to_hand: Vector2 = hand - head
	var step: float = RETURN_SPEED * delta
	_radius = lerpf(_radius, RADIUS_END * 0.6, 0.2)
	rig.set_pose(lerpf(rig.reach, 0.1, 0.15), lerpf(rig.lift, 4.0, 0.15), 0.0)
	if to_hand.length() <= step + 10.0:
		_finish()
		return
	head += to_hand.normalized() * step


func _on_effect_started(role: StringName, effect_id: StringName, duration: float, _params: Dictionary) -> void:
	if role != Roles.PANTHER or effect_id != EFFECT_ID or stage == Stage.HOLD:
		return
	_enter(Stage.HOLD)
	if panther != null:
		panther.get_visual().call("flash", 0.2)
	if clouseau.is_locally_controlled():
		MatchState.request_effect(Roles.CLOUSEAU, SELF_EFFECT_ID, duration + 0.1, {MatchTypes.PARAM_ROOTED: true})


func _on_effect_ended(role: StringName, effect_id: StringName) -> void:
	if role != Roles.PANTHER or effect_id != EFFECT_ID or stage != Stage.HOLD:
		return
	_release()


func _exit_tree() -> void:
	super()
	if is_instance_valid(panther):
		panther.clear_move_override()


func _draw() -> void:
	if stage == Stage.WINDUP:
		return
	var hand: Vector2 = _hand()
	if stage == Stage.HOLD:
		var body: Vector2 = _panther_body()
		# A taut rope: almost no sag. The loop is a ring around his waist.
		_draw_rope(hand, body + Vector2(-_radius * 0.6, 0.0), 1.0)
		_draw_loop(body, _radius, 0.55)
		return
	var center: Vector2 = head + Vector2(0.0, -AIR_HEIGHT)
	_draw_rope(hand, center, 8.0 if stage == Stage.FLIGHT else 4.0)
	_draw_loop(center, _radius, 0.75)
