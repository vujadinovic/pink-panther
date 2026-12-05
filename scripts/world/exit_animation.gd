class_name ExitAnimation
extends Node2D
## The Pink Panther escapes with the diamond (match reason `escaped`): the exit mat is a secret passage in the
## floor. About 2.4 s:
##
##   0.00  The mat splits in the middle ("EX" | "IT") and its halves slide apart under the floor. Dust puffs out of
##         the seam. Under it: a stone shaft with steps and a warm light. The Panther steps to the rim.
##   0.55  He turns to the hole and crouches.
##   0.80  He curls into a ball (the roll frames), hops and tumbles in. He sinks behind the near edge of the hole
##         (the sprite is cut at that line, so he really goes down), shrinking and darkening on the way.
##   1.40  A glint of the diamond comes up out of the shaft.
##   1.60  The halves slide back, the hatch shuts with a thump.
##
## Visual only: the real Panther keeps his synced state, his Visual is hidden and a CutsceneActor plays the poses.
## The hatch is a floor decal under the exit's mat (so every player sees it where he can see the floor).
## Every peer builds the same thing from the synced positions. Match starts it through EndCutscene.

const WALK_TIME: float = 0.45
const OPEN_TIME: float = 0.5
const CROUCH_AT: float = 0.55
const JUMP_AT: float = 0.8
const JUMP_TIME: float = 0.6
## Share of the jump that is the arc over the hole; the rest is the fall into it.
const ARC_SHARE: float = 0.55
const GONE_AT: float = JUMP_AT + JUMP_TIME
const GLINT_AT: float = 1.4
const CLOSE_AT: float = 1.6
const CLOSE_TIME: float = 0.45
const FADE_TIME: float = 0.3
## Half the size of the hole (px) inside the mat's frame, and the line where he is cut (px below the center).
const HOLE_HALF: float = 52.0
const CLIP_Y: float = 38.0
## How far down he falls until the whole sprite is below the cut line (px).
const FALL_DEPTH: float = 150.0
const OUTLINE := Color("1b1020")
const MAT_GREEN := Color("2f8f52")
const MAT_GREEN_LIGHT := Color("5fd387")
const MAT_GREEN_DARK := Color("1d5a35")
const FONT: Font = preload("res://assets/ui/fonts/silkscreen_bold.ttf")

var time: float = 0.0

var _panther: Character
var _exit: ExitZone
var _actor: CutsceneActor
var _hatch: Node2D
## The center of the mat (global) and the half size of its inner frame (px).
var _center: Vector2 = Vector2.ZERO
var _half: Vector2 = Vector2(60.0, 60.0)
## Where he stands when the animation starts, and the rim he jumps from (both relative to the center).
var _start: Vector2 = Vector2.ZERO
var _rim: Vector2 = Vector2.ZERO
var _shook_land: bool = false
var _shook_close: bool = false


## Start the animation in the match. Null when the Panther or an exit is missing.
static func play(match_node: Match) -> ExitAnimation:
	var panther: Character = match_node.get_character(Roles.PANTHER)
	if panther == null:
		return null
	var exit: ExitZone = _find_exit(match_node.get_map(), panther.global_position)
	if exit == null:
		return null
	var animation := ExitAnimation.new()
	animation.name = "ExitAnimation"
	animation._panther = panther
	animation._exit = exit
	match_node.get_map().get_node("World").add_child(animation)
	return animation


## The exit mat he stands on (the nearest one to his feet).
static func _find_exit(map: Map, feet: Vector2) -> ExitZone:
	var best: ExitZone = null
	var best_distance: float = INF
	for exit: ExitZone in map.get_exits():
		var rect: Rect2 = exit.get_rect()
		var center: Vector2 = exit.to_global(rect.get_center())
		var distance: float = center.distance_to(feet)
		if distance < best_distance:
			best_distance = distance
			best = exit
	return best


func _ready() -> void:
	y_sort_enabled = true
	var rect: Rect2 = _exit.get_rect()
	_center = _exit.to_global(rect.get_center())
	_half = rect.size * 0.5 - Vector2(4.0, 4.0)
	global_position = _center
	_start = _panther.global_position - _center
	# He jumps from where he stands, pushed out to the rim of the hole when he is near the middle.
	var outward: Vector2 = _start.normalized() if _start.length() > 4.0 else Vector2.DOWN
	_rim = outward * clampf(_start.length(), HOLE_HALF * 0.85, HOLE_HALF * 1.45)
	_actor = CutsceneActor.make(Roles.PANTHER)
	add_child(_actor)
	_actor.position = _start
	# The hatch is a floor decal, above the exit mats and under everything that stands.
	_hatch = HatchView.new()
	_hatch.name = "ExitHatch"
	(_hatch as HatchView).anim = self
	_hatch.global_position = _center
	_exit.get_parent().get_parent().add_child(_hatch)  # Exits' parent = FloorDecals
	# The glint and the gem come up above everything.
	# This node draws the diamond and the glint above everything (z 3); the actor stays at the ground level.
	z_index = 3
	_actor.z_index = -3
	CutsceneActor.set_real_hidden(_panther, true)
	_update_actor()


func _exit_tree() -> void:
	CutsceneActor.set_real_hidden(_panther, false)
	if is_instance_valid(_hatch):
		_hatch.queue_free()


func _process(delta: float) -> void:
	time += delta
	_update_actor()
	if not _shook_land and time >= JUMP_AT + JUMP_TIME * ARC_SHARE:
		_shook_land = true
		_shake(4.0)
	if not _shook_close and time >= CLOSE_AT + CLOSE_TIME:
		_shook_close = true
		_shake(5.0)
	_hatch.queue_redraw()
	queue_redraw()


func _shake(amount: float) -> void:
	var camera: Camera2D = get_viewport().get_camera_2d()
	if camera != null and camera.has_method("shake"):
		camera.call("shake", amount)


# --- The Panther -----------------------------------------------------------------------------------------

## How open the hatch is, 0..1 (0 = shut as a mat).
func get_open() -> float:
	if time < CLOSE_AT:
		return _smooth(clampf(time / OPEN_TIME, 0.0, 1.0))
	return 1.0 - _smooth(clampf((time - CLOSE_AT) / CLOSE_TIME, 0.0, 1.0))


static func _smooth(u: float) -> float:
	return u * u * (3.0 - 2.0 * u)


## The gem over his head: where it is now (relative to the center), or INF when he is gone.
var _gem_at: Vector2 = Vector2(INF, INF)


func _update_actor() -> void:
	_gem_at = Vector2(INF, INF)
	if time >= GONE_AT:
		_actor.visible = false
		return
	if time < CROUCH_AT:
		_pose_walk()
	elif time < JUMP_AT:
		_pose_crouch()
	else:
		_pose_jump()


## He walks to the rim of the hole.
func _pose_walk() -> void:
	var u: float = clampf(time / WALK_TIME, 0.0, 1.0)
	var at: Vector2 = _start.lerp(_rim, _smooth(u))
	_actor.position = at
	var travel: Vector2 = _rim - _start
	if travel.length() > 6.0 and u < 1.0:
		_actor.walk(CutsceneActor.dir_index(travel), int(time * 14.0))
	else:
		_actor.idle(CutsceneActor.dir_index(-_rim))
	_actor.set_pose()
	_gem_at = at + Vector2(0.0, -112.0)


## He turns to the hole and crouches to jump.
func _pose_crouch() -> void:
	var u: float = clampf((time - CROUCH_AT) / (JUMP_AT - CROUCH_AT), 0.0, 1.0)
	_actor.position = _rim
	_actor.idle(CutsceneActor.dir_index(-_rim))
	_actor.set_pose(Vector2(0.0, sin(u * PI) * 6.0), 1.0 - 0.06 * sin(u * PI))
	_gem_at = _rim + Vector2(0.0, -112.0 + sin(u * PI) * 6.0)


## A curled-up hop over the rim, then the fall into the shaft.
func _pose_jump() -> void:
	var u: float = clampf((time - JUMP_AT) / JUMP_TIME, 0.0, 1.0)
	var spin_frame: int = int(u * 31.0) % 16
	_actor.roll(CutsceneActor.dir_index(-_rim), spin_frame)
	var arc_u: float = clampf(u / ARC_SHARE, 0.0, 1.0)
	var fall_u: float = clampf((u - ARC_SHARE) / (1.0 - ARC_SHARE), 0.0, 1.0)
	# Over the hole in a hop, then straight down.
	_actor.position = _rim.lerp(Vector2.ZERO, _smooth(arc_u))
	var lift: float = sin(arc_u * PI) * 44.0 * (1.0 - fall_u)
	var sink: float = fall_u * fall_u * FALL_DEPTH
	var shrink: float = lerpf(1.0, 0.7, fall_u)
	# Cut at the hole's near edge: the clip line is in the actor's space (the actor stands at the center).
	_actor.set_pose(Vector2(0.0, sink - lift), shrink, CLIP_Y - _actor.position.y)
	_actor.set_brightness(lerpf(1.0, 0.2, fall_u))
	_actor.shadow_alpha = clampf(1.0 - fall_u * 2.0, 0.0, 1.0)
	# Curled up he holds the diamond in his arms: it rides in the middle of the ball.
	_gem_at = _actor.position + Vector2(0.0, -34.0 * shrink + sink - lift)
	if _gem_at.y > CLIP_Y - 8.0 and fall_u > 0.0:
		_gem_at = Vector2(INF, INF)


# --- Above everything: the diamond and the glint -----------------------------------------------------------

func _draw() -> void:
	# The diamond he carries, over his head until it goes down the hole with him.
	if _gem_at.x != INF:
		_draw_gem(_gem_at, 1.0)
	# The glint that comes up out of the shaft when he is gone.
	var u: float = (time - GLINT_AT) / 0.55
	if u > 0.0 and u < 1.0:
		var rise: float = Vector2(0.0, -6.0 - 30.0 * (1.0 - pow(1.0 - u, 2.0))).y
		var at := Vector2(0.0, rise)
		var size: float = (14.0 + 8.0 * sin(u * PI)) * (1.0 - u * 0.4)
		var color := Color(1.0, 1.0, 1.0, 1.0 - u)
		draw_line(at + Vector2(-size, 0.0), at + Vector2(size, 0.0), Color(OUTLINE, 1.0 - u), 6.0)
		draw_line(at + Vector2(0.0, -size), at + Vector2(0.0, size), Color(OUTLINE, 1.0 - u), 6.0)
		draw_line(at + Vector2(-size, 0.0), at + Vector2(size, 0.0), color, 3.0)
		draw_line(at + Vector2(0.0, -size), at + Vector2(0.0, size), color, 3.0)
		draw_circle(at, 4.0, Color("7fe8ff", 1.0 - u))


func _draw_gem(center: Vector2, scale_value: float) -> void:
	var points := PackedVector2Array([
		center + Vector2(-6.0, -9.0) * scale_value, center + Vector2(6.0, -9.0) * scale_value,
		center + Vector2(10.0, -3.0) * scale_value, center + Vector2(0.0, 9.0) * scale_value,
		center + Vector2(-10.0, -3.0) * scale_value,
	])
	draw_colored_polygon(points, Color("7fe8ff"))
	var outline := points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, OUTLINE, 2.0)


## The hatch: a floor decal drawn under everything that stands (a separate node so it can sit under the exit mats'
## siblings in FloorDecals).
class HatchView extends Node2D:
	var anim: ExitAnimation
	var time: float:
		get: return anim.time
	var _half: Vector2:
		get: return anim._half

	func _draw() -> void:
		var open: float = anim.get_open()
		var fade: float = clampf(time / 0.12, 0.0, 1.0)
		var end_fade: float = 1.0 - clampf((time - (CLOSE_AT + CLOSE_TIME)) / FADE_TIME, 0.0, 1.0)
		var alpha: float = fade * end_fade
		if alpha <= 0.0:
			return
		var hole := Rect2(-Vector2(HOLE_HALF, HOLE_HALF), Vector2(HOLE_HALF, HOLE_HALF) * 2.0)
		if open > 0.001:
			_draw_shaft(hole, open)
		_draw_panels(open, alpha)
		_draw_dust()


	## The inside of the hole: a stone shaft with steps going down toward a warm light.
	func _draw_shaft(hole: Rect2, open: float) -> void:
		draw_rect(hole.grow(3.0), OUTLINE)
		draw_rect(hole, Color("1a1220"))
		# The far wall (top): stone blocks.
		var wall := Rect2(hole.position, Vector2(hole.size.x, hole.size.y * 0.3))
		draw_rect(wall, Color("463c4c"))
		for i in 3:
			var y: float = wall.position.y + float(i) * wall.size.y / 3.0
			draw_line(Vector2(wall.position.x, y), Vector2(wall.end.x, y), Color("2b2431"), 2.0)
			var shift: float = 14.0 if i % 2 == 0 else 0.0
			var x: float = wall.position.x + shift
			while x < wall.end.x:
				draw_line(Vector2(x, y), Vector2(x, y + wall.size.y / 3.0), Color("2b2431"), 2.0)
				x += 28.0
		# Steps going down: bands that get darker, each with a lit top edge.
		var steps: int = 5
		var top: float = wall.end.y
		var step_h: float = (hole.end.y - top) / float(steps)
		for i in steps:
			var shade: float = 1.0 - float(i) / float(steps + 1)
			var y0: float = top + float(i) * step_h
			var inset: float = float(i) * 5.0
			var band := Rect2(hole.position.x + inset, y0, hole.size.x - inset * 2.0, step_h)
			draw_rect(band, Color(0.33, 0.28, 0.36).darkened(1.0 - shade).lerp(Color("2a2230"), 0.3))
			draw_rect(Rect2(band.position, Vector2(band.size.x, 3.0)), Color(0.6, 0.52, 0.55).darkened(float(i) * 0.12))
		# The warm light from below, brighter while he goes down.
		var glow: float = 0.45 + 0.35 * sin(time * 9.0) * 0.3
		if time >= GONE_AT - 0.2:
			glow += 0.3 * clampf(1.0 - (time - GONE_AT) / 0.5, 0.0, 1.0)
		var light := DrawUtil.ellipse(Vector2(0.0, HOLE_HALF * 0.55), Vector2(HOLE_HALF * 0.8, HOLE_HALF * 0.38), 20)
		draw_colored_polygon(light, Color(1.0, 0.78, 0.4, glow * 0.55 * open))
		var core := DrawUtil.ellipse(Vector2(0.0, HOLE_HALF * 0.62), Vector2(HOLE_HALF * 0.45, HOLE_HALF * 0.2), 16)
		draw_colored_polygon(core, Color(1.0, 0.92, 0.65, glow * 0.8 * open))
		# Brass edge of the opening.
		draw_rect(hole.grow(1.0), Color("c9ae6a", 0.9), false, 2.0)


	## The two halves of the mat. They slide apart and under the floor: only the part inside the mat's frame shows.
	func _draw_panels(open: float, alpha: float) -> void:
		var slide: float = HOLE_HALF * open
		for side: float in [-1.0, 1.0]:
			var inner: float = side * slide
			var outer: float = side * _half.x
			var x0: float = minf(inner, outer)
			var x1: float = maxf(inner, outer)
			if x1 - x0 < 0.5:
				continue
			var panel := Rect2(Vector2(x0, -_half.y), Vector2(x1 - x0, _half.y * 2.0))
			# The thickness of the slab, seen at its front edge (3/4 view).
			draw_rect(Rect2(panel.position + Vector2(0.0, panel.size.y), Vector2(panel.size.x, 5.0)), Color(MAT_GREEN_DARK, alpha))
			draw_rect(panel, Color(MAT_GREEN, alpha))
			draw_rect(Rect2(panel.position, Vector2(panel.size.x, 4.0)), Color(MAT_GREEN_LIGHT, alpha))
			draw_rect(panel, Color(OUTLINE, alpha), false, 3.0)
			# The seam edge, a darker line where the halves part.
			draw_line(Vector2(inner, -_half.y), Vector2(inner, _half.y), Color(MAT_GREEN_DARK, alpha), 3.0)
		# "EX | IT" while the halves are still close; it fades as they part.
		var text_alpha: float = clampf(1.0 - open * 3.0, 0.0, 1.0) * alpha
		if text_alpha > 0.0:
			var offset: float = slide
			_text_at("EX", Vector2(-_half.x * 0.5 - offset, 12.0), Color(1.0, 1.0, 1.0, text_alpha))
			_text_at("IT", Vector2(_half.x * 0.5 + offset, 12.0), Color(1.0, 1.0, 1.0, text_alpha))


	func _text_at(text: String, at: Vector2, color: Color) -> void:
		var width: float = FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
		var origin := at + Vector2(-width * 0.5, 0.0)
		draw_string_outline(FONT, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, 8, Color(OUTLINE, color.a))
		draw_string(FONT, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, color)


	## Dust that puffs out of the seam while the hatch opens, and when it shuts.
	func _draw_dust() -> void:
		for start: float in [0.05, CLOSE_AT + CLOSE_TIME - 0.1]:
			var u: float = (time - start) / 0.6
			if u <= 0.0 or u >= 1.0:
				continue
			for i in 6:
				var x: float = lerpf(-_half.x * 0.9, _half.x * 0.9, float(i) / 5.0)
				var rise: float = u * (18.0 + float(i % 3) * 7.0)
				var r: float = 5.0 + u * 9.0
				draw_circle(Vector2(x, _half.y - 4.0 - rise), r, Color(0.92, 0.88, 0.8, 0.5 * (1.0 - u)))



