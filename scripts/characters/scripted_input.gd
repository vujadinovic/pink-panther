class_name ScriptedInput
extends CharacterInput
## Input set from code (tests, bots, the animation preview).

var move: Vector2 = Vector2.ZERO


func get_move_vector() -> Vector2:
	return move.limit_length(1.0)


## Press the roll key.
func press_roll() -> void:
	roll_pressed.emit()


## Press the boost key.
func press_boost() -> void:
	boost_pressed.emit()


## Press an ability key (slot 0..2).
func press(slot: int) -> void:
	ability_pressed.emit(slot)
