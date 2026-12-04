@tool
class_name PlayerVisual
extends Node2D
## Pink Panther sprite (8 directions, idle frame + 9-frame walk animation per direction).
## Origin = feet, so scaling this node squashes the sprite onto the ground.
## Public API: look_dir, move_speed, invulnerable, roll_phase, sliding, flash().

const DIRS: Array[String] = [
	"east", "south_east", "south", "south_west", "west", "north_west", "north", "north_east",
]
const WALK_FRAMES: int = 9
## Roll frames: a spinning ball, one full turn over the roll.
const ROLL_FRAMES: int = 16
## Slide frames: lying on the floor, feet first, in the movement direction.
const SLIDE_FRAMES: int = 8
const FRAME_SIZE: int = 64
## Bottom row of the source frames (feet), so the feet land on the origin.
const FEET_ROW: int = 63

const FLASH_SHADER: String = """
shader_type canvas_item;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float lighten : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	c.rgb = mix(c.rgb, vec3(1.0), max(flash, lighten * 0.3));
	COLOR = c;
}
"""

## Distance (world units) he covers during one full 9-frame walk cycle. The animation speed follows his
## real speed, so the feet never slide: faster = quicker steps, slower = slower steps.
@export var walk_cycle_distance: float = 36.0
## Breathing while standing still: frames per second of the idle pattern (0 = no breathing).
@export var idle_fps: float = 2.5
## Pattern of the idle animation: 0 = normal idle frame, 1 = breath-in frame.
@export var idle_pattern: PackedInt32Array = PackedInt32Array([0, 0, 0, 1, 1, 0])

## Sprite scale. Source frames are 64x64 (2x Scale2x upscale of the 32x32 art), tiles are 16x16,
## so 0.35 makes him about 22 units (1.4 tiles; the camera zoom of 2 shows him ~45 px tall).
@export var sprite_scale: float = 0.35:
	set(value):
		sprite_scale = value
		_apply_scale()

## Direction the panther looks at (set by the player every frame).
var look_dir: Vector2 = Vector2.DOWN:
	set(value):
		if look_dir != value:
			look_dir = value
			_update_frame()
## Current walking speed in world units per second (set by the player every frame). Drives the walk cycle.
var move_speed: float = 0.0:
	set(value):
		move_speed = value
		_update_walk_state()
## True while the current dodge is a slide instead of a roll. Set by the player together with roll_phase.
var sliding: bool = false
## Progress of the dodge (roll or slide), 0..1. Set by the player every frame; -1 = not dodging.
var roll_phase: float = -1.0:
	set(value):
		if value != roll_phase:
			roll_phase = value
			_update_frame()
## Lighter body while roll i-frames are active (handy for tuning).
var invulnerable: bool = false:
	set(value):
		if invulnerable != value:
			invulnerable = value
			_material.set_shader_parameter("lighten", 1.0 if value else 0.0)

var _idle: Array[Texture2D] = []  # by direction index
var _idle_b: Array[Texture2D] = []  # breath-in frame, by direction index
var _walk: Array = []  # by direction index -> Array[Texture2D] (WALK_FRAMES)
var _roll: Array = []  # by direction index -> Array[Texture2D] (ROLL_FRAMES)
var _slide: Array = []  # by direction index -> Array[Texture2D] (SLIDE_FRAMES)
var _sprite: Sprite2D
var _material: ShaderMaterial
var _walking: bool = false
var _anim_time: float = 0.0
var _idle_clock: float = 0.0


func _ready() -> void:
	for dir: String in DIRS:
		_idle.append(load("res://assets/player_64/idle/%s.png" % dir) as Texture2D)
		_idle_b.append(load("res://assets/player_64/idle_b/%s.png" % dir) as Texture2D)
		var frames: Array[Texture2D] = []
		for i in WALK_FRAMES:
			frames.append(load("res://assets/player_64/walk/%s/%d.png" % [dir, i]) as Texture2D)
		_walk.append(frames)
		var roll_frames: Array[Texture2D] = []
		for i in ROLL_FRAMES:
			roll_frames.append(load("res://assets/player_64/roll/%s/%d.png" % [dir, i]) as Texture2D)
		_roll.append(roll_frames)
		var slide_frames: Array[Texture2D] = []
		for i in SLIDE_FRAMES:
			slide_frames.append(load("res://assets/player_64/slide/%s/%d.png" % [dir, i]) as Texture2D)
		_slide.append(slide_frames)
	var shader := Shader.new()
	shader.code = FLASH_SHADER
	_material = ShaderMaterial.new()
	_material.shader = shader
	_sprite = Sprite2D.new()
	_sprite.name = "Sprite"
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.material = _material
	add_child(_sprite)
	_apply_scale()
	_update_frame()


func _process(delta: float) -> void:
	if _walking:
		_anim_time += delta * move_speed / walk_cycle_distance * WALK_FRAMES
		_update_frame()
	elif roll_phase < 0.0 and idle_fps > 0.0:
		_idle_clock += delta * idle_fps
		_update_frame()


## Flash white (hit feedback).
func flash(duration: float = 0.12) -> void:
	var tween: Tween = create_tween()
	tween.tween_method(_set_flash, 1.0, 0.0, duration)


func _set_flash(value: float) -> void:
	_material.set_shader_parameter("flash", value)


func _update_walk_state() -> void:
	# Hysteresis, so the walk does not flicker around the threshold.
	var now_walking: bool = move_speed > (6.0 if _walking else 12.0)
	if now_walking != _walking:
		_walking = now_walking
		_idle_clock = 0.0
		if now_walking:
			_anim_time = 0.0
		_update_frame()


func _update_frame() -> void:
	if _sprite == null:
		return
	# 8 sectors of 45 degrees, 0 = east, clockwise on screen (y points down).
	var idx: int = posmod(roundi(look_dir.angle() / (PI / 4.0)), 8)
	if roll_phase >= 0.0:
		if sliding:
			_sprite.texture = (_slide[idx] as Array)[mini(int(roll_phase * SLIDE_FRAMES), SLIDE_FRAMES - 1)]
		else:
			# The spin starts fast and slows down with the roll's speed.
			var spin: float = 1.0 - pow(1.0 - roll_phase, 1.5)
			_sprite.texture = (_roll[idx] as Array)[mini(int(spin * ROLL_FRAMES), ROLL_FRAMES - 1)]
	elif _walking:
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
	_sprite.position = Vector2(-FRAME_SIZE * 0.5, -(FEET_ROW + 1)) * sprite_scale
