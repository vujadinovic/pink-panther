class_name LevelBase
extends Node2D
## Base script of the first-level prototypes: the escape rules after the theft
## (red light, faster cameras, the inspector), keys and doors feedback, lockdown
## restart and Esc to the level select. R (restart) is handled by GameState.

const LEVEL_SELECT_PATH: String = "res://scenes/ui/level_select.tscn"
## TEMPORARY chaser until area C's inspector AI exists.
const CHASER: PackedScene = preload("res://scenes/levels/temp_chase_inspector.tscn")
## How close to a locked door E shows the "locked" message (px, ~2 tiles).
const DOOR_HINT_RANGE: float = 136.0
## Size of one tile (px). The inspector distance is shown in tiles ("m").
const TILE: float = 64.0

@export var level_title: String = "Prototype"
## One short line shown at the top of the screen.
@export var objective: String = "E: steal the diamond, then reach the exit"
## Shown instead of `objective` after the theft.
@export var escape_objective: String = "Reach the exit!"

@export_group("Rules")
## Old "3 hits = restart" rule. Off: the third detection is the lockdown (every
## guard hunts). On: it shows "LOCKDOWN" and restarts the level instead.
@export var restart_on_lockdown: bool = false
## How long the "LOCKDOWN" message stays before the restart.
@export_range(0.5, 10.0, 0.1, "suffix:s") var lockdown_restart_delay: float = 1.5

@export_group("Escape")
## All cameras turn this much faster after the theft.
@export_range(1.0, 5.0, 0.05) var camera_boost: float = 1.15
## The inspector comes after the player some time after the theft.
@export var chaser_after_theft: bool = true
## Head start after the theft.
@export_range(0.0, 60.0, 0.5, "suffix:s") var chaser_delay: float = 12.0
## Inspector speed with 0 detections (px/s). The player walks at 380 (5.9 tiles/s).
@export_range(80.0, 480.0, 1.0, "suffix:px/s") var chaser_speed: float = 160.0
## Extra inspector speed per detection (px/s): the tiers at 1 and 2 detections.
@export_range(0.0, 120.0, 1.0, "suffix:px/s") var chaser_speed_per_alarm: float = 32.0

var chaser: TempChaseInspector = null

## Seconds until the inspector appears; negative = no countdown running.
var _countdown: float = -1.0

@onready var hud: LevelHud = $LevelHud
@onready var _floor: TileMapLayer = $Floor
@onready var _world: Node2D = $World
@onready var _light: AlertLight = $AlertLight
@onready var _alarm: PlaceholderAlarm = $Alarm


func _ready() -> void:
	hud.set_title(level_title)
	hud.set_objective(objective)
	Events.diamond_stolen.connect(_on_diamond_stolen)
	Events.lockdown_started.connect(_on_lockdown_started)
	Events.game_won.connect(_on_game_won)
	Events.game_lost.connect(_on_game_lost)


func _physics_process(delta: float) -> void:
	if _countdown >= 0.0 and not GameState.is_game_over:
		_countdown -= delta
		if _countdown < 0.0:
			spawn_chaser(($InspectorSpawn as Marker2D).position)
		else:
			hud.set_threat("INSPECTOR IN %d" % ceili(_countdown))
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	if chaser != null:
		hud.set_threat("INSPECTOR  %d m" % roundi(chaser.global_position.distance_to(player.global_position) / TILE))
	if Input.is_action_just_pressed("interact"):
		_explain_locked_door(player.global_position)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		open_level_select()


func open_level_select() -> void:
	GameState.reset()
	get_tree().change_scene_to_file(LEVEL_SELECT_PATH)


func get_cameras() -> Array[SecurityCamera]:
	var result: Array[SecurityCamera] = []
	result.assign(_world.get_children().filter(func(n: Node) -> bool: return n is SecurityCamera))
	return result


## Static and moving lasers.
func get_lasers() -> Array[LaserTrap]:
	var result: Array[LaserTrap] = []
	result.assign(_world.get_children().filter(func(n: Node) -> bool: return n is LaserTrap))
	return result


func get_turrets() -> Array[LaserTurret]:
	var result: Array[LaserTurret] = []
	result.assign(_world.get_children().filter(func(n: Node) -> bool: return n is LaserTurret))
	return result


func get_doors() -> Array[Door]:
	var result: Array[Door] = []
	result.assign(_world.get_children().filter(func(n: Node) -> bool: return n is Door))
	return result


## Bring in the (temporary) inspector at a position in World.
func spawn_chaser(at: Vector2) -> void:
	if chaser != null:
		return
	_countdown = -1.0
	chaser = CHASER.instantiate() as TempChaseInspector
	var tiers: Array[float] = []
	for detections in GameState.MAX_DETECTIONS + 1:
		tiers.append(chaser_speed + chaser_speed_per_alarm * detections)
	chaser.speed_tiers = tiers
	chaser.position = at
	_world.add_child(chaser)
	chaser.setup(_floor)
	hud.flash("THE INSPECTOR IS HERE!", 2.0)


## Override in a level to change the rules after the theft (call super()).
func _on_diamond_stolen() -> void:
	hud.set_objective(escape_objective)
	_light.start()
	_alarm.sound()
	for camera: SecurityCamera in get_cameras():
		camera.speed_multiplier *= camera_boost
	if chaser_after_theft:
		_countdown = chaser_delay


func _explain_locked_door(at: Vector2) -> void:
	for door: Door in get_doors():
		var size := Vector2(door.size_tiles * Door.TILE)
		var rect := Rect2(door.global_position - Vector2(0.0, size.y), size).grow(DOOR_HINT_RANGE * 0.5)
		if not door.is_open and rect.has_point(at) and not GameState.has_key(StringName(door.color_name)):
			hud.flash("LOCKED: find the %s key" % door.color_name.to_upper(), 1.5)


## The third detection: lockdown, every guard hunts. With the old
## restart_on_lockdown option on, the level restarts instead.
func _on_lockdown_started() -> void:
	if not restart_on_lockdown:
		hud.flash("LOCKDOWN!  Everyone knows where you are!", 3.0)
		return
	hud.show_banner("LOCKDOWN!  Detected %d times. Restarting..." % GameState.MAX_ALARM)
	await _wait(lockdown_restart_delay)
	GameState.restart_level()


func _on_game_won() -> void:
	hud.show_banner("R: play again    Esc: level select")


func _on_game_lost(_reason: StringName) -> void:
	hud.show_banner("R: retry    Esc: level select")


## A delay that dies with the level (unlike SceneTree.create_timer).
func _wait(seconds: float) -> void:
	var timer := Timer.new()
	timer.one_shot = true
	timer.process_callback = Timer.TIMER_PROCESS_PHYSICS
	add_child(timer)
	timer.start(maxf(seconds, 0.01))
	await timer.timeout
	timer.queue_free()
