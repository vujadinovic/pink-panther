@tool
class_name SecurityCamera
extends Node2D
## Sweeping security camera (owned by area B). Follows the trap template rules (see laser_trap.gd):
## one standalone scene, configured only through @export variables, no NodePaths to the level.
##
## The node origin is the FLOOR point under the camera. The camera body is drawn `mount_height` units
## up (on the wall). It sweeps its view cone left and right over the floor. When the player stays in the
## cone (in range, nothing in the way, not hiding) for `detect_time` seconds it emits
## Events.player_spotted(position), which makes the inspector chase him. It keeps re-reporting every
## `report_interval` seconds while he stays in view. It does NOT use HazardArea (it hurts nobody).
## It stops while GameState.are_cameras_disabled or `enabled` is false.

## Emitted when the camera has spotted the player (for SFX).
signal spotted(player_position: Vector2)

const WORLD_MASK: int = 1
const HEAD: Texture2D = preload("res://assets/props/camera.png")
const HD: float = 2.0

@export_group("Sweep")
## Middle direction of the sweep: 0 = right, 90 = down, -90 = up, 180 = left.
@export_range(-180.0, 180.0, 1.0, "suffix:deg") var center_angle_degrees: float = 90.0:
	set(value):
		center_angle_degrees = value
		_apply_angle(center_angle_degrees)
## How far it turns to each side of the middle direction.
@export_range(0.0, 120.0, 1.0, "suffix:deg") var sweep_degrees: float = 45.0
## Turning speed.
@export_range(1.0, 180.0, 1.0, "suffix:deg/s") var sweep_speed: float = 28.0
## Shifts the sweep so several cameras do not move in lockstep.
@export_range(0.0, 10.0, 0.1, "suffix:s") var phase_offset: float = 0.0

@export_group("View")
## How far it sees (world units).
@export_range(16.0, 300.0, 1.0, "suffix:u") var view_distance: float = 110.0:
	set(value):
		view_distance = value
		_rebuild_cone()
## Full opening angle of the view cone.
@export_range(10.0, 120.0, 1.0, "suffix:deg") var fov_degrees: float = 44.0:
	set(value):
		fov_degrees = value
		_rebuild_cone()
## Seconds the player must stay in view before he is spotted (fair warning, like the lasers).
@export_range(0.0, 2.0, 0.05, "suffix:s") var detect_time: float = 0.4
## While he stays in view the camera reports his position again every this many seconds.
@export_range(0.2, 5.0, 0.1, "suffix:s") var report_interval: float = 1.0
## Height of the camera body above the floor point (px, visual only).
@export_range(0.0, 48.0, 1.0, "suffix:u") var mount_height: float = 24.0
## Master switch. A disabled camera is blind and still.
@export var enabled: bool = true

var _clock: float = 0.0
var _seen: float = 0.0
var _report_left: float = 0.0
var _player: Node2D
var _cone: Polygon2D
var _head: Sprite2D
var _dir: Vector2 = Vector2.DOWN


func _ready() -> void:
	_cone = Polygon2D.new()
	_cone.name = "Cone"
	add_child(_cone)
	_head = Sprite2D.new()
	_head.name = "Head"
	_head.texture = HEAD
	_head.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_head.scale = Vector2.ONE / HD
	_head.position = Vector2(0.0, -mount_height)
	add_child(_head)
	_rebuild_cone()
	_apply_angle(center_angle_degrees)
	if Engine.is_editor_hint():
		return
	_clock = phase_offset
	# Sleep while it is far from the screen (nobody can be spotted there): saves CPU.
	# (Headless has no screen, so there it never sleeps.)
	if DisplayServer.get_name() == "headless":
		return
	var enabler := VisibleOnScreenEnabler2D.new()
	enabler.rect = Rect2(-view_distance - 32.0, -view_distance - 32.0, (view_distance + 32.0) * 2.0, (view_distance + 32.0) * 2.0)
	add_child(enabler)
	enabler.enable_node_path = NodePath("..")


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var active: bool = enabled and not GameState.are_cameras_disabled
	_cone.visible = active
	if not active:
		_seen = 0.0
		return
	_clock += delta
	# Triangle wave: smooth back and forth sweep with constant speed.
	var span: float = maxf(sweep_degrees * 2.0, 0.001)
	var travel: float = fposmod(_clock * sweep_speed, span * 2.0)
	var offset: float = (travel if travel < span else span * 2.0 - travel) - sweep_degrees
	_apply_angle(center_angle_degrees + offset)

	_report_left = maxf(_report_left - delta, 0.0)
	if _sees_player():
		_seen += delta
		_cone.color = Color(1.0, 0.2, 0.2, 0.32)
		if _seen >= detect_time and _report_left <= 0.0:
			_report_left = report_interval
			var pos: Vector2 = _player.global_position
			spotted.emit(pos)
			Events.player_spotted.emit(pos)
	else:
		_seen = maxf(_seen - delta * 2.0, 0.0)
		_cone.color = Color(1.0, 0.9, 0.3, 0.16)


## True if the player is inside the cone, in range, and nothing blocks the view.
func _sees_player() -> bool:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return false
	if GameState.is_player_hidden or GameState.is_game_over:
		return false
	var to_player: Vector2 = _player.global_position - global_position
	var dist: float = to_player.length()
	if dist > view_distance:
		return false
	if absf(angle_difference(_dir.angle(), to_player.angle())) > deg_to_rad(fov_degrees * 0.5):
		return false
	var query := PhysicsRayQueryParameters2D.create(global_position, _player.global_position, WORLD_MASK)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _apply_angle(degrees: float) -> void:
	_dir = Vector2.RIGHT.rotated(deg_to_rad(degrees))
	if _cone != null:
		_cone.rotation = deg_to_rad(degrees)
	if _head != null:
		_head.rotation = deg_to_rad(degrees)


func _rebuild_cone() -> void:
	if _cone == null:
		return
	var half: float = deg_to_rad(fov_degrees * 0.5)
	var pts := PackedVector2Array([Vector2.ZERO])
	var steps: int = 8
	for i in steps + 1:
		var a: float = lerpf(-half, half, float(i) / steps)
		pts.append(Vector2.RIGHT.rotated(a) * view_distance)
	_cone.polygon = pts
	_cone.color = Color(1.0, 0.9, 0.3, 0.16)
