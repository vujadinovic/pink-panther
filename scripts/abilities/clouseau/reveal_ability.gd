class_name RevealAbility
extends Ability
## Placeholder Clouseau ability: the Panther is visible through walls for a short time.
# TODO(ABIL-C): the real Clouseau abilities (docs/MULTIPLAYER_PLAN.md 6.3).

const RING_TIME: float = 0.4
## Radius of the ring at its end (px). 512 = 8 tiles.
const RING_RADIUS: float = 512.0

## Seconds the Panther stays revealed.
@export var reveal_time: float = 2.0

var _ring_left: float = 0.0


func _init() -> void:
	ability_id = &"reveal"
	display_name = "Magnifier"
	cooldown = 12.0
	hud_color = Color("e8d27a")


func _process(delta: float) -> void:
	if _ring_left > 0.0:
		_ring_left = maxf(_ring_left - delta, 0.0)
		queue_redraw()


func _activate() -> void:
	MatchState.request_effect(Roles.PANTHER, &"revealed", reveal_time, {MatchTypes.PARAM_REVEALED: true})
	_play_visuals()


func _on_remote_activated() -> void:
	_play_visuals()


func _play_visuals() -> void:
	character.get_visual().call("flash")
	_ring_left = RING_TIME
	queue_redraw()


func _draw() -> void:
	if _ring_left <= 0.0:
		return
	var t: float = 1.0 - _ring_left / RING_TIME
	draw_arc(Vector2.ZERO, RING_RADIUS * t, 0.0, TAU, 64, Color(hud_color, 1.0 - t), 6.0)
