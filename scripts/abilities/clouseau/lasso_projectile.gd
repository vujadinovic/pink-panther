class_name LassoProjectile
extends ClouseauThrow
## The thrown lasso: Clouseau swings a loop overhead and throws it. If the loop lands on the Panther it
## tightens and Clouseau hauls him in (like a charm): for `hold_time` the Panther walks toward Clouseau at
## `pull_mult` of his speed, ignoring his keys, and cannot use abilities; Clouseau stands still and pulls.
## The pull stops `stop_px` from Clouseau, so it does not walk him into a catch. A miss is hauled back.
## The pull is not a straight line: the walk direction swings smoothly to the sides of the rope along a random
## wave (two sines with a random size, speed and phase, new for every hit), so nobody knows where exactly the
## Panther ends up. The wave never turns him more than 90 degrees away, so he always comes closer.
##
## The cut (Panther's Scissors, slot I): T = the moment the loop lands on him. The rope is cut if the scissors
## were pressed up to `CUT_BEFORE` = 0.2 s before T or up to `CUT_GRACE` = 0.4 s after T (the net has its own,
## wider window). So that he can press them after T, the pull silences him (effect
## `SILENCE_EFFECT_ID`) only once that time is over.

enum Stage { WINDUP, FLIGHT, HOLD, RETURN, CUT }

## The loop spins overhead this long before the throw (s).
const WINDUP_TIME: float = 0.22
const RADIUS_START: float = 8.0
## The loop opens to this radius (px).
const RADIUS_END: float = 30.0
## Radius of the loop when it is tight around the Panther.
const RADIUS_TIGHT: float = 17.0
## Extra reach of the Panther's body (px).
const HIT_PAD: float = 16.0
## Extra reach to the sides of the throw (px, each side): the hit area is an ellipse wider than it is long.
const HIT_SIDE_PAD: float = 34.0
const START_OFFSET: float = 30.0
const RETURN_SPEED: float = 1200.0
const EFFECT_ID: StringName = &"lasso"
## Clouseau stands still (rooted) while he hauls the rope in.
const SELF_EFFECT_ID: StringName = &"lasso_pose"
## The pulled Panther cannot use abilities: this effect starts `CUT_GRACE` after the loop lands.
const SILENCE_EFFECT_ID: StringName = &"lasso_silence"
## A Scissors press up to this long after the loop landed still cuts the rope (s).
const CUT_GRACE: float = 0.4
## A Scissors press up to this long before the loop lands cuts the rope (s).
const CUT_BEFORE: float = 0.2
## The cut loop falls apart this long (s).
const CUT_TIME: float = 0.6
const ROPE_RETRACT_SPEED: float = 1500.0
## An effect is ended early by requesting it again for this long (s).
const END_NOW: float = 0.001
## The wave grows from straight to full size over this long after the hit (s), so the pull starts smoothly.
const WAVE_RAMP: float = 0.2
## Share of the slow main swing and the faster ripple on top of it in the wave.
const WAVE_MAIN_SHARE: float = 0.75
const WAVE_RIPPLE_HZ_MIN: float = 1.2
const WAVE_RIPPLE_HZ_MAX: float = 1.9
## The wave never turns the walk more than this far from the rope (degrees): he always comes closer.
const WAVE_MAX_DEG: float = 85.0

var range_px: float = 512.0
var speed: float = 1100.0
var hold_time: float = 1.2
## Speed of the pulled Panther as a part of his own (0.35 = 35%).
var pull_mult: float = 0.35
## The pull stops this close to Clouseau (px).
var stop_px: float = 96.0
## Size of the sideways wave: the largest angle between the walk and the rope (degrees), random in this range.
var wave_deg_min: float = 65.0
var wave_deg_max: float = 85.0
## Speed of the main swing (full swings per second), random in this range.
var wave_hz_min: float = 0.3
var wave_hz_max: float = 0.6

var _origin: Vector2 = Vector2.ZERO
var _radius: float = RADIUS_START
var _spin: float = 0.0
## The silence after `CUT_GRACE` was requested (authority).
var _silence_sent: bool = false
## Cut state: where the rope was cut and where its loose end is.
var _cut_center: Vector2 = Vector2.ZERO
var _rope_end: Vector2 = Vector2.ZERO
## This hit's wave (picked when the loop lands): angle size (radians), two frequencies (Hz) and phases.
var _wave_angle: float = 0.0
var _wave_hz: Vector2 = Vector2.ZERO
var _wave_phase: Vector2 = Vector2.ZERO
## Physics frame of the Panther's last Scissors press while the loop was on its way (-1 = none).
var _scissors_frame: int = -1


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
	wave_deg_min = float(data.get("wave_deg_min", wave_deg_min))
	wave_deg_max = float(data.get("wave_deg_max", wave_deg_max))
	wave_hz_min = float(data.get("wave_hz_min", wave_hz_min))
	wave_hz_max = float(data.get("wave_hz_max", wave_hz_max))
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
		Stage.CUT:
			_cut_tick(delta)


func _fly(delta: float) -> void:
	var snap: float = smoothstep(0.0, 1.0, clampf(stage_time / 0.1, 0.0, 1.0))
	rig.set_pose(lerpf(0.2, 1.0, snap), lerpf(26.0, 4.0, snap), 0.0)
	var swept: Dictionary = _sweep(head, head + dir * speed * delta)
	head = swept["point"] as Vector2
	var flown: float = clampf((head - _origin).length() / range_px, 0.0, 1.0)
	_radius = lerpf(RADIUS_START, RADIUS_END, smoothstep(0.0, 0.5, flown))
	if MatchState.is_authority and _panther_hittable() and _loop_hits(panther.global_position):
		MatchState.request_effect(Roles.PANTHER, EFFECT_ID, hold_time, {
			MatchTypes.PARAM_SPEED_MULT: pull_mult,
		})
		if stage != Stage.FLIGHT:
			return
	if bool(swept["blocked"]) or (head - _origin).length() >= range_px:
		_enter(Stage.RETURN)


## Is `point` inside the loop's hit area: an ellipse around the head, `HIT_SIDE_PAD` wider across the throw.
func _loop_hits(point: Vector2) -> bool:
	var offset: Vector2 = point - head
	var along: float = offset.dot(dir) / (_radius + HIT_PAD)
	var side: float = offset.cross(dir) / (_radius + HIT_PAD + HIT_SIDE_PAD)
	return along * along + side * side <= 1.0


func _hold(_delta: float) -> void:
	if panther == null:
		_enter(Stage.RETURN)
		return
	head = panther.global_position
	_radius = lerpf(_radius, RADIUS_TIGHT, 0.3)
	# The cut grace is over: now he cannot use abilities for the rest of the pull.
	if MatchState.is_authority and not _silence_sent and stage_time >= CUT_GRACE:
		_silence_sent = true
		var left: float = MatchState.get_effect_time_left(Roles.PANTHER, EFFECT_ID)
		if left > 0.0:
			MatchState.request_effect(Roles.PANTHER, SILENCE_EFFECT_ID, left, {MatchTypes.PARAM_SILENCED: true})
	# Hauling the rope in, hand over hand: the arm goes out and back.
	var haul: float = 0.5 + 0.5 * sin(stage_time * 14.0)
	rig.set_pose(lerpf(0.55, 0.0, haul), 4.0 + haul * 4.0, 0.0)
	var to_clouseau: Vector2 = clouseau.global_position - panther.global_position
	if clouseau.is_locally_controlled() and to_clouseau != Vector2.ZERO:
		clouseau.set_facing_lock(-to_clouseau, 0.1)
	if to_clouseau != Vector2.ZERO:
		rig.aim = (-to_clouseau).normalized()
	# The Panther's own peer walks him toward Clouseau along the wave (movement is owner-authoritative, so
	# only his peer needs the random wave; the others see the synced position).
	if panther.is_locally_controlled():
		var pull: Vector2 = Vector2.ZERO
		if to_clouseau.length() > stop_px:
			pull = to_clouseau.normalized().rotated(_wave_offset(stage_time))
		panther.set_move_override(pull)
	# Safety net: the effect is gone (for example the match ended) without the end signal reaching us.
	if stage_time > hold_time + 0.6:
		_release()


## Pick a new random wave for this hit.
func _roll_wave() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var deg: float = minf(rng.randf_range(wave_deg_min, wave_deg_max), WAVE_MAX_DEG)
	_wave_angle = deg_to_rad(deg) * (1.0 if rng.randf() < 0.5 else -1.0)
	_wave_hz = Vector2(rng.randf_range(wave_hz_min, wave_hz_max), rng.randf_range(WAVE_RIPPLE_HZ_MIN, WAVE_RIPPLE_HZ_MAX))
	_wave_phase = Vector2(rng.randf_range(0.0, TAU), rng.randf_range(0.0, TAU))


## Angle between the walk and the rope `time` s after the hit (radians): a smooth random wave.
func _wave_offset(time: float) -> float:
	var ramp: float = smoothstep(0.0, WAVE_RAMP, time)
	var main: float = sin(TAU * _wave_hz.x * time + _wave_phase.x)
	var ripple: float = sin(TAU * _wave_hz.y * time + _wave_phase.y)
	return _wave_angle * ramp * (WAVE_MAIN_SHARE * main + (1.0 - WAVE_MAIN_SHARE) * ripple)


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
	if role != Roles.PANTHER:
		return
	if effect_id == ScissorsAbility.CUT_EFFECT and stage == Stage.HOLD and stage_time <= CUT_GRACE:
		# Scissors pressed up to 0.4 s after the loop landed.
		_cut()
		return
	if effect_id == ScissorsAbility.CUT_EFFECT and stage <= Stage.FLIGHT:
		_scissors_frame = Engine.get_physics_frames()
		return
	if effect_id != EFFECT_ID or stage > Stage.FLIGHT:
		return
	if _scissors_frame >= 0 and MatchState.has_effect(Roles.PANTHER, ScissorsAbility.CUT_EFFECT) \
			and float(Engine.get_physics_frames() - _scissors_frame) / float(Engine.physics_ticks_per_second) <= CUT_BEFORE:
		# Scissors pressed up to 0.2 s before the loop landed (pressed earlier, they snip at nothing).
		_cut()
		return
	_roll_wave()
	_enter(Stage.HOLD)
	if panther != null:
		panther.get_visual().call("flash", 0.2)
	if clouseau.is_locally_controlled():
		MatchState.request_effect(Roles.CLOUSEAU, SELF_EFFECT_ID, duration + 0.1, {MatchTypes.PARAM_ROOTED: true})


## The Panther cut the rope: the pull ends, the loop falls off him and the loose end snaps back to Clouseau.
## Runs on every peer (the effects it reacts to are synced); each ends what it owns.
func _cut() -> void:
	_cut_center = _panther_body() if panther != null else head
	_rope_end = _cut_center
	_enter(Stage.CUT)
	if MatchState.is_authority:
		MatchState.request_effect(Roles.PANTHER, EFFECT_ID, END_NOW, {})
		if MatchState.has_effect(Roles.PANTHER, SILENCE_EFFECT_ID):
			MatchState.request_effect(Roles.PANTHER, SILENCE_EFFECT_ID, END_NOW, {})
	if panther != null and panther.is_locally_controlled():
		panther.clear_move_override()
	if clouseau.is_locally_controlled() and MatchState.has_effect(Roles.CLOUSEAU, SELF_EFFECT_ID):
		MatchState.request_effect(Roles.CLOUSEAU, SELF_EFFECT_ID, END_NOW, {})
	clouseau.get_visual().call("flash", 0.15)


func _cut_tick(delta: float) -> void:
	# The loose rope end flies back to the hand, and the arm recoils.
	var hand: Vector2 = _hand()
	var to_hand: Vector2 = hand - _rope_end
	var step: float = ROPE_RETRACT_SPEED * delta
	_rope_end = _rope_end + to_hand.normalized() * step if to_hand.length() > step else hand
	var recoil: float = smoothstep(0.0, 1.0, clampf(stage_time / 0.15, 0.0, 1.0))
	rig.set_pose(lerpf(rig.reach, lerpf(1.0, -0.3, recoil), 0.4), lerpf(rig.lift, 6.0, 0.3), 0.0)
	if stage_time >= CUT_TIME:
		_finish()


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
	if stage == Stage.CUT:
		_draw_cut(hand)
		return
	if stage == Stage.HOLD:
		var body: Vector2 = _panther_body()
		# A taut rope: almost no sag. The loop is a ring around his waist.
		_draw_rope(hand, body + Vector2(-_radius * 0.6, 0.0), 1.0)
		_draw_loop(body, _radius, 0.55)
		return
	var center: Vector2 = head + Vector2(0.0, -AIR_HEIGHT)
	_draw_rope(hand, center, 8.0 if stage == Stage.FLIGHT else 4.0)
	_draw_loop(center, _radius, 0.75)


## The cut loop: two halves of the ring slide apart and drop, the rope end whips back, sparks where the
## blades met.
func _draw_cut(hand: Vector2) -> void:
	var t: float = clampf(stage_time / CUT_TIME, 0.0, 1.0)
	var alpha: float = 1.0 - t * t
	var center: Vector2 = to_local(_cut_center)
	for side in 2:
		var sign_: float = 1.0 if side == 0 else -1.0
		var offset := Vector2(sign_ * stage_time * 60.0, stage_time * stage_time * 160.0)
		var points := PackedVector2Array()
		for i in 13:
			var angle: float = (0.0 if side == 0 else PI) - PI * 0.5 + PI * float(i) / 12.0
			points.append(center + offset + Vector2(cos(angle) * RADIUS_TIGHT * 1.3, sin(angle) * RADIUS_TIGHT * 0.7))
		draw_polyline(points, Color(OUTLINE, alpha), 5.5)
		draw_polyline(points, Color(ROPE_COLOR, alpha), 3.0)
	if _rope_end.distance_to(hand) > 4.0:
		_draw_rope(hand, _rope_end, 8.0 * (1.0 - t))
	if stage_time < 0.2:
		var flash_alpha: float = 1.0 - stage_time / 0.2
		for i in 6:
			var angle: float = TAU * float(i) / 6.0 + 0.3
			var from: Vector2 = center + Vector2.from_angle(angle) * 8.0
			var to: Vector2 = center + Vector2.from_angle(angle) * (16.0 + 22.0 * (1.0 - flash_alpha))
			draw_line(from, to, Color(1.0, 1.0, 1.0, flash_alpha), 3.0)
