@tool
class_name LaserTrap
extends Node2D
## Pulsing laser beam (owned by area B). THE TEMPLATE FOR ALL TRAPS:
##  - a standalone scene, dropped into any room, configured only via exports;
##  - damage goes through a HazardArea child (which checks player.is_hittable()
##    and emits Events.player_hit). The trap never touches GameState directly;
##  - visuals are drawn with simple shapes, previewed in the editor (@tool);
##  - no hard links to other nodes of the level.
##
## The node origin is where the first emitter stands ON THE FLOOR.
## Don't rotate or scale the node: use angle_degrees instead.
## The hitbox is a thin line on the floor; the beam is DRAWN beam_height px
## higher, which gives the 3/4 look.

## Emitted when the beam switches on or off (for SFX).
signal beam_changed(is_on: bool)

const WORLD_MASK: int = 1
const HIT_WIDTH: float = 2.0

@export_group("Shape")
## Beam length in px (before wall clipping).
@export_range(8.0, 1024.0, 1.0, "suffix:px") var length: float = 96.0:
	set(value):
		length = value
		_effective_length = value
		_update_hazard_shape()
		queue_redraw()
## Beam direction: 0 = right, 90 = down, -90 = up, 180 = left.
@export_range(-180.0, 180.0, 1.0, "suffix:deg") var angle_degrees: float = 0.0:
	set(value):
		angle_degrees = value
		_update_hazard_shape()
		queue_redraw()
## Shorten the beam where it hits a wall or closed door (world layer).
@export var stop_at_walls: bool = true
## How high above the floor the beam is drawn (px, visual only).
@export_range(0.0, 16.0, 0.5, "suffix:px") var beam_height: float = 8.0:
	set(value):
		beam_height = value
		queue_redraw()

@export_group("Timing")
## Seconds the beam stays on in each cycle. 0 = never on.
@export_range(0.0, 10.0, 0.05, "suffix:s") var on_time: float = 1.2
## Seconds the beam stays off in each cycle. 0 = always on.
@export_range(0.0, 10.0, 0.05, "suffix:s") var off_time: float = 1.2
## Shifts this laser's cycle. Same on/off times + different offsets = patterns.
@export_range(0.0, 10.0, 0.05, "suffix:s") var phase_offset: float = 0.0
## The beam flickers this many seconds before switching on (fair warning).
@export_range(0.0, 2.0, 0.05, "suffix:s") var warning_time: float = 0.4
## Master switch, e.g. for the camera control room. A disabled laser is always off.
@export var enabled: bool = true

@export_group("Look")
@export var beam_color: Color = Color("ff2b4a"):
	set(value):
		beam_color = value
		queue_redraw()
@export var emitter_color: Color = Color("4a4f63"):
	set(value):
		emitter_color = value
		queue_redraw()

## True while the beam is on (and hurts).
var is_on: bool = false

var _is_warning: bool = false
var _clock: float = 0.0
var _effective_length: float = 96.0
var _clip_left: float = 0.0
var _frames: int = 0

@onready var _hazard: HazardArea = $Hazard as HazardArea
@onready var _hazard_shape: CollisionShape2D = $Hazard/CollisionShape2D


func _ready() -> void:
	_effective_length = length
	if Engine.is_editor_hint():
		return
	# Each instance needs its own shape resource.
	_hazard_shape.shape = RectangleShape2D.new()
	_update_hazard_shape()
	_update_state(true)
	# Sleep while far from the screen: nobody can be hit there, and it saves CPU.
	# (Headless has no screen, so there it never sleeps.)
	if DisplayServer.get_name() == "headless":
		return
	var enabler := VisibleOnScreenEnabler2D.new()
	var end: Vector2 = _direction() * length
	var top_left: Vector2 = Vector2(minf(0.0, end.x), minf(0.0, end.y)) - Vector2(32.0, 32.0 + beam_height)
	enabler.rect = Rect2(top_left, Vector2(absf(end.x), absf(end.y)) + Vector2(64.0, 64.0 + beam_height))
	add_child(enabler)
	enabler.enable_node_path = NodePath("..")


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_clock += delta
	# Walls and doors rarely change: clip the beam on the first frames, then only twice a second.
	_frames += 1
	_clip_left -= delta
	if stop_at_walls and (_frames < 10 or _clip_left <= 0.0):
		_clip_left = 0.5
		_update_wall_clip()
	_update_state(false)
	if is_on or _is_warning:
		queue_redraw()


func _direction() -> Vector2:
	return Vector2.RIGHT.rotated(deg_to_rad(angle_degrees))


func _update_state(force: bool) -> void:
	var on: bool = false
	var warn: bool = false
	if enabled and on_time > 0.0:
		if off_time <= 0.0:
			on = true
		else:
			var cycle: float = on_time + off_time
			var phase: float = fposmod(_clock + phase_offset, cycle)
			on = phase < on_time
			warn = not on and phase >= cycle - warning_time
	if warn != _is_warning:
		_is_warning = warn
		queue_redraw()
	if on != is_on or force:
		is_on = on
		if _hazard != null:
			_hazard.active = on
		beam_changed.emit(on)
		queue_redraw()


func _update_wall_clip() -> void:
	var from: Vector2 = global_position
	var query := PhysicsRayQueryParameters2D.create(from, from + _direction() * length, WORLD_MASK)
	var hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(query)
	var new_length: float = length
	if not hit.is_empty():
		new_length = from.distance_to(hit["position"])
	if not is_equal_approx(new_length, _effective_length):
		_effective_length = new_length
		_update_hazard_shape()
		queue_redraw()


func _update_hazard_shape() -> void:
	if not is_node_ready() or _hazard_shape == null:
		return
	var rect := _hazard_shape.shape as RectangleShape2D
	if rect == null:
		return
	rect.size = Vector2(maxf(_effective_length, 1.0), HIT_WIDTH)
	_hazard_shape.position = _direction() * _effective_length * 0.5
	_hazard_shape.rotation = deg_to_rad(angle_degrees)


## HD factor: art is drawn at 2 px per world unit (like the 32 px tiles), see CLAUDE.md "Art scale".
const HD: float = 2.0


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE / HD)
	var preview: bool = Engine.is_editor_hint()
	var start: Vector2 = Vector2.ZERO
	var end: Vector2 = _direction() * _effective_length * HD
	var lift: Vector2 = Vector2(0.0, -beam_height * HD)

	if is_on or preview:
		var color: Color = beam_color
		if preview:
			color.a = 0.6
		var flicker: float = 0.0 if preview else sin(_clock * 50.0) * 0.5 + 0.5
		# Faint line on the floor shows where the hitbox really is.
		draw_line(start, end, Color(color, 0.25), 2.0)
		draw_line(start + lift, end + lift, Color(color, 0.3 + 0.2 * flicker), 6.0)
		draw_line(start + lift, end + lift, Color(color, 0.7), 4.0)
		draw_line(start + lift, end + lift, color.lightened(0.6), 2.0)
	elif _is_warning and fmod(_clock * 14.0, 2.0) < 1.0:
		draw_line(start + lift, end + lift, Color(beam_color, 0.45), 2.0)

	_draw_emitter(start)
	_draw_emitter(end)


func _draw_emitter(base: Vector2) -> void:
	var h: float = beam_height * HD
	# Little base plate on the floor, a post, a head with a lens.
	draw_rect(Rect2(base + Vector2(-5.0, -2.0), Vector2(10.0, 3.0)), emitter_color.darkened(0.4))
	var post: Rect2 = Rect2(base + Vector2(-3.0, -h - 4.0), Vector2(6.0, h + 4.0))
	draw_rect(post, emitter_color)
	draw_rect(Rect2(post.position, Vector2(post.size.x, 2.0)), emitter_color.lightened(0.35))
	draw_rect(Rect2(post.position + Vector2(post.size.x - 2.0, 0.0), Vector2(2.0, post.size.y)), emitter_color.darkened(0.3))
	var lit: bool = is_on or _is_warning or Engine.is_editor_hint()
	var lens: Color = beam_color if lit else beam_color.darkened(0.6)
	draw_rect(Rect2(base + Vector2(-2.0, -h - 2.0), Vector2(4.0, 4.0)), lens)
	if lit:
		draw_rect(Rect2(base + Vector2(-1.0, -h - 1.0), Vector2(2.0, 2.0)), lens.lightened(0.6))
