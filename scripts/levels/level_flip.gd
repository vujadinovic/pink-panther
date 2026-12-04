extends LevelBase
## Prototype 3, "flip": a calm museum before the theft. Stealing the diamond
## switches on every laser and turret, speeds the cameras up (camera_boost) and
## calls the inspector.


func _ready() -> void:
	super()
	_set_traps(false)


func _on_diamond_stolen() -> void:
	super()
	_set_traps(true)


func _set_traps(on: bool) -> void:
	for laser: LaserTrap in get_lasers():
		laser.enabled = on
	for turret: LaserTurret in get_turrets():
		turret.enabled = on
