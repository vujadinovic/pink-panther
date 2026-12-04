extends Node2D
## Shows every Panther and Clouseau animation in a loop.
## Autotest: godot --headless --fixed-fps 60 res://scenes/characters/anim_preview.tscn -- autotest

const CIRCLE_RADIUS: float = 160.0
const WALK_SPEED: float = 300.0
const WALK_END: float = 4.0
const ROLL_START: float = 5.0
const SLIDE_START: float = 5.5
const SPECIAL_TIME: float = 0.32
const SPECIAL_DISTANCE: float = 213.0
const LOOP_TIME: float = 6.0
const TEST_TIME: float = 7.0

var _time: float = 0.0
var _total: float = 0.0
var _autotest: bool = false
var _panther_textures: Dictionary = {}
var _clouseau_textures: Dictionary = {}

@onready var _panther: Character = $Panther
@onready var _clouseau: Character = $Clouseau
@onready var _panther_home: Vector2 = $Panther.position
@onready var _clouseau_home: Vector2 = $Clouseau.position


func _ready() -> void:
	_autotest = "autotest" in OS.get_cmdline_user_args()


func _draw() -> void:
	draw_rect(Rect2(-600, -350, 1200, 700), Color("2a2233"))


func _physics_process(delta: float) -> void:
	_time = fmod(_time + delta, LOOP_TIME)
	_total += delta
	_animate(_panther, _panther_home)
	_animate(_clouseau, _clouseau_home)
	if _autotest:
		_collect()
		if _total >= TEST_TIME:
			_finish()


func _animate(character: Character, home: Vector2) -> void:
	character.anim = &""
	character.anim_phase = -1.0
	character.move_speed = 0.0
	if _time < WALK_END:
		var angle: float = _time * WALK_SPEED / CIRCLE_RADIUS
		character.position = home + Vector2(cos(angle), sin(angle)) * CIRCLE_RADIUS
		character.facing = Vector2(-sin(angle), cos(angle))
		character.move_speed = WALK_SPEED
		return
	if character != _panther:
		return
	if _time >= ROLL_START and _time < ROLL_START + SPECIAL_TIME:
		_play_special(character, &"roll", Vector2.RIGHT, home, (_time - ROLL_START) / SPECIAL_TIME)
	elif _time >= SLIDE_START and _time < SLIDE_START + SPECIAL_TIME:
		var start: Vector2 = home + Vector2.RIGHT * SPECIAL_DISTANCE
		_play_special(character, &"slide", Vector2.LEFT, start, (_time - SLIDE_START) / SPECIAL_TIME)


func _play_special(character: Character, anim_name: StringName, dir: Vector2, start: Vector2, t: float) -> void:
	character.facing = dir
	character.anim = anim_name
	character.anim_phase = t
	character.position = start + dir * SPECIAL_DISTANCE * t


func _collect() -> void:
	_record(_panther, _panther_textures)
	_record(_clouseau, _clouseau_textures)


func _record(character: Character, seen: Dictionary) -> void:
	var texture: Texture2D = character.get_visual().call("get_current_texture") as Texture2D
	if texture != null:
		seen[texture.resource_path] = true


func _finish() -> void:
	set_physics_process(false)
	var reason: String = ""
	var paths: String = " ".join(PackedStringArray(_panther_textures.keys()))
	if _panther_textures.size() < 6:
		reason = "Panther showed only %d textures" % _panther_textures.size()
	elif _clouseau_textures.size() < 6:
		reason = "Clouseau showed only %d textures" % _clouseau_textures.size()
	elif not paths.contains("/roll/"):
		reason = "no roll frame seen"
	elif not paths.contains("/slide/"):
		reason = "no slide frame seen"
	if reason == "":
		print("ANIM PREVIEW: PASS")
		get_tree().quit(0)
	else:
		print("ANIM PREVIEW: FAIL ", reason)
		get_tree().quit(1)
