class_name EndCutscene
extends RefCounted
## Starts the end-of-round animation and tells the end screens how long to wait for it.
##
## - A catch (reason `caught`): CatchAnimation (the Inspector pounces, a cartoon fight cloud, handcuffs).
## - An escape (reason `escaped`): ExitAnimation (the exit mat slides open, the Panther rolls down a secret
##   passage in the floor).
## Other endings (time up, the other player left) have no animation.
## Match calls begin() on every computer when the match ends; the animations are visual only and are built
## from the synced positions, so nothing is sent over the network. The end banner and the network overlay's
## buttons wait until banner_ready() (the full-screen banner would hide the animation).

## Seconds the catch animation runs before the end banner may show.
const CATCH_TIME: float = 3.2
## Seconds the escape animation runs before the end banner may show.
const ESCAPE_TIME: float = 2.9

static var _start_msec: int = -1
static var _wait: float = 0.0


## A new match: nothing to wait for.
static func reset() -> void:
	_start_msec = -1
	_wait = 0.0


## The match ended with `reason`: start the animation (if there is one) in `match_node`.
static func begin(match_node: Match, reason: StringName) -> void:
	reset()
	if match_node == null:
		return
	match reason:
		MatchTypes.REASON_CAUGHT:
			if CatchAnimation.play(match_node) != null:
				_start(CATCH_TIME)
		MatchTypes.REASON_ESCAPED:
			if ExitAnimation.play(match_node) != null:
				_start(ESCAPE_TIME)


## True once the end screens may show (no animation, or it has played).
static func banner_ready() -> bool:
	if _start_msec < 0:
		return true
	return float(Time.get_ticks_msec() - _start_msec) / 1000.0 >= _wait


## The game stood still for `msec` (the Esc menu on one computer): the animation did too, so wait longer.
static func postpone(msec: int) -> void:
	if _start_msec >= 0:
		_start_msec += msec


static func _start(wait_seconds: float) -> void:
	_start_msec = Time.get_ticks_msec()
	_wait = wait_seconds
