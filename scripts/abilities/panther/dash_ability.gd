class_name DashAbility
extends Ability
## Example self-effect ability: a quick dash (roll or slide). Not in the loadout, because every
## character now rolls with Space (Character.request_roll).
# TODO(ABIL-P): the real Panther abilities (docs/MULTIPLAYER_PLAN.md 6.3).

## Speed at the start of the dash (px/s). 840 = 13 tiles/s.
@export var start_speed: float = 840.0
## Speed at the end of the dash (px/s). 320 = 5 tiles/s.
@export var end_speed: float = 320.0
## Seconds. With the speeds above it covers about 3 tiles.
@export var duration: float = 0.32
## Chance of the slide animation instead of the roll.
@export_range(0.0, 1.0) var slide_chance: float = 0.5


func _init() -> void:
	ability_id = &"dash"
	display_name = "Dash"
	cooldown = 3.0
	hud_color = Color("ff6fb5")


func can_activate() -> bool:
	return not character.is_forced_moving() and MatchState.can_move(character.role)


func _activate() -> void:
	var dir: Vector2 = character.get_move_input().normalized()
	if dir == Vector2.ZERO:
		dir = character.facing
	var anim_name: StringName = &"slide" if randf() < slide_chance else &"roll"
	character.start_forced_move(dir * start_speed, dir * end_speed, duration, anim_name)
