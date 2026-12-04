class_name Panther
extends Character
## The Panther character. Defaults only; behaviour is in Character.


func _init() -> void:
	role = &"panther"
	max_speed = 380.0
	# Half of the Panther's rolls are slides.
	roll_slide_chance = 0.5
