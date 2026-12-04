@tool
class_name LaserTurret
extends Node2D
## Turret that fires slow light pulses in Gungeon-style patterns (area B).
## Follows the trap template: standalone, configured only via exports, damage
## only through the HazardArea each pulse carries, a flash before every volley.
##
## RING: bullet_count pulses spread over the circle, turned by rotation_step each
## volley (few pulses + short interval = spiral).
## AIMED: a fan of bullet_count pulses at the player, only within trigger_range.
## Pulses die on walls and props (world layer), so cover works.
## Origin = base of the turret.

## A volley left the turret (for SFX).
signal volley_fired

enum Pattern { RING, AIMED }

const WORLD_MASK: int = 1
const PLAYER_CENTER := Vector2(0.0, -3.0)
## Pulses appear this far from the origin, outside the turret's own collision.
const MUZZLE: float = 10.0
const BODY_RADIUS: float = 7.0

@export_group("Pattern")
@export var pattern: Pattern = Pattern.RING
## RING: pulses per volley. AIMED: pulses in the fan.
@export_range(1, 32) var bullet_count: int = 10
## RING: direction of the first pulse of the first volley.
@export_range(-360.0, 360.0, 1.0, "suffix:deg") var start_angle: float = 0.0
## RING: the pattern turns this much with every volley.
@export_range(-180.0, 180.0, 0.5, "suffix:deg") var rotation_step: float = 13.0
## AIMED: angle between neighbouring pulses of the fan.
@export_range(0.0, 90.0, 1.0, "suffix:deg") var fan_spread: float = 18.0
## AIMED: only shoots at a player closer than this.
@export_range(16.0, 480.0, 1.0, "suffix:px") var trigger_range: float = 110.0

@export_group("Pulses")
@export_range(20.0, 300.0, 1.0, "suffix:px/s") var pulse_speed: float = 70.0
## A pulse fades out this far from the turret.
@export_range(16.0, 480.0, 1.0, "suffix:px") var pulse_range: float = 130.0

@export_group("Timing")
@export_range(0.1, 10.0, 0.01, "suffix:s") var fire_interval: float = 1.3
@export_range(0.0, 10.0, 0.01, "suffix:s") var phase_offset: float = 0.0
## The turret flashes this long before a volley.
@export_range(0.0, 2.0, 0.05, "suffix:s") var warning_time: float = 0.35
## Master switch. A disabled turret fires nothing.
@export var enabled: bool = true

@export_group("Look")
@export var body_color: Color = Color("55607a")
@export var pulse_color: Color = Color("ffe066")

var _clock: float = 0.0
var _next_volley: int = 0
## Volleys whose pulses can still be in the air.
var _volleys: Array[Dictionary] = []


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	var body := StaticBody2D.new()
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = BODY_RADIUS
	shape.shape = circle
	body.add_child(shape)
	add_child(body)
	_next_volley = ceili(phase_offset / fire_interval)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_clock += delta
	while _clock >= _volley_time(_next_volley):
		if enabled:
			_fire(_next_volley)
		_next_volley += 1
	var lifetime: float = pulse_range / pulse_speed
	while not _volleys.is_empty() and _clock - float(_volleys[0]["time"]) > lifetime:
		_volleys.pop_front()
	queue_redraw()


# --- Prediction (for tests and bots) ----------------------------------------

## Volleys already fired. "time" is relative to now (zero or negative).
func get_live_volleys() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for volley: Dictionary in _volleys:
		var copy: Dictionary = volley.duplicate()
		copy["time"] = float(volley["time"]) - _clock
		result.append(copy)
	return result


## Seconds from now until volley number get_next_volley_index() + offset.
func get_time_to_volley(offset: int) -> float:
	return _volley_time(_next_volley + offset) - _clock


func get_next_volley_index() -> int:
	return _next_volley


## Directions and travel distances of volley number index, aimed at target
## (a global point; ignored by RING).
func build_volley(index: int, target: Vector2) -> Dictionary:
	var directions := PackedVector2Array()
	if pattern == Pattern.RING:
		for i in bullet_count:
			var angle: float = start_angle + rotation_step * index + 360.0 * i / bullet_count
			directions.append(Vector2.from_angle(deg_to_rad(angle)))
	elif global_position.distance_to(target) <= trigger_range:
		var aim: float = (target - global_position).angle()
		for i in bullet_count:
			var offset: float = (i - (bullet_count - 1) * 0.5) * deg_to_rad(fan_spread)
			directions.append(Vector2.from_angle(aim + offset))
	var distances := PackedFloat32Array()
	for direction: Vector2 in directions:
		distances.append(_travel_distance(direction))
	return {"directions": directions, "distances": distances}


# --- Firing -----------------------------------------------------------------

func _volley_time(index: int) -> float:
	return index * fire_interval - phase_offset


func _fire(index: int) -> void:
	var target := Vector2.INF
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null and not GameState.is_game_over \
			and not (player.has_method("is_hiding") and player.call("is_hiding")):
		target = player.global_position + PLAYER_CENTER
	var volley: Dictionary = build_volley(index, target)
	var directions: PackedVector2Array = volley["directions"]
	var distances: PackedFloat32Array = volley["distances"]
	if directions.is_empty():
		return
	volley["time"] = _volley_time(index)
	_volleys.append(volley)
	for i in directions.size():
		if distances[i] <= 0.0:
			continue
		var pulse := LightPulse.new()
		pulse.setup(self, directions[i], distances[i], _volley_time(index))
		add_child(pulse)
	volley_fired.emit()


## Turret clock, read by the pulses.
func get_clock() -> float:
	return _clock


## How far past the muzzle a pulse flies before a wall or its range stops it.
func _travel_distance(direction: Vector2) -> float:
	var from: Vector2 = global_position + direction * MUZZLE
	var to: Vector2 = global_position + direction * maxf(pulse_range, MUZZLE)
	var query := PhysicsRayQueryParameters2D.create(from, to, WORLD_MASK)
	query.hit_from_inside = true
	var hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return from.distance_to(to)
	return from.distance_to(hit["position"])


# --- Drawing ----------------------------------------------------------------

func _draw() -> void:
	draw_colored_polygon(DrawUtil.ellipse(Vector2(0.0, 1.0), Vector2(10.0, 5.0), 14), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(-7.0, -8.0, 14.0, 8.0), body_color.darkened(0.3))
	draw_colored_polygon(DrawUtil.ellipse(Vector2(0.0, -8.0), Vector2(7.0, 4.0), 14), body_color)
	var warning: bool = false
	if not Engine.is_editor_hint() and enabled:
		warning = _volley_time(_next_volley) - _clock <= warning_time
	var core: Color = pulse_color.darkened(0.55) if enabled else Color("30343f")
	if warning and (fire_interval < 0.5 or fmod(_clock * 12.0, 2.0) < 1.0):
		core = Color.WHITE
	draw_colored_polygon(DrawUtil.ellipse(Vector2(0.0, -10.0), Vector2(4.0, 3.0), 12), core)
