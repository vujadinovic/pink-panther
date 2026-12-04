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
## Hitbox thickness on the floor (px).
const HIT_WIDTH: float = 8.0

@export_group("Shape")
## Beam length in px (before wall clipping). 384 = 6 tiles.
@export_range(32.0, 4096.0, 1.0, "suffix:px") var length: float = 384.0:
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
@export_range(0.0, 64.0, 1.0, "suffix:px") var beam_height: float = 24.0:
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
var _effective_length: float = 384.0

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


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_clock += delta
	if stop_at_walls:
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


func _draw() -> void:
	var preview: bool = Engine.is_editor_hint()
	var start: Vector2 = Vector2.ZERO
	var end: Vector2 = _direction() * _effective_length
	var lift: Vector2 = Vector2(0.0, -beam_height)

	if is_on or preview:
		var color: Color = beam_color
		if preview:
			color.a = 0.6
		var flicker: float = 0.0 if preview else sin(_clock * 50.0) * 0.5 + 0.5
		# Faint line on the floor shows where the hitbox really is.
		draw_line(start, end, Color(color, 0.25), HIT_WIDTH * 0.5)
		draw_line(start + lift, end + lift, Color(color, 0.2 + 0.15 * flicker), 16.0)
		draw_line(start + lift, end + lift, Color(color, 0.45 + 0.25 * flicker), 9.0)
		draw_line(start + lift, end + lift, color.lightened(0.6), 3.0)
	elif _is_warning and fmod(_clock * 14.0, 2.0) < 1.0:
		draw_line(start + lift, end + lift, Color(beam_color, 0.45), 3.0)

	_draw_emitter(start)
	_draw_emitter(end)


func _draw_emitter(base: Vector2) -> void:
	var top: Vector2 = base + Vector2(-8.0, -beam_height - 8.0)
	var post := Rect2(top, Vector2(16.0, beam_height + 8.0))
	draw_colored_polygon(DrawUtil.ellipse(base, Vector2(12.0, 5.0), 12), Color(0, 0, 0, 0.35))
	draw_rect(post.grow(2.0), emitter_color.darkened(0.55))
	draw_rect(post, emitter_color)
	draw_rect(Rect2(top, Vector2(4.0, post.size.y)), emitter_color.lightened(0.18))
	draw_rect(Rect2(top + Vector2(12.0, 0.0), Vector2(4.0, post.size.y)), emitter_color.darkened(0.25))
	draw_rect(Rect2(top, Vector2(16.0, 4.0)), emitter_color.lightened(0.35))
	var lit: bool = is_on or _is_warning or Engine.is_editor_hint()
	var lens: Color = beam_color if lit else beam_color.darkened(0.6)
	draw_rect(Rect2(base + Vector2(-5.0, -beam_height - 5.0), Vector2(10.0, 10.0)), lens.darkened(0.3))
	draw_rect(Rect2(base + Vector2(-4.0, -beam_height - 4.0), Vector2(8.0, 8.0)), lens)
	draw_rect(Rect2(base + Vector2(-3.0, -beam_height - 3.0), Vector2(3.0, 3.0)), lens.lightened(0.6))
