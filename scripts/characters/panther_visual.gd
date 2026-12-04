@tool
class_name PantherVisual
extends Node2D
## Pink Panther sprite (8 directions, idle frame + 9-frame walk animation per direction).
## Origin = feet, so scaling this node squashes the sprite onto the ground.
## Public API: look_dir, move_speed, anim, anim_phase, invulnerable, flash(), get_current_texture().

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

## Distance (px) he covers during one full 9-frame walk cycle (144 px = 2.25 tiles). The animation speed
## follows his real speed, so the feet never slide: faster = quicker steps, slower = slower steps.
@export var walk_cycle_distance: float = 144.0
## Breathing while standing still: frames per second of the idle pattern (0 = no breathing).
@export var idle_fps: float = 2.5
## Pattern of the idle animation: 0 = normal idle frame, 1 = breath-in frame.
@export var idle_pattern: PackedInt32Array = PackedInt32Array([0, 0, 0, 1, 1, 0])

## Sprite scale. Source frames are 64x64, so 1.4 shows him 90 px (about 1.4 tiles) tall.
@export var sprite_scale: float = 1.4:
	set(value):
		sprite_scale = value
		_apply_scale()

## Height of the hop at the middle of a roll (px). 36 = 0.56 tile.
@export var roll_hop_height: float = 36.0

## Direction the panther looks at (set by the character every frame).
var look_dir: Vector2 = Vector2.DOWN:
	set(value):
		if look_dir != value:
			look_dir = value
			_update_frame()
## Current walking speed (px/s, set by the character every frame). Drives the walk cycle.
var move_speed: float = 0.0:
	set(value):
		move_speed = value
		_update_walk_state()
## Special animation: &"" = idle / walk, &"roll", &"slide". Unknown names count as normal.
var anim: StringName = &"":
	set(value):
		if value != anim:
			anim = value
			_update_frame()
## Progress of `anim`, 0..1 while it plays; -1 = none.
var anim_phase: float = -1.0:
	set(value):
		if value != anim_phase:
			anim_phase = value
			_update_frame()
## Lighter body (for example during i-frames).
var invulnerable: bool = false:
	set(value):
		if invulnerable != value:
			invulnerable = value
			if _material != null:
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
	elif not _is_special() and idle_fps > 0.0:
		_idle_clock += delta * idle_fps
		_update_frame()


## Flash white (hit feedback).
func flash(duration: float = 0.12) -> void:
	var tween: Tween = create_tween()
	tween.tween_method(_set_flash, 1.0, 0.0, duration)


## The texture the sprite shows now (used by tests).
func get_current_texture() -> Texture2D:
	return _sprite.texture if _sprite != null else null


func _is_special() -> bool:
	return anim_phase >= 0.0 and (anim == &"roll" or anim == &"slide")


func _set_flash(value: float) -> void:
	_material.set_shader_parameter("flash", value)


func _update_walk_state() -> void:
	# Hysteresis, so the walk does not flicker around the threshold.
	var now_walking: bool = move_speed > (24.0 if _walking else 48.0)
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
	var phase: float = clampf(anim_phase, 0.0, 1.0)
	var hop: float = 0.0
	if _is_special():
		if anim == &"slide":
			_sprite.texture = (_slide[idx] as Array)[mini(int(phase * SLIDE_FRAMES), SLIDE_FRAMES - 1)]
		else:
			# The spin starts fast and slows down with the roll's speed.
			var spin: float = 1.0 - pow(1.0 - phase, 1.5)
			_sprite.texture = (_roll[idx] as Array)[mini(int(spin * ROLL_FRAMES), ROLL_FRAMES - 1)]
			hop = sin(phase * PI) * roll_hop_height
	elif _walking:
		_sprite.texture = (_walk[idx] as Array)[int(_anim_time) % WALK_FRAMES]
	else:
		var breath: int = 0
		if idle_fps > 0.0 and not idle_pattern.is_empty():
			breath = idle_pattern[int(_idle_clock) % idle_pattern.size()]
		_sprite.texture = _idle_b[idx] if breath == 1 else _idle[idx]
	_sprite.position = _base_position() + Vector2(0.0, -hop)


func _base_position() -> Vector2:
	return Vector2(-FRAME_SIZE * 0.5, -(FEET_ROW + 1)) * sprite_scale


func _apply_scale() -> void:
	if _sprite == null:
		return
	_sprite.scale = Vector2(sprite_scale, sprite_scale)
	_sprite.position = _base_position()
