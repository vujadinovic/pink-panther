extends LevelBase
## Prototype 5, "caught": after the theft, the camera in the second room cannot
## be avoided. When it spots the player: alarm, and the inspector comes out of a
## booth on the far side and hunts the player through the whole escape.
## The inspector's movement is TEMPORARY (see temp_chase_inspector.gd).

## Time between the sighting and the booth door opening.
@export_range(0.0, 5.0, 0.05, "suffix:s") var door_delay: float = 0.9

var is_triggered: bool = false

@onready var _trap_camera: SecurityCamera = $World/TrapCamera
@onready var _door: Door = $World/InspectorDoor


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
	_alarm.sound()
	hud.flash("SPOTTED!  The inspector is coming!", door_delay + 1.0)
	hud.set_objective("RUN! Reach the exit.")
	await _wait(door_delay)
	_door.open()
	# A few physics frames so the door's collision is really gone.
	await _wait(0.05)
	spawn_chaser(($BoothSpawn as Marker2D).position)
