class_name CharacterInput
extends Node
## Where a character gets its intent from. This base gives no input (remote characters).
## Subclasses: LocalKeyboardInput (keys), ScriptedInput (tests, bots); NET-2 may add a network one.

## An ability key was pressed (slot 0..2). The character connects it to request_ability().
@warning_ignore("unused_signal")
signal ability_pressed(slot: int)
## The roll key was pressed. The character connects it to request_roll().
@warning_ignore("unused_signal")
signal roll_pressed
## The boost key was pressed. The character connects it to request_boost().
@warning_ignore("unused_signal")
signal boost_pressed


## Desired move direction, length 0..1.
func get_move_vector() -> Vector2:
	return Vector2.ZERO


## Key label for a slot, for the HUD ("1", ",", ...). "" if none.
func get_slot_key_label(_slot: int) -> String:
	return ""
