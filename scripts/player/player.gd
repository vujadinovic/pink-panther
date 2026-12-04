class_name Player
extends CharacterBody2D
## The pink thief. Owned by area A.
##
## Contract for other areas:
##  - The player node is in group "player" and on collision layer "player".
##  - The node origin is at the FEET (needed for Y-sorting).
##  - Hazards must check is_hittable() before emitting Events.player_hit.
##    That covers roll i-frames, the grace period after a hit, hiding and game over.
##  - Interactables: an Area2D on layer "interactables" or "hide_spots". The Area2D
##    itself, or its parent, implements interact(player: Player). E calls it on the
##    nearest one.
##  - is_hidden(): hiding in a spot OR blended into a painted wall. AI and cameras
##    must not see a hidden player (unless they saw them blend; that is area C's job).
##  - Paint (F): the nearest PaintableWall (group "paintable_walls") or camera
##    (group "cameras") in reach. A wall costs 1 paint the first time, then the
##    player blends in (emits player_blended; any movement input leaves). A camera
##    costs 1 paint and gets blind(camera_blind_time).
##  - Throw (Q): 1 paint, a PaintBall towards the mouse (if it moved lately) or
##    the facing direction. It makes noise and a puddle where it lands.

## Paint was needed but there is none (local; HUD hint and SFX).
signal paint_failed
## Paint was used: kind is &"wall", &"camera" or &"throw" (local; SFX).
signal paint_used(kind: StringName)

enum State { NORMAL, ROLLING, HIDDEN, DISABLED, BLENDED }

## Squared speed (px/s) above which the body wobbles while walking.
const WALK_WOBBLE_MIN_SPEED_SQ: float = 400.0

@export_group("Movement")
## Top walking speed (px/s). 380 = about 5.9 tiles per second.
@export var max_speed: float = 380.0
## How fast the player reaches max_speed (px/s²). High = snappy.
@export var acceleration: float = 5600.0
## How fast the player stops with no input (px/s²).
@export var friction: float = 6400.0

@export_group("Dodge Roll")
## Total roll time (s).
@export var roll_duration: float = 0.32
## Speed at the start of the roll (px/s). One roll covers about 3.3 tiles (213 px).
@export var roll_start_speed: float = 840.0
## Speed at the end of the roll (px/s). Speed eases from start to end.
@export var roll_end_speed: float = 320.0
## Invulnerable from this time into the roll (s)...
@export var roll_iframe_start: float = 0.0
## ...until this time into the roll (s).
@export var roll_iframe_end: float = 0.24
## Time after a roll ends before the next one can start (s).
@export var roll_cooldown: float = 0.3
## A roll pressed this early (s) before it is allowed still happens.
@export var roll_input_buffer: float = 0.12
## How high the blob hops during the roll (px, visual only; 20 = 0.3 tile).
@export var roll_hop_height: float = 20.0

@export_group("Paint")
## F reaches a paintable wall this far from its bottom edge (px). 72 = just over a tile.
@export var wall_paint_reach: float = 72.0
## F reaches a camera this far from its pillar center (px). 128 = 2 tiles.
@export var camera_paint_reach: float = 128.0
## A painted lens stays blind this long (s).
@export var camera_blind_time: float = 6.0
## How far a paint ball flies (px). 448 = 7 tiles.
@export var throw_range: float = 448.0
## Aim throws at the mouse if it moved in the last mouse_aim_timeout seconds.
@export var aim_with_mouse: bool = true
## Seconds the mouse aim stays active after the mouse last moved.
@export var mouse_aim_timeout: float = 2.0
## Time to sink into / come out of a wall (s).
@export var blend_time: float = 0.18
@export var paint_ball_scene: PackedScene = preload("res://scenes/paint/paint_ball.tscn")

@export_group("Hit")
## Invulnerability after being hit (s), so one laser does not hit every frame.
@export var hit_grace_time: float = 1.0
## Blinks per second during the grace period.
@export var hit_blink_rate: float = 8.0

@export_group("Squash & Stretch")
## Scale when the roll starts (x = along the roll direction).
@export var roll_takeoff_scale: Vector2 = Vector2(1.35, 0.7)
## Scale in the middle of the roll.
@export var roll_air_scale: Vector2 = Vector2(0.85, 1.2)
## Scale when landing.
@export var roll_land_scale: Vector2 = Vector2(1.25, 0.8)
## Body wobble while walking (0 = off).
@export var walk_wobble: float = 0.07
## Wobble cycles per second while walking.
@export var walk_wobble_speed: float = 2.2

var state: State = State.NORMAL
## Last non-zero move direction (normalized).
var facing: Vector2 = Vector2.DOWN

var _roll_dir: Vector2 = Vector2.ZERO
var _roll_time: float = 0.0
var _roll_cooldown_left: float = 0.0
var _roll_buffer_left: float = 0.0
var _hit_grace_left: float = 0.0
var _walk_phase: float = 0.0
var _hide_spot: Node2D = null
var _scale_tween: Tween
var _blend_tween: Tween
## Seconds since the mouse last moved (for throw aiming).
var _mouse_idle: float = INF

@onready var _visual: PlayerVisual = $Visual
@onready var _shadow: Node2D = $Shadow
@onready var _interact_area: Area2D = $InteractArea
@onready var _paint_hint: PaintHint = $PaintHint


func _ready() -> void:
	Events.player_hit.connect(_on_player_hit)
	Events.game_won.connect(_disable)
	Events.game_lost.connect(_on_game_lost)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse_idle = 0.0


func _physics_process(delta: float) -> void:
	_mouse_idle += delta
	_tick_timers(delta)
	if Input.is_action_just_pressed("dodge"):
		_roll_buffer_left = roll_input_buffer

	match state:
		State.NORMAL:
			_physics_normal(delta)
		State.ROLLING:
			_physics_roll(delta)
		State.HIDDEN:
			velocity = Vector2.ZERO
			if Input.is_action_just_pressed("interact"):
				unhide()
		State.BLENDED:
			velocity = Vector2.ZERO
			# Any movement input leaves the wall.
			if Input.get_vector("move_left", "move_right", "move_up", "move_down") != Vector2.ZERO:
				unblend()
		State.DISABLED:
			velocity = velocity.move_toward(Vector2.ZERO, friction * delta)

	move_and_slide()
	_update_visual(delta)


# --- Public API -------------------------------------------------------------

## True while the player cannot be hurt (roll i-frames or post-hit grace).
func is_invulnerable() -> bool:
	if _hit_grace_left > 0.0:
		return true
	return state == State.ROLLING \
		and _roll_time >= roll_iframe_start and _roll_time <= roll_iframe_end


## Hazards call this before emitting Events.player_hit.
func is_hittable() -> bool:
	return (state == State.NORMAL or state == State.ROLLING) and not is_invulnerable()


func is_rolling() -> bool:
	return state == State.ROLLING


func is_hiding() -> bool:
	return state == State.HIDDEN


## True while the player cannot be seen: in a hide spot or blended into a wall.
func is_hidden() -> bool:
	return state == State.HIDDEN or state == State.BLENDED


## True while blended into a painted wall.
func is_blended() -> bool:
	return state == State.BLENDED


## Blend into a wall: hidden, not hittable, cannot move. Any movement input
## calls unblend(). A PaintableWall gets is_occupied and places the player in
## front of it; any other Node2D just hides the player where they stand.
func blend_into(wall: Node2D) -> void:
	if state != State.NORMAL:
		return
	state = State.BLENDED
	_hide_spot = wall
	velocity = Vector2.ZERO
	if wall is PaintableWall:
		var paintable := wall as PaintableWall
		paintable.is_occupied = true
		global_position = paintable.get_blend_point()
		facing = Vector2.UP
	_shadow.visible = false
	# Sink into the wall: up against the face, flat, pink and see-through.
	_kill_blend_tween()
	_blend_tween = create_tween().set_parallel()
	_blend_tween.tween_property(_visual, "position:y", -14.0, blend_time).set_trans(Tween.TRANS_BACK)
	_blend_tween.tween_property(_visual, "scale", Vector2(1.15, 0.8), blend_time)
	_blend_tween.tween_property(_visual, "modulate", Color(1.0, 0.55, 0.8, 0.35), blend_time)
	Events.player_blended.emit()


## Step out of the wall.
func unblend() -> void:
	if state != State.BLENDED:
		return
	state = State.NORMAL
	if _hide_spot is PaintableWall:
		(_hide_spot as PaintableWall).is_occupied = false
	_hide_spot = null
	_shadow.visible = true
	_kill_blend_tween()
	_blend_tween = create_tween().set_parallel()
	_blend_tween.tween_property(_visual, "position:y", 0.0, blend_time * 0.6)
	_blend_tween.tween_property(_visual, "scale", Vector2.ONE, blend_time * 0.6).set_trans(Tween.TRANS_BACK)
	_blend_tween.tween_property(_visual, "modulate", Color.WHITE, blend_time * 0.6)
	Events.player_unblended.emit()


## The wall the player is blended into, or null.
func get_blend_wall() -> Node2D:
	return _hide_spot if state == State.BLENDED else null


## F: paint the nearest wall or camera in reach. Returns what happened:
## &"wall", &"camera", &"no_paint" or &"" (nothing in reach).
func paint_action() -> StringName:
	var target: Node2D = _find_paint_target()
	if target == null:
		return &""
	if target is PaintableWall:
		var wall := target as PaintableWall
		if not wall.is_painted:
			if not GameState.use_paint(1):
				_fail_paint()
				return &"no_paint"
			wall.paint()
			paint_used.emit(&"wall")
		blend_into(wall)
		return &"wall"
	# A camera: a lens that is already blind is not worth paint.
	if target.has_method("is_blind") and target.call("is_blind"):
		return &""
	if not GameState.use_paint(1):
		_fail_paint()
		return &"no_paint"
	target.call("blind", camera_blind_time)
	PaintSplash.spawn(target.get_parent(), target.global_position + Vector2(0.0, -64.0), 48.0)
	paint_used.emit(&"camera")
	return &"camera"


## Q: throw a paint ball. Returns the ball, or null without paint.
func throw_paint() -> PaintBall:
	if paint_ball_scene == null:
		return null
	if not GameState.use_paint(1):
		_fail_paint()
		return null
	var ball := paint_ball_scene.instantiate() as PaintBall
	ball.setup(global_position, get_aim_direction(), throw_range)
	get_parent().add_child(ball)
	paint_used.emit(&"throw")
	return ball


## Where a throw goes: the mouse if it moved lately, else the facing direction.
func get_aim_direction() -> Vector2:
	if aim_with_mouse and _mouse_idle <= mouse_aim_timeout and is_inside_tree():
		var to_mouse: Vector2 = get_global_mouse_position() - global_position
		if to_mouse.length() > 8.0:
			return to_mouse.normalized()
	return facing


## Use the nearest interactable in reach (bound to E).
func interact() -> void:
	var target: Node = _find_interactable()
	if target != null:
		target.call("interact", self)


## STUB (area A): called by a hide spot's interact(player).
## Makes the player invisible and untargetable until unhide().
func hide_in(spot: Node2D) -> void:
	if state != State.NORMAL:
		return
	state = State.HIDDEN
	_hide_spot = spot
	velocity = Vector2.ZERO
	_visual.visible = false
	_shadow.visible = false
	# TODO(A): snap into the spot, play an enter animation, remember the exit position.
	Events.player_hidden.emit(spot)


## STUB (area A): leave the current hide spot (E again while hidden).
func unhide() -> void:
	if state != State.HIDDEN:
		return
	state = State.NORMAL
	_hide_spot = null
	_visual.visible = true
	_shadow.visible = true
	# TODO(A): step out of the spot, exit animation.
	Events.player_unhidden.emit()


# --- States -----------------------------------------------------------------

func _physics_normal(delta: float) -> void:
	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if input_dir != Vector2.ZERO:
		facing = input_dir.normalized()
		velocity = velocity.move_toward(input_dir * max_speed, acceleration * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)

	if Input.is_action_just_pressed("interact"):
		interact()
	if Input.is_action_just_pressed("paint"):
		paint_action()
	if Input.is_action_just_pressed("throw"):
		throw_paint()
	if _roll_buffer_left > 0.0 and _roll_cooldown_left <= 0.0 and state == State.NORMAL:
		_start_roll(input_dir)


func _start_roll(input_dir: Vector2) -> void:
	_roll_dir = input_dir.normalized() if input_dir != Vector2.ZERO else facing
	facing = _roll_dir
	state = State.ROLLING
	_roll_time = 0.0
	_roll_buffer_left = 0.0
	velocity = _roll_dir * roll_start_speed

	_kill_scale_tween()
	_visual.scale = _oriented(roll_takeoff_scale)
	_scale_tween = create_tween()
	_scale_tween.tween_property(_visual, "scale", _oriented(roll_air_scale), roll_duration * 0.35) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_scale_tween.tween_property(_visual, "scale", Vector2.ONE, roll_duration * 0.65) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	Events.player_dodged.emit(_roll_dir)


func _physics_roll(delta: float) -> void:
	_roll_time += delta
	var t: float = clampf(_roll_time / roll_duration, 0.0, 1.0)
	# Keep most of the speed, then brake hard at the end.
	velocity = _roll_dir * lerpf(roll_start_speed, roll_end_speed, t * t)
	_visual.position.y = -sin(t * PI) * roll_hop_height
	if t >= 1.0:
		_end_roll()


func _end_roll() -> void:
	state = State.NORMAL
	_roll_cooldown_left = roll_cooldown
	_visual.position.y = 0.0
	velocity = _roll_dir * minf(roll_end_speed, max_speed)

	_kill_scale_tween()
	_visual.scale = _oriented(roll_land_scale)
	_scale_tween = create_tween()
	_scale_tween.tween_property(_visual, "scale", Vector2.ONE, 0.15) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _disable() -> void:
	if state == State.HIDDEN:
		unhide()
	elif state == State.BLENDED:
		unblend()
	state = State.DISABLED
	_visual.position.y = 0.0


# --- Helpers ----------------------------------------------------------------

func _tick_timers(delta: float) -> void:
	_roll_cooldown_left = maxf(_roll_cooldown_left - delta, 0.0)
	_roll_buffer_left = maxf(_roll_buffer_left - delta, 0.0)
	_hit_grace_left = maxf(_hit_grace_left - delta, 0.0)


func _update_visual(delta: float) -> void:
	_visual.look_dir = facing
	_visual.invulnerable = state == State.ROLLING and is_invulnerable()

	# Blink during the post-hit grace period (the blend look owns modulate).
	if state == State.BLENDED:
		pass
	elif _hit_grace_left > 0.0:
		var blink_on: bool = fmod(_hit_grace_left * hit_blink_rate, 1.0) < 0.5
		_visual.modulate.a = 0.35 if blink_on else 1.0
	else:
		_visual.modulate.a = 1.0

	# Gentle wobble while walking.
	# Above 20 px/s (a third of a tile per second).
	if state == State.NORMAL and velocity.length_squared() > WALK_WOBBLE_MIN_SPEED_SQ:
		_walk_phase = fmod(_walk_phase + delta * walk_wobble_speed * TAU, TAU)
		_visual.wobble = sin(_walk_phase) * walk_wobble
	else:
		_walk_phase = 0.0
		_visual.wobble = move_toward(_visual.wobble, 0.0, delta)


## Swap x/y of a squash scale when rolling mostly vertically,
## so the stretch always follows the roll direction.
func _oriented(roll_scale: Vector2) -> Vector2:
	if absf(_roll_dir.y) > absf(_roll_dir.x) + 0.01:
		return Vector2(roll_scale.y, roll_scale.x)
	return roll_scale


func _kill_blend_tween() -> void:
	if _blend_tween != null and _blend_tween.is_valid():
		_blend_tween.kill()


## The nearest paintable wall or camera in reach, or null.
func _find_paint_target() -> Node2D:
	var best: Node2D = null
	var best_distance: float = INF
	for node: Node in get_tree().get_nodes_in_group("paintable_walls"):
		var wall := node as PaintableWall
		if wall == null:
			continue
		var distance: float = wall.distance_to(global_position)
		if distance <= wall_paint_reach and distance < best_distance:
			best = wall
			best_distance = distance
	for node: Node in get_tree().get_nodes_in_group("cameras"):
		var camera := node as Node2D
		if camera == null or not camera.has_method("blind"):
			continue
		var distance: float = camera.global_position.distance_to(global_position)
		if distance <= camera_paint_reach and distance < best_distance:
			best = camera
			best_distance = distance
	return best


func _fail_paint() -> void:
	_paint_hint.show_no_paint()
	paint_failed.emit()


func _kill_scale_tween() -> void:
	if _scale_tween != null and _scale_tween.is_valid():
		_scale_tween.kill()


func _find_interactable() -> Node:
	var best: Node = null
	var best_distance: float = INF
	for area: Area2D in _interact_area.get_overlapping_areas():
		var candidate: Node = area
		if not candidate.has_method("interact"):
			candidate = area.get_parent()
		if candidate == null or not candidate.has_method("interact"):
			continue
		var distance: float = global_position.distance_squared_to(area.global_position)
		if distance < best_distance:
			best_distance = distance
			best = candidate
	return best


func _on_player_hit(_hit_position: Vector2, _source: Node) -> void:
	_hit_grace_left = hit_grace_time
	_visual.flash()


func _on_game_lost(_reason: StringName) -> void:
	_disable()
