class_name SpeedUpAbility
extends Ability
## Clouseau's sprint (I): `speed_multiplier` for `duration` seconds. A local speed modifier on the owner's
## peer (the synced position carries it). It multiplies with the Enter boost and with slows. Every peer
## draws speed streaks behind him while it lasts (the streaks hide with him in the fog).

const MODIFIER_ID: StringName = &"speed_up"

## Speed multiplier while it lasts (1.4 = +40%).
@export var speed_multiplier: float = 1.4
## Seconds it lasts.
@export var duration: float = 2.1
@export var streak_color: Color = Color(1.0, 0.93, 0.6, 0.75)

## Seconds of streaks left (every peer).
var _streak_left: float = 0.0
var _phase: float = 0.0


func _init() -> void:
	ability_id = &"speed_up"
	display_name = "Speed Up"
	description = "Run 40% faster for 2.1 s. Stacks with the Enter boost."
	cooldown = 10.0
	hud_color = Color("e8b93a")


func _activate() -> void:
	character.add_speed_modifier(MODIFIER_ID, speed_multiplier, duration)
	_streak_left = duration


func _on_remote_activated() -> void:
	_streak_left = duration


func _process(delta: float) -> void:
	if _streak_left <= 0.0:
		return
	_streak_left = maxf(_streak_left - delta, 0.0)
	_phase += delta
	queue_redraw()


func get_hud_text() -> String:
	return "%.1f s" % _streak_left if _streak_left > 0.0 else ""


## Streaks behind him, against his move direction, only while he moves.
func _draw() -> void:
	if _streak_left <= 0.0 or character == null or character.move_speed < 20.0:
		return
	var back: Vector2 = -character.facing.normalized() if character.facing != Vector2.ZERO else Vector2.UP
	var side: Vector2 = back.orthogonal()
	var fade: float = clampf(_streak_left / 0.4, 0.0, 1.0)
	for i in 4:
		var t: float = fmod(_phase * 3.0 + i * 0.27, 1.0)
		var lateral: float = (float(i) - 1.5) * 9.0
		var start: Vector2 = Vector2(0.0, -28.0) + side * lateral + back * (14.0 + t * 30.0)
		var color: Color = streak_color
		color.a *= fade * (1.0 - t)
		draw_line(start, start + back * 22.0, color, 3.0)
