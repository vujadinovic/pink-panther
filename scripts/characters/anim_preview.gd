extends Node2D
## Shows every Panther and Clouseau animation in a loop.
## Autotest: godot --headless --fixed-fps 60 res://scenes/characters/anim_preview.tscn -- autotest

const CIRCLE_RADIUS: float = 160.0
const WALK_SPEED: float = 300.0
const WALK_END: float = 4.0
const ROLL_START: float = 5.0
const SLIDE_START: float = 5.5
const SPECIAL_TIME: float = 0.32
const SPECIAL_START_SPEED: float = 840.0
const SPECIAL_END_SPEED: float = 320.0
const LOOP_TIME: float = 6.0
const TEST_TIME: float = 7.0

var _time: float = 0.0
var _total: float = 0.0
var _autotest: bool = false
var _rolled: bool = false
var _slid: bool = false
var _inputs: Dictionary = {}  # Character -> ScriptedInput
var _panther_textures: Dictionary = {}
var _clouseau_textures: Dictionary = {}

@onready var _panther: Character = $Panther
@onready var _clouseau: Character = $Clouseau
@onready var _panther_home: Vector2 = $Panther.position
@onready var _clouseau_home: Vector2 = $Clouseau.position


func _ready() -> void:
	_autotest = "autotest" in OS.get_cmdline_user_args()
	for character: Character in [_panther, _clouseau]:
		var scripted := ScriptedInput.new()
		character.set_input(scripted)
		character.max_speed = WALK_SPEED
		_inputs[character] = scripted


func _draw() -> void:
	draw_rect(Rect2(-600, -350, 1200, 700), Color("2a2233"))


func _physics_process(delta: float) -> void:
	_time += delta
	_total += delta
	if _time >= LOOP_TIME:
		_restart_loop()
	_animate(_panther, _panther_home)
	_animate(_clouseau, _clouseau_home)
	if _time >= ROLL_START and not _rolled:
		_rolled = true
		_play_special(_panther, &"roll", Vector2.RIGHT)
		_play_special(_clouseau, &"roll", Vector2.RIGHT)
	if _time >= SLIDE_START and not _slid:
		_slid = true
		_play_special(_panther, &"slide", Vector2.LEFT)
		_play_special(_clouseau, &"roll", Vector2.LEFT)
	if _autotest:
		_collect()
		if _total >= TEST_TIME:
			_finish()


func _restart_loop() -> void:
	_time -= LOOP_TIME
	_rolled = false
	_slid = false
	_panther.position = _panther_home
	_clouseau.position = _clouseau_home


## Walk a circle around the home point, then stand still.
func _animate(character: Character, home: Vector2) -> void:
	var scripted: ScriptedInput = _inputs[character]
	if _time >= WALK_END:
		scripted.move = Vector2.ZERO
		return
	var angle: float = _time * WALK_SPEED / CIRCLE_RADIUS
	var wanted: Vector2 = home + Vector2(cos(angle), sin(angle)) * CIRCLE_RADIUS
	var tangent := Vector2(-sin(angle), cos(angle))
	# Steer back to the circle, so the path does not drift.
	scripted.move = (tangent + (wanted - character.position) / CIRCLE_RADIUS).normalized()


func _play_special(character: Character, anim_name: StringName, dir: Vector2) -> void:
	character.start_forced_move(dir * SPECIAL_START_SPEED, dir * SPECIAL_END_SPEED, SPECIAL_TIME, anim_name)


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
	var clouseau_paths: String = " ".join(PackedStringArray(_clouseau_textures.keys()))
	if _panther_textures.size() < 6:
		reason = "Panther showed only %d textures" % _panther_textures.size()
	elif _clouseau_textures.size() < 6:
		reason = "Clouseau showed only %d textures" % _clouseau_textures.size()
	elif not paths.contains("/roll/"):
		reason = "no roll frame seen"
	elif not paths.contains("/slide/"):
		reason = "no slide frame seen"
	elif not clouseau_paths.contains("/roll/"):
		reason = "no Clouseau roll frame seen"
	if reason == "":
		print("ANIM PREVIEW: PASS")
		get_tree().quit(0)
	else:
		print("ANIM PREVIEW: FAIL ", reason)
		get_tree().quit(1)
