@tool
class_name SecurityCamera
extends Node2D
## Security camera on a round pillar, with a vision cone that walls occlude
## (owned by area B). Follows the trap template (see laser_trap.gd):
##  - standalone scene, configured only via exports, no links to level nodes;
##  - damage goes through the HazardArea child. The camera only switches
##    HazardArea.active; HazardArea checks player.is_hittable() and emits
##    Events.player_hit, and GameState then emits Events.player_spotted;
##  - the camera circles the pillar, either all the way round or ping-pong.
##
## One detection: the player stays in the visible cone for reaction_time ->
## alarm +1 -> the camera ignores the player for detection_cooldown.
##
## The node origin is the CENTER of the pillar on the floor. The cone starts at
## the pillar's edge. Don't rotate or scale the node: use start_angle instead.
## Angles: 0 = right, 90 = down, 180 = left, 270 / -90 = up (clockwise on screen).

## Contract: in group "cameras"; blind(seconds) makes it see nothing for a while
## (a painted lens) and emits Events.camera_blinded(self).

## The camera started or stopped seeing the player (for SFX and level scripts).
signal sight_changed(is_seeing: bool)
## A detection was counted (the alarm just went up). For SFX and level scripts.
signal player_detected(player_position: Vector2)

enum Mode { FULL_ROTATION, PING_PONG }

const WORLD_MASK: int = 1
## The player's hitbox center, relative to the node origin at the feet.
const PLAYER_CENTER := Vector2(0.0, -12.0)
## The cone is a floor decal: this child sits far "north", so Y-sorting draws it
## before (under) every character, wall and prop of the same y-sorted parent.
const FLOOR_SORT_OFFSET: float = 16384.0
## Neighbouring rays whose lengths differ by more than this get refined (px).
const EDGE_THRESHOLD: float = 24.0
## The lens sits this far outside the pillar (px).
const LENS_GAP: float = 4.0
## The coarse "player is near" circle reaches this far past the cone (px).
const HAZARD_MARGIN: float = 32.0
const EDGE_ITERATIONS: int = 6

@export_group("Motion")
## FULL_ROTATION = like a clock hand. PING_PONG = back and forth.
@export var mode: Mode = Mode.FULL_ROTATION
## Degrees per second. Negative = counter-clockwise (FULL_ROTATION) or
## start by moving towards sweep_from (PING_PONG). 0 = static camera.
@export_range(-360.0, 360.0, 1.0, "suffix:deg/s") var rotation_speed: float = 40.0
## Where the camera looks when the level starts.
@export_range(-360.0, 360.0, 1.0, "suffix:deg") var start_angle: float = 0.0:
	set(value):
		start_angle = value
		_angle = value
		_refresh()
## PING_PONG only: first end of the sweep (must be smaller than sweep_to).
@export_range(-360.0, 360.0, 1.0, "suffix:deg") var sweep_from: float = 135.0:
	set(value):
		sweep_from = value
		_refresh()
## PING_PONG only: second end of the sweep.
@export_range(-360.0, 360.0, 1.0, "suffix:deg") var sweep_to: float = 225.0:
	set(value):
		sweep_to = value
		_refresh()
## PING_PONG only: rest at each end of the sweep.
@export_range(0.0, 5.0, 0.05, "suffix:s") var end_pause: float = 0.5
## Multiplies rotation_speed. Meant to be changed at runtime (alarm phases).
@export_range(0.0, 5.0, 0.05) var speed_multiplier: float = 1.0

@export_group("Vision")
## Full opening angle of the cone.
@export_range(5.0, 160.0, 1.0, "suffix:deg") var cone_angle: float = 60.0:
	set(value):
		cone_angle = value
		_refresh()
## How far the camera sees, measured from the pillar edge (px). 600 = ~9.4 tiles.
@export_range(64.0, 1920.0, 1.0, "suffix:px") var cone_range: float = 600.0:
	set(value):
		cone_range = value
		_update_hazard_shape()
		_refresh()
## Angle between two occlusion rays. Smaller = smoother, more rays per frame.
@export_range(0.5, 5.0, 0.1, "suffix:deg") var ray_step: float = 1.5

@export_group("Detection")
## The player must stay in view this long before the alarm goes up (fair warning).
@export_range(0.0, 2.0, 0.05, "suffix:s") var reaction_time: float = 0.3
## After a detection the camera cannot raise the alarm again for this long.
@export_range(0.0, 10.0, 0.1, "suffix:s") var detection_cooldown: float = 2.0
## Master switch. A disabled camera has no cone and cannot see.
## Events.cameras_disabled switches it off.
@export var enabled: bool = true:
	set(value):
		enabled = value
		if not value:
			_stop_seeing()
		_refresh()

@export_group("Pillar")
## Radius of the pillar (also its collision, on the world layer), in px.
@export_range(16.0, 128.0, 1.0, "suffix:px") var pillar_radius: float = 44.0:
	set(value):
		pillar_radius = value
		_update_pillar_shape()
		_update_hazard_shape()
		_refresh()
## Height of the pillar (visual only).
@export_range(32.0, 192.0, 1.0, "suffix:px") var pillar_height: float = 80.0:
	set(value):
		pillar_height = value
		_refresh()

@export_group("Look")
## Cone color while it does not see the player.
@export var idle_color: Color = Color(1.0, 0.86, 0.25, 0.24):
	set(value):
		idle_color = value
		_refresh()
## Cone color the moment it first sees the player.
@export var warning_color: Color = Color(1.0, 0.5, 0.1, 0.36)
## Cone color once the player is detected.
@export var alert_color: Color = Color(1.0, 0.12, 0.18, 0.45)
@export var pillar_color: Color = Color("6c6485"):
	set(value):
		pillar_color = value
		_refresh()
@export var camera_color: Color = Color("d7dbe6"):
	set(value):
		camera_color = value
		_refresh()

## True while the player is inside the visible cone (and not hidden).
var is_seeing: bool = false

var _angle: float = 0.0
var _sweep_direction: float = 1.0
var _pause_left: float = 0.0
var _sight_time: float = 0.0
var _cooldown_left: float = 0.0
var _clock: float = 0.0
var _blind_left: float = 0.0
## Cone outline in local coordinates: the eye first, then the ray end points.
var _cone_points := PackedVector2Array()

@onready var _cone: Node2D = $Cone
@onready var _pillar_shape: CollisionShape2D = $Pillar/CollisionShape2D
@onready var _hazard: HazardArea = $Hazard as HazardArea
@onready var _hazard_shape: CollisionShape2D = $Hazard/CollisionShape2D


func _ready() -> void:
	_angle = start_angle
	_sweep_direction = -1.0 if rotation_speed < 0.0 else 1.0
	if mode == Mode.PING_PONG:
		_angle = clampf(start_angle, sweep_from, sweep_to)
	_cone.position = Vector2(0.0, -FLOOR_SORT_OFFSET)
	_cone.draw.connect(_draw_cone)
	if Engine.is_editor_hint():
		_refresh()
		return
	# Each instance needs its own shape resources.
	_pillar_shape.shape = CircleShape2D.new()
	_hazard_shape.shape = CircleShape2D.new()
	_update_pillar_shape()
	_update_hazard_shape()
	_hazard.active = false
	_hazard.hit_player.connect(_on_hazard_hit_player)
	Events.cameras_disabled.connect(_on_cameras_disabled)
	if GameState.are_cameras_disabled:
		enabled = false


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_clock += delta
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	if not enabled:
		_hazard.active = false
		return
	if _blind_left > 0.0:
		_blind_left = maxf(_blind_left - delta, 0.0)
		_stop_seeing()
		_advance(delta)
		_refresh()
		return
	_advance(delta)
	_update_cone()
	_update_sight(delta)
	_refresh()


# --- Public API -------------------------------------------------------------

## Paint on the lens: the camera sees nothing for `seconds` (it keeps turning).
## TODO(B): a paint splat on the lens, a drip, a sound.
func blind(seconds: float) -> void:
	_blind_left = maxf(_blind_left, seconds)
	_stop_seeing()
	_refresh()
	Events.camera_blinded.emit(self)


## True while a painted lens keeps the camera blind.
func is_blind() -> bool:
	return _blind_left > 0.0

## Direction the camera looks right now, in degrees.
func get_view_angle() -> float:
	return _angle


## Point the camera somewhere right now (for level scripts and tests).
func set_view_angle(degrees: float) -> void:
	_angle = degrees
	_refresh()


## The view angle for each of the next `count` steps of `step` seconds, assuming
## speed_multiplier stays as it is (for tests and bots).
func predict_angles(count: int, step: float) -> PackedFloat32Array:
	var angles := PackedFloat32Array()
	var angle: float = _angle
	var direction: float = _sweep_direction
	var pause: float = _pause_left
	for i in count:
		angles.append(angle)
		var turn: float = absf(rotation_speed) * speed_multiplier * step
		if mode == Mode.FULL_ROTATION:
			angle = fposmod(angle + turn * signf(rotation_speed), 360.0)
		elif pause > 0.0:
			pause -= step * speed_multiplier
		else:
			angle += turn * direction
			if angle >= sweep_to or angle <= sweep_from:
				angle = clampf(angle, sweep_from, sweep_to)
				direction = -1.0 if angle >= sweep_to else 1.0
				pause = end_pause
	return angles


## Where the lens is on the floor, in global coordinates.
func get_eye_position() -> Vector2:
	return global_position + _eye_offset()


## True if world_point is inside the cone and no wall is in the way.
## Pure geometry: ignores enabled, hiding, i-frames and cooldown.
func can_see(world_point: Vector2) -> bool:
	var eye: Vector2 = get_eye_position()
	var to_point: Vector2 = world_point - eye
	var distance: float = to_point.length()
	if distance > cone_range:
		return false
	var off_axis: float = absf(angle_difference(deg_to_rad(_angle), to_point.angle()))
	if off_axis > deg_to_rad(cone_angle * 0.5):
		return false
	return get_world_2d().direct_space_state.intersect_ray(_sight_query(eye, world_point)).is_empty()


# --- Logic ------------------------------------------------------------------

func _advance(delta: float) -> void:
	var step: float = absf(rotation_speed) * speed_multiplier * delta
	if mode == Mode.FULL_ROTATION:
		_angle = fposmod(_angle + step * signf(rotation_speed), 360.0)
		return
	if _pause_left > 0.0:
		_pause_left -= delta * speed_multiplier
		return
	_angle += step * _sweep_direction
	if _angle >= sweep_to or _angle <= sweep_from:
		_angle = clampf(_angle, sweep_from, sweep_to)
		_sweep_direction = -1.0 if _angle >= sweep_to else 1.0
		_pause_left = end_pause


func _update_sight(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var seen: bool = false
	if player != null and not GameState.is_game_over and not _is_player_hiding(player):
		seen = can_see(player.global_position + PLAYER_CENTER)
	_sight_time = _sight_time + delta if seen else 0.0
	if seen != is_seeing:
		is_seeing = seen
		sight_changed.emit(seen)
	# HazardArea runs after this node in the same physics frame.
	_hazard.active = seen and _sight_time >= reaction_time and _cooldown_left <= 0.0


func _is_player_hiding(player: Node2D) -> bool:
	return player.has_method("is_hidden") and player.call("is_hidden")


func _stop_seeing() -> void:
	_sight_time = 0.0
	if _hazard != null:
		_hazard.active = false
	if is_seeing:
		is_seeing = false
		sight_changed.emit(false)


func _on_hazard_hit_player(player: Node2D) -> void:
	# Events.player_hit was already emitted by the HazardArea.
	_cooldown_left = detection_cooldown
	_hazard.active = false
	player_detected.emit(player.global_position)


func _on_cameras_disabled() -> void:
	enabled = false


# --- Cone geometry ----------------------------------------------------------

func _eye_offset() -> Vector2:
	return Vector2.from_angle(deg_to_rad(_angle)) * (pillar_radius + LENS_GAP)


func _update_cone() -> void:
	var eye: Vector2 = _eye_offset()
	var half: float = deg_to_rad(cone_angle * 0.5)
	var center: float = deg_to_rad(_angle)
	var steps: int = maxi(ceili(cone_angle / ray_step), 1)

	_cone_points = PackedVector2Array([eye])
	var previous_angle: float = center - half
	var previous_length: float = _ray_length(eye, previous_angle)
	_cone_points.append(eye + Vector2.from_angle(previous_angle) * previous_length)
	for i in range(1, steps + 1):
		var angle: float = center - half + 2.0 * half * float(i) / float(steps)
		var length: float = _ray_length(eye, angle)
		if absf(length - previous_length) > EDGE_THRESHOLD:
			_add_edge(eye, previous_angle, previous_length, angle, length)
		_cone_points.append(eye + Vector2.from_angle(angle) * length)
		previous_angle = angle
		previous_length = length


## Binary-search the wall corner between two rays, so shadow edges stay crisp.
func _add_edge(eye: Vector2, from: float, from_length: float, to: float, to_length: float) -> void:
	var low: float = from
	var high: float = to
	var low_length: float = from_length
	var high_length: float = to_length
	for i in EDGE_ITERATIONS:
		var mid: float = (low + high) * 0.5
		var mid_length: float = _ray_length(eye, mid)
		if absf(mid_length - low_length) < absf(mid_length - high_length):
			low = mid
			low_length = mid_length
		else:
			high = mid
			high_length = mid_length
	_cone_points.append(eye + Vector2.from_angle(low) * low_length)
	_cone_points.append(eye + Vector2.from_angle(high) * high_length)


## Length of the ray from the eye (local coords) at angle (radians), cut at walls.
func _ray_length(eye: Vector2, angle: float) -> float:
	var from: Vector2 = global_position + eye
	var to: Vector2 = from + Vector2.from_angle(angle) * cone_range
	var hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(_sight_query(from, to))
	if hit.is_empty():
		return cone_range
	return from.distance_to(hit["position"])


## A ray against walls. A lens that is inside a wall (a wall built against the
## pillar) sees nothing, instead of looking through that wall.
func _sight_query(from: Vector2, to: Vector2) -> PhysicsRayQueryParameters2D:
	var query := PhysicsRayQueryParameters2D.create(from, to, WORLD_MASK)
	query.hit_from_inside = true
	return query


## Editor preview: no physics there, so the cone is not clipped.
func _preview_points() -> PackedVector2Array:
	var eye: Vector2 = _eye_offset()
	var points := PackedVector2Array([eye])
	var half: float = deg_to_rad(cone_angle * 0.5)
	for i in 25:
		var angle: float = deg_to_rad(_angle) - half + 2.0 * half * float(i) / 24.0
		points.append(eye + Vector2.from_angle(angle) * cone_range)
	return points


func _update_pillar_shape() -> void:
	if not is_node_ready() or Engine.is_editor_hint():
		return
	var circle := _pillar_shape.shape as CircleShape2D
	if circle != null:
		circle.radius = pillar_radius


func _update_hazard_shape() -> void:
	if not is_node_ready() or Engine.is_editor_hint():
		return
	var circle := _hazard_shape.shape as CircleShape2D
	if circle != null:
		# Only a coarse "player is near" area; can_see() decides what counts.
		circle.radius = pillar_radius + cone_range + HAZARD_MARGIN


# --- Drawing ----------------------------------------------------------------

func _refresh() -> void:
	if not is_node_ready():
		return
	queue_redraw()
	_cone.queue_redraw()


func _current_cone_color() -> Color:
	if _cooldown_left > 0.0 and is_seeing:
		return alert_color
	if not is_seeing:
		return idle_color
	var ratio: float = 1.0 if reaction_time <= 0.0 else clampf(_sight_time / reaction_time, 0.0, 1.0)
	return alert_color if ratio >= 1.0 else warning_color.lerp(alert_color, ratio)


func _draw_cone() -> void:
	if not enabled or _blind_left > 0.0:
		return
	var points: PackedVector2Array = _preview_points() if Engine.is_editor_hint() else _cone_points
	if points.size() < 3:
		return
	var shift := Vector2(0.0, FLOOR_SORT_OFFSET)
	var shifted := PackedVector2Array()
	for point: Vector2 in points:
		shifted.append(point + shift)
	# A triangle fan from the eye: never fails to triangulate, unlike a polygon.
	var indices := PackedInt32Array()
	for i in range(1, shifted.size() - 1):
		indices.append_array(PackedInt32Array([0, i, i + 1]))
	var color: Color = _current_cone_color()
	RenderingServer.canvas_item_add_triangle_array(
		_cone.get_canvas_item(), indices, shifted, PackedColorArray([color]))
	shifted.append(shifted[0])
	_cone.draw_polyline(shifted, Color(color, minf(color.a * 2.5, 0.9)), 3.0)


func _draw() -> void:
	var direction: Vector2 = Vector2.from_angle(deg_to_rad(_angle))
	var behind: bool = direction.y < -0.25
	if mode == Mode.PING_PONG and Engine.is_editor_hint():
		for end: float in [sweep_from, sweep_to]:
			draw_line(Vector2.ZERO, Vector2.from_angle(deg_to_rad(end)) * 160.0, Color(1, 1, 1, 0.4), 3.0)
	if behind:
		_draw_camera_head(direction)
	_draw_pillar()
	if not behind:
		_draw_camera_head(direction)


func _draw_pillar() -> void:
	var radii := Vector2(pillar_radius, pillar_radius * 0.65)
	var top := Vector2(0.0, -pillar_height)
	# Floor footprint (this is the collision), then the lit front, then the cap.
	var outline: Color = pillar_color.darkened(0.7)
	var edge := Vector2(3.0, 3.0)
	draw_colored_polygon(DrawUtil.ellipse(Vector2(0.0, 8.0), radii + Vector2(12.0, 12.0), 28), Color(0, 0, 0, 0.35))
	draw_colored_polygon(DrawUtil.ellipse(Vector2.ZERO, Vector2(pillar_radius, pillar_radius), 28),
		pillar_color.darkened(0.45))
	# Outline of the column (base ellipse + body), then the column itself.
	draw_colored_polygon(DrawUtil.ellipse(Vector2.ZERO, radii + edge, 28), outline)
	draw_rect(Rect2(-radii.x - edge.x, -pillar_height, (radii.x + edge.x) * 2.0, pillar_height), outline)
	draw_rect(Rect2(-radii.x, -pillar_height, radii.x * 2.0, pillar_height), pillar_color)
	draw_colored_polygon(DrawUtil.ellipse(Vector2.ZERO, radii, 28), pillar_color)
	# Light from the left, shade on the right, a base band.
	draw_rect(Rect2(-radii.x + 8.0, -pillar_height, 12.0, pillar_height), pillar_color.lightened(0.18))
	draw_rect(Rect2(-radii.x + 12.0, -pillar_height, 3.0, pillar_height), pillar_color.lightened(0.32))
	draw_rect(Rect2(radii.x - 16.0, -pillar_height, 16.0, pillar_height), pillar_color.darkened(0.2))
	draw_rect(Rect2(-radii.x, -14.0, radii.x * 2.0, 6.0), pillar_color.darkened(0.3))
	# Cap.
	draw_colored_polygon(DrawUtil.ellipse(top, radii + edge, 28), outline)
	draw_colored_polygon(DrawUtil.ellipse(top, radii, 28), pillar_color.darkened(0.4))
	draw_colored_polygon(DrawUtil.ellipse(top, radii - Vector2(8.0, 8.0), 28), pillar_color.darkened(0.2))


func _draw_camera_head(direction: Vector2) -> void:
	var mount := Vector2(direction.x * pillar_radius, direction.y * pillar_radius * 0.65 - pillar_height + 16.0)
	var forward := Vector2(direction.x, direction.y * 0.65)
	# A thick line with a dark outline: stays visible from every angle.
	draw_line(mount - forward * 4.0, mount + forward * 36.0, Color("221c33"), 32.0)
	draw_line(mount, mount + forward * 32.0, camera_color, 24.0)
	draw_line(mount + Vector2(0.0, -6.0), mount + forward * 32.0 + Vector2(0.0, -6.0), camera_color.lightened(0.3), 6.0)
	draw_line(mount + Vector2(0.0, 7.0), mount + forward * 32.0 + Vector2(0.0, 7.0), camera_color.darkened(0.25), 6.0)
	draw_rect(Rect2(mount - Vector2(8.0, 8.0), Vector2(16.0, 16.0)), camera_color.darkened(0.3))
	var lens: Color = Color(0.25, 0.25, 0.3)
	if enabled:
		lens = Color(_current_cone_color(), 1.0)
		if _cooldown_left > 0.0 and fmod(_clock * 8.0, 2.0) < 1.0:
			lens = Color.WHITE
	var lens_center: Vector2 = mount + forward * 34.0
	draw_colored_polygon(DrawUtil.ellipse(lens_center, Vector2(9.0, 9.0), 14), Color("221c33"))
	draw_colored_polygon(DrawUtil.ellipse(lens_center, Vector2(6.0, 6.0), 14), lens)
	draw_rect(Rect2(lens_center + Vector2(-3.0, -3.0), Vector2(3.0, 3.0)), Color(1, 1, 1, 0.8))
