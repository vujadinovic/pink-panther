class_name CatchAnimation
extends Node2D
## The Inspector catches the Pink Panther (match reason `caught`). About 3 s, then it stays on its last pose:
##
##   0.00  The Panther is startled ("!" over his head, he hops, white flash); the Inspector dives at him in a
##         tumbling roll and the screen shakes.
##   0.26  A cartoon fight cloud swallows both: fists, shoes, a flying hat, stars and a magnifying glass pop out
##         of it, "WHAM!".
##   1.50  CLICK: the handcuffs snap shut. The cloud blows away.
##   1.55  The Panther stands there cuffed and dizzy (stars circle his head, he sways), the Inspector holds the
##         chain and does two little victory hops.
##
## Visual only: the real characters keep their synced state, their Visual is hidden and CutsceneActor stand-ins
## play the poses. Every peer builds the same thing from the synced positions. Match starts it through
## EndCutscene when the match ends with `caught`.

## The dive at the Panther (s).
const LUNGE_TIME: float = 0.22
## The two actors vanish into the cloud / come out of it (s).
const HIDE_FROM: float = 0.26
const SHOW_AT: float = 1.55
## The handcuffs snap shut (s).
const CLICK_AT: float = 1.5
const CLOUD_START: float = 0.2
const CLOUD_FULL: float = 0.45
const CLOUD_BLOW: float = 1.5
const CLOUD_GONE: float = 1.95
## Radius of the full fight cloud (px).
const CLOUD_RADIUS: float = 56.0
## Where the Inspector stands next to the cuffed Panther (px).
const REST_DISTANCE: float = 40.0
## The middle of a character's body above his feet (px).
const BODY_HEIGHT: float = 30.0
const OUTLINE := Color("1b1020")
const CLOUD_LIGHT := Color("f4ecdc")
const CLOUD_SHADE := Color("c7b8a2")
const PINK := Color("ff4fa8")
const PINK_DARK := Color("b0276f")
const TAN := Color("c9a46a")
const BROWN := Color("9a6a36")
const GOLD := Color("ffe14d")
const STEEL := Color("dfe6ee")
const STEEL_DARK := Color("7d8aa0")
const FONT: Font = preload("res://assets/ui/fonts/silkscreen_bold.ttf")

## Seconds since the animation started.
var time: float = 0.0

var _panther: Character
var _clouseau: Character
var _panther_actor: CutsceneActor
var _clouseau_actor: CutsceneActor
## Clouseau's position relative to the Panther's feet when the catch happened, and where he stands after it.
var _start_offset: Vector2 = Vector2.ZERO
var _rest_offset: Vector2 = Vector2.ZERO
var _puffs: Array[Dictionary] = []
var _limbs: Array[Dictionary] = []
var _shook_click: bool = false


## Start the animation in the match (under the y-sorted World). Null when a character is missing.
static func play(match_node: Match) -> CatchAnimation:
	var panther: Character = match_node.get_character(Roles.PANTHER)
	var clouseau: Character = match_node.get_character(Roles.CLOUSEAU)
	if panther == null or clouseau == null:
		return null
	var animation := CatchAnimation.new()
	animation.name = "CatchAnimation"
	animation._panther = panther
	animation._clouseau = clouseau
	var world: Node = match_node.get_map().get_node("World")
	world.add_child(animation)
	return animation


func _ready() -> void:
	y_sort_enabled = true
	global_position = _panther.global_position
	var away: Vector2 = _clouseau.global_position - _panther.global_position
	_start_offset = away
	# He stands on the side he came from (or beside the Panther when they overlap).
	var side: Vector2 = away.normalized() if away.length() > 4.0 else Vector2(1.0, 0.35).normalized()
	_rest_offset = side * REST_DISTANCE
	_panther_actor = CutsceneActor.make(Roles.PANTHER)
	_clouseau_actor = CutsceneActor.make(Roles.CLOUSEAU)
	add_child(_panther_actor)
	add_child(_clouseau_actor)
	_clouseau_actor.position = _start_offset
	# This node draws the cloud, marks and cuffs above everything (z 3); the actors stay at the ground level (z 0).
	z_index = 3
	_panther_actor.z_index = -3
	_clouseau_actor.z_index = -3
	_hide_real(true)
	_build_cloud()
	_shake(12.0)


func _exit_tree() -> void:
	_hide_real(false)


func _process(delta: float) -> void:
	time += delta
	_update_actors()
	if not _shook_click and time >= CLICK_AT:
		_shook_click = true
		_shake(6.0)
	queue_redraw()


## Hide (or bring back) the real characters (sprite, shadow, diamond icon).
func _hide_real(do_hide: bool) -> void:
	CutsceneActor.set_real_hidden(_panther, do_hide)
	CutsceneActor.set_real_hidden(_clouseau, do_hide)


func _shake(amount: float) -> void:
	var camera: Camera2D = get_viewport().get_camera_2d()
	if camera != null and camera.has_method("shake"):
		camera.call("shake", amount)


# --- Actors ---------------------------------------------------------------------------------------------

func _update_actors() -> void:
	var in_cloud: bool = time >= HIDE_FROM and time < SHOW_AT
	_panther_actor.visible = not in_cloud
	_clouseau_actor.visible = not in_cloud
	if in_cloud:
		return
	if time < HIDE_FROM:
		_pose_dive()
	else:
		_pose_after()


## The Panther is startled, the Inspector dives at him in a tumbling roll.
func _pose_dive() -> void:
	var u: float = clampf(time / LUNGE_TIME, 0.0, 1.0)
	var eased: float = 1.0 - pow(1.0 - u, 2.0)
	var landing: Vector2 = _start_offset.normalized() * 8.0 if _start_offset.length() > 8.0 else Vector2.ZERO
	var from_clouseau: Vector2 = _start_offset.lerp(landing, eased)
	_clouseau_actor.position = from_clouseau
	_clouseau_actor.roll(CutsceneActor.dir_index(-_start_offset), int(u * 15.0))
	_clouseau_actor.set_pose(Vector2(0.0, -sin(u * PI) * 22.0))
	# The Panther looks at him, hops with fright and flashes.
	var fright: float = clampf(time / 0.2, 0.0, 1.0)
	_panther_actor.idle(CutsceneActor.dir_index(_start_offset))
	_panther_actor.set_pose(Vector2(0.0, -sin(fright * PI) * 14.0))
	_panther_actor.set_flash(clampf(1.0 - time / 0.16, 0.0, 1.0))
	_panther_actor.rotation = 0.0


## The cuffed Panther and the Inspector who holds the chain.
func _pose_after() -> void:
	var t: float = time - SHOW_AT
	var pop: float = 1.0 + 0.14 * sin(clampf(t / 0.28, 0.0, 1.0) * PI)
	var breath: bool = int(time * 2.0) % 3 == 2
	_panther_actor.set_flash(0.0)
	_panther_actor.idle(2, breath)
	_panther_actor.set_pose(Vector2.ZERO, pop)
	# He sways a little, dizzy.
	_panther_actor.rotation = sin(time * 2.2) * 0.05 * clampf(t / 0.4, 0.0, 1.0)
	_clouseau_actor.position = _rest_offset
	_clouseau_actor.idle(CutsceneActor.dir_index(-_rest_offset), breath)
	var hop: float = 0.0
	for k in 2:
		var hop_t: float = t - (0.5 + 0.45 * float(k))
		if hop_t > 0.0 and hop_t < 0.35:
			hop = sin(hop_t / 0.35 * PI) * 12.0
	_clouseau_actor.set_pose(Vector2(0.0, -hop), pop)


# --- The fight cloud --------------------------------------------------------------------------------------

func _build_cloud() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for i in 11:
		_puffs.append({
			"angle": TAU * float(i) / 11.0 + rng.randf_range(-0.2, 0.2),
			"dist": rng.randf_range(0.42, 0.72),
			"radius": rng.randf_range(0.36, 0.52),
			"spin": rng.randf_range(0.6, 1.4) * (1.0 if i % 2 == 0 else -1.0),
			"wobble": rng.randf_range(0.0, TAU),
		})
	for i in 15:
		_limbs.append({
			"start": 0.3 + float(i) * 0.075 + rng.randf_range(0.0, 0.03),
			"angle": rng.randf_range(0.0, TAU),
			"kind": i % 6,
			"length": rng.randf_range(0.9, 1.25),
		})


## 0 before the cloud, 1 at full size, back to 0 when it blows away; the second value is its alpha.
func _cloud_size() -> Vector2:
	if time < CLOUD_START or time >= CLOUD_GONE:
		return Vector2.ZERO
	if time < CLOUD_FULL:
		var u: float = (time - CLOUD_START) / (CLOUD_FULL - CLOUD_START)
		return Vector2(1.0 - pow(1.0 - u, 3.0), 1.0)
	if time < CLOUD_BLOW:
		return Vector2(1.0 + 0.04 * sin(time * 24.0), 1.0)
	# Blowing away: the puffs spread out and shrink (the second value stays 1: alpha would show the overlap).
	var v: float = (time - CLOUD_BLOW) / (CLOUD_GONE - CLOUD_BLOW)
	return Vector2(1.0 + 0.5 * v, 1.0 - v)


func _draw() -> void:
	var center := Vector2(0.0, -BODY_HEIGHT)
	_draw_alert()
	var size: Vector2 = _cloud_size()
	if size.x > 0.02 and size.y > 0.05:
		_draw_cloud(center + _start_offset * 0.1, CLOUD_RADIUS * size.x, size.y)
	if time >= CLICK_AT:
		_draw_cuffs()
	_draw_words(center)
	if time >= SHOW_AT + 0.2:
		_draw_dizzy_stars()


func _draw_cloud(center: Vector2, radius: float, shrink: float) -> void:
	var alpha: float = 1.0
	var points: Array[Vector2] = []
	var radii: Array[float] = []
	for puff: Dictionary in _puffs:
		var angle: float = float(puff["angle"]) + time * 4.0 * float(puff["spin"])
		var wobble: float = 1.0 + 0.08 * sin(time * 17.0 + float(puff["wobble"]))
		points.append(center + Vector2.from_angle(angle) * radius * float(puff["dist"]))
		radii.append(radius * float(puff["radius"]) * wobble * shrink)
	# A big puff in the middle so there is never a hole.
	points.append(center)
	radii.append(radius * 0.55 * shrink)
	var out_color := Color(OUTLINE, alpha)
	for i in points.size():
		draw_circle(points[i], radii[i] + 3.0, out_color)
	for i in points.size():
		draw_circle(points[i], radii[i], Color(CLOUD_SHADE, alpha))
		draw_circle(points[i] + Vector2(-2.0, -3.0), radii[i] - 3.5, Color(CLOUD_LIGHT, alpha))
	for i in points.size():
		draw_circle(points[i] + Vector2(-radii[i] * 0.34, -radii[i] * 0.4), maxf(radii[i] * 0.16, 1.5), Color(1.0, 1.0, 1.0, alpha * 0.9))
	if shrink > 0.95:
		_draw_limbs(center, radius)
		_draw_speed_ticks(center, radius)


## Little white strokes flickering around the cloud's edge: the scuffle.
func _draw_speed_ticks(center: Vector2, radius: float) -> void:
	for i in 10:
		var phase: float = fmod(time * 9.0 + float(i) * 0.37, 1.0)
		if phase > 0.55:
			continue
		var angle: float = float(i) * TAU / 10.0 + sin(float(i) * 3.1) * 0.3
		var dir: Vector2 = Vector2.from_angle(angle)
		var from: Vector2 = center + dir * (radius * 1.08 + phase * 8.0)
		draw_line(from, from + dir * 9.0, OUTLINE, 5.0)
		draw_line(from, from + dir * 9.0, Color.WHITE, 2.5)


func _draw_limbs(center: Vector2, radius: float) -> void:
	for limb: Dictionary in _limbs:
		var u: float = (time - float(limb["start"])) / 0.2
		if u <= 0.0 or u >= 1.0:
			continue
		var out: float = sin(u * PI)
		var angle: float = float(limb["angle"])
		var dir: Vector2 = Vector2.from_angle(angle)
		var base: Vector2 = center + dir * radius * 0.55
		var tip: Vector2 = center + dir * radius * (0.7 + 0.62 * out * float(limb["length"]))
		match int(limb["kind"]):
			0:
				_draw_fist(base, tip)
			1:
				_draw_shoe(base, tip, angle)
			2:
				_draw_star(tip, 9.0, time * 6.0, GOLD)
			3:
				_draw_hat(tip, time * 9.0)
			4:
				_draw_tail(base, tip, angle)
			_:
				_draw_lens(base, tip, angle)


func _draw_fist(base: Vector2, tip: Vector2) -> void:
	draw_line(base, tip, OUTLINE, 11.0)
	draw_line(base, tip, PINK, 7.0)
	draw_circle(tip, 8.5, OUTLINE)
	draw_circle(tip, 6.0, PINK)
	draw_circle(tip + Vector2(-2.0, -2.0), 2.0, Color("ff9bd0"))


func _draw_shoe(base: Vector2, tip: Vector2, angle: float) -> void:
	draw_line(base, tip, OUTLINE, 11.0)
	draw_line(base, tip, TAN, 7.0)
	draw_set_transform(tip, angle, Vector2(1.5, 1.0))
	draw_circle(Vector2.ZERO, 8.0, OUTLINE)
	draw_circle(Vector2.ZERO, 5.5, Color("6e3f22"))
	draw_circle(Vector2(-1.5, -1.5), 2.0, Color("a8683a"))
	draw_set_transform(Vector2.ZERO)


func _draw_hat(at: Vector2, spin: float) -> void:
	draw_set_transform(at, sin(spin) * 0.5, Vector2.ONE)
	draw_circle(Vector2(0.0, 3.0), 12.0, OUTLINE)
	draw_set_transform(at, sin(spin) * 0.5, Vector2(1.0, 0.45))
	draw_circle(Vector2(0.0, 7.0), 11.0, BROWN)
	draw_set_transform(at, sin(spin) * 0.5, Vector2.ONE)
	draw_circle(Vector2(0.0, -2.0), 8.0, OUTLINE)
	draw_circle(Vector2(0.0, -2.0), 6.0, Color("b98a4e"))
	draw_rect(Rect2(-6.0, 0.0, 12.0, 3.0), Color("2a1f2e"))
	draw_set_transform(Vector2.ZERO)


func _draw_tail(base: Vector2, tip: Vector2, angle: float) -> void:
	var side: Vector2 = Vector2.from_angle(angle + PI * 0.5)
	var points := PackedVector2Array()
	for i in 9:
		var f: float = float(i) / 8.0
		points.append(base.lerp(tip, f) + side * sin(f * TAU + time * 20.0) * 6.0)
	draw_polyline(points, OUTLINE, 9.0)
	draw_polyline(points, PINK, 5.0)
	draw_circle(points[8], 5.0, OUTLINE)
	draw_circle(points[8], 3.0, PINK_DARK)


func _draw_lens(base: Vector2, tip: Vector2, angle: float) -> void:
	var dir: Vector2 = Vector2.from_angle(angle)
	draw_line(base, tip, OUTLINE, 8.0)
	draw_line(base, tip, TAN, 4.0)
	var glass: Vector2 = tip + dir * 7.0
	draw_circle(glass, 10.0, OUTLINE)
	draw_circle(glass, 7.5, Color("9fd0ff"))
	draw_circle(glass + Vector2(-2.5, -2.5), 2.5, Color.WHITE)


func _draw_star(at: Vector2, size: float, spin: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 10:
		var r: float = size if i % 2 == 0 else size * 0.45
		var a: float = spin - PI * 0.5 + TAU * float(i) / 10.0
		points.append(at + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(points, color)
	var outline := points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, OUTLINE, 2.0)


# --- Marks, words, cuffs --------------------------------------------------------------------------------

## The "!" over the startled Panther's head.
func _draw_alert() -> void:
	if time >= 0.3:
		return
	var pop: float = clampf(time / 0.08, 0.0, 1.0)
	var fade: float = clampf((0.3 - time) / 0.08, 0.0, 1.0)
	var at := Vector2(0.0, -112.0 - sin(pop * PI) * 6.0)
	var color := Color("ff5a3c", fade)
	var outline := Color(OUTLINE, fade)
	var white := Color(1.0, 1.0, 1.0, fade)
	draw_rect(Rect2(at + Vector2(-9.0, -20.0), Vector2(18.0, 28.0)), outline)
	draw_circle(at + Vector2(0.0, 16.0), 9.0, outline)
	draw_rect(Rect2(at + Vector2(-6.0, -17.0), Vector2(12.0, 22.0)), white)
	draw_circle(at + Vector2(0.0, 16.0), 6.0, white)
	draw_rect(Rect2(at + Vector2(-4.0, -15.0), Vector2(8.0, 18.0)), color)
	draw_circle(at + Vector2(0.0, 16.0), 4.0, color)


## "WHAM!" over the fight, "CLICK!" when the cuffs close.
func _draw_words(center: Vector2) -> void:
	if time >= 0.3 and time < 1.0:
		_draw_word("WHAM!", center + Vector2(34.0, -62.0), (time - 0.3) / 0.7, GOLD, -0.2)
	if time >= CLICK_AT and time < CLICK_AT + 0.9:
		_draw_word("CLICK!", Vector2(-44.0, -78.0), (time - CLICK_AT) / 0.9, STEEL, -0.16)


## A pop-in comic word: it jumps up in size, settles, and fades at the end. `u` is 0..1 over its life.
func _draw_word(text: String, at: Vector2, u: float, color: Color, tilt: float) -> void:
	var pop: float = 0.5 + 0.9 * sin(clampf(u / 0.25, 0.0, 1.0) * PI * 0.5)
	if u > 0.25:
		pop = lerpf(1.4, 1.0, clampf((u - 0.25) / 0.2, 0.0, 1.0))
	var alpha: float = clampf((1.0 - u) / 0.25, 0.0, 1.0)
	var width: float = FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	draw_set_transform(at, tilt, Vector2(pop, pop))
	var origin := Vector2(-width * 0.5, 9.0)
	draw_string_outline(FONT, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 10, Color(OUTLINE, alpha))
	draw_string(FONT, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(color, alpha))
	draw_set_transform(Vector2.ZERO)


## Two steel rings on his wrists joined by a short chain, and the chain to the Inspector's hand.
func _draw_cuffs() -> void:
	var t: float = time - CLICK_AT
	var snap: float = 1.0 + 0.6 * clampf(1.0 - t / 0.12, 0.0, 1.0)
	var left := Vector2(-12.0, -27.0)
	var right := Vector2(12.0, -27.0)
	if time >= SHOW_AT:
		_draw_chain([left, Vector2(0.0, -21.0), right], 5.0)
		var hand: Vector2 = _rest_offset + Vector2(-signf(_rest_offset.x) * 11.0 if absf(_rest_offset.x) > 2.0 else 0.0, -33.0)
		_draw_chain([Vector2(0.0, -21.0), (Vector2(0.0, -21.0) + hand) * 0.5 + Vector2(0.0, 7.0), hand], 5.0)
	for ring: Vector2 in [left, right]:
		draw_arc(ring, 5.5 * snap, 0.0, TAU, 20, OUTLINE, 6.0)
		draw_arc(ring, 5.5 * snap, 0.0, TAU, 20, STEEL_DARK, 3.5)
		draw_arc(ring, 5.5 * snap, PI * 1.05, PI * 1.6, 8, Color.WHITE, 1.8)
	# A starburst where the cuffs click shut.
	if t < 0.28:
		var f: float = t / 0.28
		for i in 8:
			var dir: Vector2 = Vector2.from_angle(TAU * float(i) / 8.0 + 0.2)
			var from: Vector2 = Vector2(0.0, -27.0) + dir * (10.0 + 20.0 * f)
			draw_line(from, from + dir * (12.0 * (1.0 - f)), OUTLINE, 5.0)
			draw_line(from, from + dir * (12.0 * (1.0 - f)), Color.WHITE, 2.5)


## A short sagging chain through the points (a quadratic curve), drawn as linked rings.
func _draw_chain(path: Array, link_radius: float) -> void:
	var a: Vector2 = path[0]
	var b: Vector2 = path[1]
	var c: Vector2 = path[2]
	var length: float = a.distance_to(b) + b.distance_to(c)
	var links: int = maxi(int(length / (link_radius * 1.7)), 2)
	for i in links + 1:
		var f: float = float(i) / float(links)
		var p: Vector2 = a.lerp(b, f).lerp(b.lerp(c, f), f)
		draw_circle(p, link_radius * 0.75 + 1.8, OUTLINE)
	for i in links + 1:
		var f: float = float(i) / float(links)
		var p: Vector2 = a.lerp(b, f).lerp(b.lerp(c, f), f)
		draw_circle(p, link_radius * 0.75, STEEL if i % 2 == 0 else STEEL_DARK)


## Three stars circling over his head.
func _draw_dizzy_stars() -> void:
	var center := Vector2(0.0, -100.0)
	for i in 3:
		var angle: float = time * 3.4 + TAU * float(i) / 3.0
		var at: Vector2 = center + Vector2(cos(angle) * 30.0, sin(angle) * 9.0)
		var depth: float = 0.8 + 0.3 * sin(angle)
		_draw_star(at, 11.0 * depth, time * 2.0, GOLD)
