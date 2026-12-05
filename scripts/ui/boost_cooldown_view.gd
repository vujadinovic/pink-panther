class_name BoostCooldownView
extends RollCooldownView
## Clouseau's speed boost in the HUD (Enter): the same small icon with a cooldown sweep as the roll, a warm glow
## while the boost runs, and the key under it (ENTER, or L-SHIFT when WASD plays Clouseau on one computer).
## Shown only for a character with `boost_enabled`. Sits left of the roll icon.

const BOOST_ICON: Texture2D = preload("res://assets/ui/boost_icon.png")
const ACTIVE_GLOW := Color("ffb52e")


## Show the boost of this character (hidden for a character without one).
func bind(character: Character) -> void:
	super(character)
	visible = is_instance_valid(character) and character.boost_enabled


func get_total_time() -> float:
	if not is_instance_valid(_character):
		return 1.0
	return maxf(_character.boost_cooldown, 0.001)


func get_cooldown_left() -> float:
	if not is_instance_valid(_character):
		return 0.0
	return _character.get_boost_cooldown_left()


func _get_icon() -> Texture2D:
	return BOOST_ICON


func _get_caption() -> String:
	return "BOOST"


func _get_action_name() -> String:
	return "boost"


func _is_active() -> bool:
	return is_instance_valid(_character) and _character.is_boosting()
