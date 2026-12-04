@tool
class_name PlayerVisual
extends Node2D
## Pink Panther sprite (8 directions, idle + two alternating walk frames).
## Origin = feet, so scaling this node squashes the sprite onto the ground.
## Same public API as the old placeholder blob: look_dir, wobble, invulnerable, flash().

const DIRS: Array[String] = [
	"east", "south_east", "south", "south_west", "west", "north_west", "north", "north_east",
]
const SHEETS: Array[String] = ["idle", "walk_a", "walk_b"]
const FRAME_SIZE: int = 32
## Lowest opaque pixel row of the source frames (feet), so the feet land on the origin.
const FEET_ROW: int = 31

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

## Sprite scale. Source frames are 32x32; tiles are 16x16, so 0.5 keeps him tile-sized.
@export var sprite_scale: float = 0.5:
	set(value):
		sprite_scale = value
		_apply_scale()

## Direction the panther looks at (set by the player every frame).
var look_dir: Vector2 = Vector2.DOWN:
	set(value):
		if look_dir != value:
			look_dir = value
			_update_frame()
## Walking wobble from the player (sine). Its sign swaps the walk frames, near 0 = idle.
var wobble: float = 0.0:
	set(value):
		wobble = value
		_update_walk_state()
## Lighter body while roll i-frames are active (handy for tuning).
var invulnerable: bool = false:
	set(value):
		if invulnerable != value:
			invulnerable = value
			_material.set_shader_parameter("lighten", 1.0 if value else 0.0)

var _textures: Dictionary = {}  # "sheet/dir" -> Texture2D
var _sprite: Sprite2D
var _material: ShaderMaterial
var _walking: bool = false
var _step: int = 0  # 0 = walk_a, 1 = walk_b
var _idle_time: float = 0.0


func _ready() -> void:
	for sheet: String in SHEETS:
		for dir: String in DIRS:
			_textures["%s/%s" % [sheet, dir]] = load("res://assets/player/%s/%s.png" % [sheet, dir])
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
	# Wobble crosses zero twice per cycle; only fall back to idle after a short pause.
	if _walking and absf(wobble) < 0.004:
		_idle_time += delta
		if _idle_time > 0.1:
			_walking = false
			_update_frame()


## Flash white (hit feedback).
func flash(duration: float = 0.12) -> void:
	var tween: Tween = create_tween()
	tween.tween_method(_set_flash, 1.0, 0.0, duration)


func _set_flash(value: float) -> void:
	_material.set_shader_parameter("flash", value)


func _update_walk_state() -> void:
	if absf(wobble) >= 0.004:
		_idle_time = 0.0
		var step: int = 0 if wobble > 0.0 else 1
		if not _walking or step != _step:
			_walking = true
			_step = step
			_update_frame()


func _update_frame() -> void:
	if _sprite == null:
		return
	var sheet: String = SHEETS[1 + _step] if _walking else SHEETS[0]
	# 8 sectors of 45 degrees, 0 = east, clockwise on screen (y points down).
	var idx: int = posmod(roundi(look_dir.angle() / (PI / 4.0)), 8)
	_sprite.texture = _textures["%s/%s" % [sheet, DIRS[idx]]]


func _apply_scale() -> void:
	if _sprite == null:
		return
	_sprite.scale = Vector2(sprite_scale, sprite_scale)
	_sprite.position = Vector2(-FRAME_SIZE * 0.5, -(FEET_ROW + 1)) * sprite_scale
