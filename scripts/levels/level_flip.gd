extends LevelBase
## Prototype 3, "flip": a calm room before the theft. Stealing the diamond turns
## the light red, speeds up the camera and switches on the corridor lasers.

## Camera speed multiplier after the theft.
@export_range(1.0, 5.0, 0.1) var alert_speed_multiplier: float = 2.4
## Time the camera takes to spin up (a short mercy window).
@export_range(0.0, 3.0, 0.05, "suffix:s") var spin_up_time: float = 0.8

@onready var _camera: SecurityCamera = $World/SecurityCamera
@onready var _light: AlertLight = $AlertLight
@onready var _alarm: PlaceholderAlarm = $Alarm
@onready var _world: Node2D = $World


## The corridor lasers (every LaserTrap placed in World).
func get_lasers() -> Array[LaserTrap]:
	var lasers: Array[LaserTrap] = []
	for child: Node in _world.get_children():
		if child is LaserTrap:
			lasers.append(child as LaserTrap)
	return lasers


func _ready() -> void:
	super()
	for laser: LaserTrap in get_lasers():
		laser.enabled = false


func _on_diamond_stolen() -> void:
	super()
	_light.start()
	_alarm.sound()
	for laser: LaserTrap in get_lasers():
		laser.enabled = true
	if spin_up_time <= 0.0:
		_camera.speed_multiplier = alert_speed_multiplier
	else:
		create_tween().tween_property(_camera, "speed_multiplier", alert_speed_multiplier, spin_up_time)
