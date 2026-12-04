extends Node
## Authoritative match state (owner: LEAD). Filled in Phase 5; only the queries Character needs.


func can_move(_role: StringName) -> bool:
	return true


func can_act(_role: StringName) -> bool:
	return true


func get_speed_multiplier(_role: StringName) -> float:
	return 1.0
