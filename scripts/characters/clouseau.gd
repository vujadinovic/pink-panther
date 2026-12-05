class_name Clouseau
extends Character
## Inspector Clouseau: catches the Panther by touching him. He rolls like the Panther (Space) and also
## has a +15% speed boost (Enter).

## Radius of the catch area (px). 36 = 0.56 tile.
@export var catch_radius: float = 36.0

@onready var _catch_area: Area2D = $CatchArea
@onready var _catch_shape: CollisionShape2D = $CatchArea/CollisionShape2D


func _init() -> void:
	role = &"clouseau"
	max_speed = 324.0  # 360 - 10% (2026-12-05)
	# Same roll as the Panther (Character defaults, no slides) plus the speed boost (Character.request_boost).
	boost_enabled = true


func _ready() -> void:
	super()
	var circle := CircleShape2D.new()
	circle.radius = catch_radius
	_catch_shape.shape = circle


func _physics_process(delta: float) -> void:
	super(delta)
	if not MatchState.is_playing():
		return
	# Every peer reports; only the authority judges.
	for body: Node2D in _catch_area.get_overlapping_bodies():
		if body.is_in_group(Roles.PANTHER):
			MatchState.report_catch()
			return
