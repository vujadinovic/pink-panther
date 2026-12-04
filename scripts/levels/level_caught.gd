extends LevelBase
## Prototype 5, "caught": after the theft, the camera in the second room cannot
## be avoided. When it spots the player: alarm, red light, and the inspector
## comes in through the far door.
## The inspector's movement here is TEMPORARY (see temp_chase_inspector.gd).

const CHASER: PackedScene = preload("res://scenes/levels/temp_chase_inspector.tscn")

## Time between the sighting and the door opening.
@export_range(0.0, 5.0, 0.05, "suffix:s") var door_delay: float = 0.7
## Chaser speed at alarm level 0 (px/s). The player walks at 95.
@export_range(20.0, 120.0, 1.0, "suffix:px/s") var chaser_speed: float = 64.0
## Extra chaser speed per alarm level (px/s).
@export_range(0.0, 30.0, 1.0, "suffix:px/s") var chaser_speed_per_alarm: float = 5.0

var is_triggered: bool = false
var chaser: TempChaseInspector = null

@onready var _trap_camera: SecurityCamera = $World/TrapCamera
@onready var _door: Door = $World/InspectorDoor
@onready var _spawn: Marker2D = $InspectorSpawn
@onready var _light: AlertLight = $AlertLight
@onready var _alarm: PlaceholderAlarm = $Alarm
@onready var _floor: TileMapLayer = $Floor
@onready var _world: Node2D = $World


func _ready() -> void:
	super()
	# The second room is quiet until the diamond is gone.
	_trap_camera.enabled = false
	_trap_camera.sight_changed.connect(_on_trap_camera_sight_changed)


func _on_diamond_stolen() -> void:
	super()
	_trap_camera.enabled = true


func _on_trap_camera_sight_changed(is_seeing: bool) -> void:
	# Seeing is enough: rolling through with i-frames does not get you past.
	if is_seeing and not is_triggered:
		_trigger()


func _trigger() -> void:
	is_triggered = true
	_light.start()
	_alarm.sound()
	hud.show_banner("SPOTTED!  The inspector is coming!")
	hud.set_objective("RUN to the exit!")
	await _wait(door_delay)
	_door.open()
	# A few physics frames so the door's collision is really gone.
	await _wait(0.05)
	chaser = CHASER.instantiate() as TempChaseInspector
	chaser.base_speed = chaser_speed
	chaser.speed_per_alarm_level = chaser_speed_per_alarm
	chaser.position = _spawn.position
	_world.add_child(chaser)
	chaser.setup(_floor)
	await _wait(1.5)
	if not GameState.is_game_over:
		hud.show_banner("")


## A delay that dies with the level (unlike SceneTree.create_timer).
func _wait(seconds: float) -> void:
	var timer := Timer.new()
	timer.one_shot = true
	timer.process_callback = Timer.TIMER_PROCESS_PHYSICS
	add_child(timer)
	timer.start(maxf(seconds, 0.01))
	await timer.timeout
	timer.queue_free()
