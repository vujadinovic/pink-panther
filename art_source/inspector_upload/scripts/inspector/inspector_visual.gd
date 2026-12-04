@tool
class_name InspectorVisual
extends Node2D
## Inspector sprite (8 directions, 64x64 art drawn at 32 px). Origin = feet.
##
## Idle: slow breathing. Walking: 4-frame step cycle (legs lift in turns, body bobs).
## The owner only sets `look_dir` and `walking`.

## On-screen size of the sprite (px).
const SPRITE_SIZE: float = 32.0
## Y of the feet inside the 64 px art.
const FEET_Y: float = 61.0
## Walk frames per second (4 frames = 2 steps).
const WALK_FPS: float = 8.0
## Breathing cycles per second while standing.
const BREATH_RATE: float = 0.7
const DIRS: Array[String] = ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]

## Direction the inspector looks at (set by the inspector).
var look_dir: Vector2 = Vector2.DOWN:
	set(value):
		if look_dir != value:
			look_dir = value
			queue_redraw()
## True while he is moving (set by the inspector).
var walking: bool = false:
	set(value):
		if walking != value:
			walking = value
			_clock = 0.0
			queue_redraw()

var _clock: float = 0.0
var _frame: int = 0
var _breath: float = 0.0
var _tex_cache: Dictionary = {}


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_clock += delta
	if walking:
		var frame: int = int(_clock * WALK_FPS) % 4
		if frame != _frame:
			_frame = frame
			queue_redraw()
	else:
		# Breathing: quantised to 1 px steps so the pixel art stays crisp.
		var breath: float = roundf(sin(_clock * BREATH_RATE * TAU) * 0.5 + 0.5)
		if breath != _breath:
			_breath = breath
			queue_redraw()


func _get_texture(key: String) -> Texture2D:
	if not _tex_cache.has(key):
		_tex_cache[key] = load("res://assets/inspector/%s.png" % key) as Texture2D
	return _tex_cache[key]


func _direction_name() -> String:
	return DIRS[posmod(roundi(look_dir.angle() / (PI / 4.0)), 8)]


func _draw() -> void:
	var dir_name: String = _direction_name()
	var texture: Texture2D
	if walking:
		texture = _get_texture("walk_%s_%d" % [dir_name, _frame])
	else:
		texture = _get_texture("idle_" + dir_name)
	if texture == null:
		return
	var height: float = SPRITE_SIZE + (0.0 if walking else _breath)
	var feet: float = FEET_Y / 64.0 * height
	draw_texture_rect(texture, Rect2(-SPRITE_SIZE * 0.5, -feet, SPRITE_SIZE, height), false)
