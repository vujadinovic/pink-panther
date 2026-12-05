class_name LureProjectile
extends ClouseauThrow
## The fake diamond (like Ahri's Charm): Clouseau takes it out of his pocket, waves it and sends a glint
## along the aim. If the glint hits the Panther he is charmed: hearts, slowed, and he walks toward Clouseau
## while Clouseau stands still and keeps waving. A miss is put back in the pocket.

enum Stage { POCKET, FLIGHT, CHARM, STOW }

## Taking the diamond out of the pocket (s).
const POCKET_TIME: float = 0.45
const STOW_TIME: float = 0.35
## Extra reach of the Panther's body (px).
const HIT_PAD: float = 18.0
const GLINT_RADIUS: float = 14.0
const START_OFFSET: float = 36.0
const EFFECT_ID: StringName = &"charm"
const SELF_EFFECT_ID: StringName = &"lure_pose"
const HEART_COLOR := Color("ff6fa5")
const HEART_LIGHT := Color("ffb3d0")

var range_px: float = 384.0
var speed: float = 650.0
var charm_time: float = 3.0
## Speed multiplier of the charmed Panther (0.2 = 20% of his speed).
var charm_slow: float = 0.2

var _origin: Vector2 = Vector2.ZERO
var _clock: float = 0.0
var _hearts: Array[Dictionary] = []
var _heart_timer: float = 0.0


func _init() -> void:
	super()
	# Before the characters move: the charmed Panther's walk direction is set for this frame.
	process_physics_priority = -10


func _begin(data: Dictionary) -> void:
	range_px = float(data.get("range", range_px))
	speed = float(data.get("speed", speed))
	charm_time = float(data.get("charm_time", charm_time))
	charm_slow = float(data.get("charm_slow", charm_slow))
	_origin = global_position
	head = _origin
	rig.begin(self, dir)
	if clouseau.is_locally_controlled():
		var total: float = POCKET_TIME + range_px / speed
		clouseau.set_facing_lock(dir, total)
		clouseau.add_speed_modifier(&"lure", 0.3, total)
	MatchState.effect_started.connect(_on_effect_started)
	MatchState.effect_ended.connect(_on_effect_ended)
	_enter(Stage.POCKET)


func _tick(delta: float) -> void:
	_clock += delta
	_update_hearts(delta)
	match stage:
		Stage.POCKET:
			_pocket()
		Stage.FLIGHT:
			_wave(1.0)
			_fly(delta)
		Stage.CHARM:
			_charm()
		Stage.STOW:
			_stow()


## Hand in the pocket, then up with the diamond (it grows out of the pocket).
func _pocket() -> void:
	var t: float = clampf(stage_time / POCKET_TIME, 0.0, 1.0)
	var rise: float = smoothstep(0.35, 1.0, t)
	rig.prop = &"diamond" if t > 0.3 else &""
	rig.prop_scale = lerpf(0.35, 1.0, smoothstep(0.3, 1.0, t))
	rig.set_pose(lerpf(-0.47, 0.6, rise), lerpf(-18.0, 26.0, rise), 0.0)
	head = _origin
	if stage_time >= POCKET_TIME:
		head = _origin + dir * START_OFFSET
		_enter(Stage.FLIGHT)


## The waving: the hand swings side to side while it holds the diamond up.
func _wave(strength: float) -> void:
	rig.prop = &"diamond"
	rig.prop_scale = 1.0
	rig.set_pose(0.6, 26.0 + sin(_clock * 6.0) * 2.0, sin(_clock * 9.0) * 9.0 * strength)


func _fly(delta: float) -> void:
	var swept: Dictionary = _sweep(head, head + dir * speed * delta)
	head = swept["point"] as Vector2
	if MatchState.is_authority and _panther_hittable() and panther.global_position.distance_to(head) <= GLINT_RADIUS + HIT_PAD:
		MatchState.request_effect(Roles.PANTHER, EFFECT_ID, charm_time, {
			MatchTypes.PARAM_SPEED_MULT: charm_slow, MatchTypes.PARAM_SILENCED: true,
		})
		if stage == Stage.CHARM:
			return
	if bool(swept["blocked"]) or (head - _origin).length() >= range_px:
		_enter(Stage.STOW)


func _charm() -> void:
	_wave(1.3)
	if panther == null:
		return
	var to_clouseau: Vector2 = clouseau.global_position - panther.global_position
	# The Panther's own peer walks him toward Clouseau (movement is owner-authoritative).
	if panther.is_locally_controlled():
		panther.set_move_override(to_clouseau.normalized() if to_clouseau.length() > 8.0 else Vector2.ZERO)
	# Clouseau stands still and keeps looking at his catch.
	if clouseau.is_locally_controlled():
		clouseau.set_facing_lock(-to_clouseau, 0.1)
	rig.aim = (-to_clouseau).normalized() if to_clouseau != Vector2.ZERO else rig.aim
	head = panther.global_position
	if stage_time > charm_time + 0.6:
		_enter(Stage.STOW)


func _stow() -> void:
	var t: float = clampf(stage_time / STOW_TIME, 0.0, 1.0)
	rig.prop_scale = lerpf(1.0, 0.3, t)
	rig.set_pose(lerpf(0.6, -0.47, smoothstep(0.0, 1.0, t)), lerpf(26.0, -18.0, smoothstep(0.0, 1.0, t)), 0.0)
	if t >= 0.8:
		rig.prop = &""
	if stage_time >= STOW_TIME and _hearts.is_empty():
		_finish()


func _on_effect_started(role: StringName, effect_id: StringName, duration: float, _params: Dictionary) -> void:
	if role != Roles.PANTHER or effect_id != EFFECT_ID or stage == Stage.CHARM:
		return
	_enter(Stage.CHARM)
	if panther != null:
		panther.get_visual().call("flash", 0.2)
	if clouseau.is_locally_controlled():
		# Clouseau stands still while he waves the diamond.
		MatchState.request_effect(Roles.CLOUSEAU, SELF_EFFECT_ID, duration + 0.1, {MatchTypes.PARAM_ROOTED: true})


func _on_effect_ended(role: StringName, effect_id: StringName) -> void:
	if role != Roles.PANTHER or effect_id != EFFECT_ID or stage != Stage.CHARM:
		return
	if panther != null and panther.is_locally_controlled():
		panther.clear_move_override()
	_enter(Stage.STOW)


func _exit_tree() -> void:
	super()
	if is_instance_valid(panther):
		panther.clear_move_override()


# ----- hearts -----

func _update_hearts(delta: float) -> void:
	if stage == Stage.CHARM and panther != null:
		_heart_timer -= delta
		while _heart_timer <= 0.0:
			_heart_timer += 0.07
			_hearts.append({
				"pos": panther.global_position + Vector2(randf_range(-26.0, 26.0), randf_range(-70.0, -20.0)),
				"age": 0.0, "life": randf_range(0.8, 1.3), "size": randf_range(5.0, 9.0),
				"phase": randf() * TAU,
			})
	for i in range(_hearts.size() - 1, -1, -1):
		var heart: Dictionary = _hearts[i]
		heart["age"] = float(heart["age"]) + delta
		heart["pos"] = (heart["pos"] as Vector2) + Vector2(sin(float(heart["age"]) * 5.0 + float(heart["phase"])) * 14.0 * delta, -46.0 * delta)
		if float(heart["age"]) >= float(heart["life"]):
			_hearts.remove_at(i)


func _draw_heart(center: Vector2, size: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 24:
		var t: float = TAU * float(i) / 24.0
		var x: float = 16.0 * pow(sin(t), 3.0)
		var y: float = -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		points.append(to_local(center) + Vector2(x, y) * size / 16.0)
	var outline: PackedVector2Array = points.duplicate()
	outline.append(points[0])
	draw_colored_polygon(points, color)
	draw_polyline(outline, Color(OUTLINE, color.a), 1.6)
	draw_circle(to_local(center) + Vector2(-size * 0.4, -size * 0.35), size * 0.14, Color(1, 1, 1, color.a * 0.9))


func _draw() -> void:
	for heart: Dictionary in _hearts:
		var life_t: float = float(heart["age"]) / float(heart["life"])
		var fade: float = clampf((1.0 - life_t) * 2.0, 0.0, 1.0)
		_draw_heart(heart["pos"] as Vector2, float(heart["size"]), Color(HEART_COLOR, fade))
	if stage == Stage.CHARM and panther != null:
		# Three hearts circle around his head.
		var body: Vector2 = panther.global_position + Vector2(0.0, -66.0)
		for i in 3:
			var angle: float = _clock * 3.2 + TAU * float(i) / 3.0
			var at: Vector2 = body + Vector2(cos(angle) * 30.0, sin(angle) * 11.0)
			_draw_heart(at, 8.0, HEART_LIGHT if sin(angle) < 0.0 else HEART_COLOR)
	if stage == Stage.FLIGHT:
		_draw_glint(head + Vector2(0.0, -AIR_HEIGHT))
	elif stage == Stage.CHARM and panther != null:
		# A thin sparkling thread from the diamond to the Panther.
		var from: Vector2 = _hand() + Vector2(0.0, -14.0)
		var to: Vector2 = _panther_body()
		var local_from: Vector2 = to_local(from)
		var local_to: Vector2 = to_local(to)
		draw_line(local_from, local_to, Color(HEART_LIGHT, 0.35), 2.0)
		var spark: Vector2 = local_from.lerp(local_to, fmod(_clock * 1.6, 1.0))
		draw_circle(spark, 3.0, Color(1, 1, 1, 0.8))


## The flying glint: a 4-point star with a pink halo and a short tail of sparks.
func _draw_glint(center: Vector2) -> void:
	var local: Vector2 = to_local(center)
	var pulse: float = 1.0 + 0.25 * sin(_clock * 30.0)
	for i in 5:
		var back: Vector2 = local - dir * float(i) * 9.0
		draw_circle(back, (5.0 - float(i)) * pulse, Color(HEART_COLOR, 0.5 - float(i) * 0.09))
	draw_circle(local, 12.0 * pulse, Color(HEART_COLOR, 0.35))
	var arm: float = 14.0 * pulse
	for pass_index in 2:
		var color: Color = OUTLINE if pass_index == 0 else Color.WHITE
		var width: float = 5.0 if pass_index == 0 else 2.5
		draw_line(local + Vector2(-arm, 0.0), local + Vector2(arm, 0.0), color, width)
		draw_line(local + Vector2(0.0, -arm), local + Vector2(0.0, arm), color, width)
	draw_circle(local, 4.0, Color.WHITE)
