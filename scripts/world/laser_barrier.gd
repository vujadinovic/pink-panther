class_name LaserBarrier
extends Node2D
## A laser beam across a corridor (always on by default; `always_on` = false makes it pulse). Only the
## Panther cares: touching the beam while it is on reveals him to Clouseau (through the fog) and slows
## him down for a moment. It never kills. A roll (Space) passes through the beam unharmed.
## Origin = the first end of the beam, on the floor. The beam is drawn `beam_height` px higher (3/4 look)
## but the hitbox is the line on the floor. Timing comes from MatchState.match_time, so every peer
## shows the same beam. Only the authority judges the hit (MatchState.request_effect forwards).

const BEAM_ON_COLOR := Color("ff2b4a")
const BEAM_WARN_COLOR := Color("ff9aa8")
const EMITTER_COLOR := Color("4a4f63")
const OUTLINE_COLOR := Color("1b1020")

## Beam length in px (the builder sets it from the run of cells; 64 = 1 tile).
@export var length: float = 256.0
## Beam direction: 0 = right, 90 = down.
@export_range(-180.0, 180.0, 90.0, "suffix:deg") var angle_degrees: float = 90.0
## The beam never switches off (the on / off / warning timing below is then ignored).
@export var always_on: bool = true
## Seconds the beam is on.
@export var on_time: float = 1.0
## Seconds the beam is off. Make it long enough to cross (a roll covers about 3 tiles).
@export var off_time: float = 1.8
## The beam flickers this long before it switches on (fair warning).
@export var warning_time: float = 0.5
## Shifts the cycle so neighbouring beams do not blink together.
@export var phase_offset: float = 0.0
## How high above the floor the beam is drawn (px, visual only).
@export var beam_height: float = 20.0
## How close the Panther's feet must be to the beam line to be hit (px).
@export var hit_distance: float = 14.0
## Seconds the Panther stays revealed after a hit.
@export var reveal_time: float = 3.0
## Speed multiplier while hit (1 = no slowdown), for `slow_time` seconds.
@export_range(0.1, 1.0) var slow_multiplier: float = 0.6
@export var slow_time: float = 1.0

var is_on: bool = false
var _is_warning: bool = false


func _physics_process(_delta: float) -> void:
	var cycle: float = on_time + off_time
	var phase: float = fposmod(MatchState.match_time + phase_offset, cycle)
	var on: bool = always_on or phase < on_time
	var warn: bool = not on and phase >= cycle - warning_time
	if on != is_on or warn != _is_warning:
		is_on = on
		_is_warning = warn
		queue_redraw()
	if not on or not MatchState.is_authority or not MatchState.is_playing():
		return
	var panther: Character = Character.find(get_tree(), Roles.PANTHER)
	if panther == null:
		return
	# A rolling (or sliding) Panther passes through the beam unharmed. `anim` is synced, so the
	# authority sees the roll of a remote Panther too.
	if panther.anim == &"roll" or panther.anim == &"slide":
		return
	var a: Vector2 = global_position
	var b: Vector2 = a + _direction() * length
	var closest: Vector2 = Geometry2D.get_closest_point_to_segment(panther.global_position, a, b)
	if closest.distance_to(panther.global_position) <= hit_distance:
		MatchState.request_effect(Roles.PANTHER, &"laser_reveal", reveal_time, {MatchTypes.PARAM_REVEALED: true})
		MatchState.request_effect(Roles.PANTHER, &"laser_slow", slow_time, {MatchTypes.PARAM_SPEED_MULT: slow_multiplier})


func _direction() -> Vector2:
	return Vector2.RIGHT.rotated(deg_to_rad(angle_degrees))


func _draw() -> void:
	var dir: Vector2 = _direction()
	var lift := Vector2(0.0, -beam_height)
	var from: Vector2 = lift
	var to: Vector2 = dir * length + lift
	# Faint line on the floor where the hitbox is.
	draw_line(Vector2.ZERO, dir * length, Color(1.0, 0.2, 0.3, 0.25), 3.0)
	if is_on:
		draw_line(from, to, BEAM_ON_COLOR.darkened(0.3), 9.0)
		draw_line(from, to, BEAM_ON_COLOR, 5.0)
		draw_line(from, to, Color.WHITE, 1.5)
	elif _is_warning:
		draw_line(from, to, BEAM_WARN_COLOR, 2.0)
	for end: Vector2 in [Vector2.ZERO, dir * length]:
		draw_rect(Rect2(end + Vector2(-7.0, -beam_height - 7.0), Vector2(14.0, 20.0)), EMITTER_COLOR)
		draw_rect(Rect2(end + Vector2(-7.0, -beam_height - 7.0), Vector2(14.0, 20.0)), OUTLINE_COLOR, false, 2.0)
