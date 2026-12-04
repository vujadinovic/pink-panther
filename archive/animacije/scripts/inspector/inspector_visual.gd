@tool
extends Node2D
## Inspector sprite (8 directions, from likovi/detektiv, upscaled to 64x64). Origin = feet.
## Plays an 8-frame walk cycle while the parent body moves and faces its movement direction;
## standing still shows the static frame of the last direction.

const DIRS: Array[String] = [
	"east", "south_east", "south", "south_west", "west", "north_west", "north", "north_east",
]
const WALK_FRAMES: int = 8
const FRAME_SIZE: int = 64

## 64 px frames at 0.35 = about 22 world units, 1.4 tiles (same scale as the player).
@export var sprite_scale: float = 0.35:
	set(value):
		sprite_scale = value
		_apply_scale()
## Distance (world units) he covers during one full 8-frame walk cycle. The animation follows his real
## speed, so the feet never slide.
@export var walk_cycle_distance: float = 30.0
## Breathing while standing still: frames per second of the idle pattern (0 = no breathing).
@export var idle_fps: float = 2.0
## Pattern of the idle animation: 0 = normal idle frame, 1 = breath-in frame.
@export var idle_pattern: PackedInt32Array = PackedInt32Array([0, 0, 0, 1, 1, 0])

var look_dir: Vector2 = Vector2.DOWN
var _sprite: Sprite2D
var _idle: Array[Texture2D] = []
var _idle_b: Array[Texture2D] = []
var _idle_clock: float = 0.0
var _speed: float = 0.0
var _walk: Array = []  # by direction index -> Array[Texture2D] (WALK_FRAMES)
var _walking: bool = false
var _anim_time: float = 0.0


func _ready() -> void:
	for dir: String in DIRS:
		_idle.append(load("res://assets/inspector_64/%s.png" % dir) as Texture2D)
		_idle_b.append(load("res://assets/inspector_64/idle_b/%s.png" % dir) as Texture2D)
		var frames: Array[Texture2D] = []
		for i in WALK_FRAMES:
			frames.append(load("res://assets/inspector_64/walk/%s/%d.png" % [dir, i]) as Texture2D)
		_walk.append(frames)
	_sprite = Sprite2D.new()
	_sprite.name = "Sprite"
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)
	_apply_scale()
	_update_frame()


func _physics_process(delta: float) -> void:
	var body := get_parent() as CharacterBody2D
	_speed = body.velocity.length() if body != null else 0.0
	# Hysteresis, so the walk does not flicker around the threshold.
	var moving: bool = _speed > (3.0 if _walking else 6.0)
	if moving:
		look_dir = body.velocity.normalized()
		if not _walking:
			_anim_time = 0.0
		_anim_time += delta * _speed / walk_cycle_distance * WALK_FRAMES
	elif _walking:
		_idle_clock = 0.0
	if not moving and idle_fps > 0.0:
		_idle_clock += delta * idle_fps
	_walking = moving
	_update_frame()


func _update_frame() -> void:
	if _sprite == null:
		return
	var idx: int = posmod(roundi(look_dir.angle() / (PI / 4.0)), 8)
	if _walking:
		_sprite.texture = (_walk[idx] as Array)[int(_anim_time) % WALK_FRAMES]
	else:
		var breath: int = 0
		if idle_fps > 0.0 and not idle_pattern.is_empty():
			breath = idle_pattern[int(_idle_clock) % idle_pattern.size()]
		_sprite.texture = _idle_b[idx] if breath == 1 else _idle[idx]


func _apply_scale() -> void:
	if _sprite == null:
		return
	_sprite.scale = Vector2(sprite_scale, sprite_scale)
	_sprite.position = Vector2(-FRAME_SIZE * 0.5, -FRAME_SIZE) * sprite_scale
