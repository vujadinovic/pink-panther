class_name ABTelemetry
extends Node
## Logs what happens after the menu, for every arm, without touching the menu designs:
## a match opened (and how: local / host / join), a match ended (who won, why, how long),
## and the end of the launch. ABTest.ensure_started() adds one under the root (it survives scene
## changes); it exists only while logging is on.

var _matches_started: int = 0
var _matches_ended: int = 0
var _first_exposure_t: float = -1.0
var _session_logged: bool = false


func _ready() -> void:
	name = "ABTelemetry"
	process_mode = Node.PROCESS_MODE_ALWAYS
	MatchState.match_registered.connect(_on_match_registered)
	MatchState.match_ended.connect(_on_match_ended)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_log_session_end(&"window_closed")


func _exit_tree() -> void:
	_log_session_end(&"exit")


func _on_match_registered(_match_node: Node) -> void:
	_matches_started += 1
	var mode: String = "local"
	if Net.is_networked():
		mode = "host" if Net.is_host() else "join"
	ABTest.log_event(&"match_started", {
		"mode": mode,
		"map": MapCatalog.selected_id,
		"role": String(Net.get_local_role()),
		"index": _matches_started,
		"menu_shown": ABTest.get_exposure_count(ABConfig.MENU_EXPERIMENT),
		"since_first_exposure": _seconds_since_first_exposure(),
	})


func _on_match_ended(winner_role: StringName, reason: StringName) -> void:
	_matches_ended += 1
	var role: StringName = Net.get_local_role()
	var won: Variant = null  # local mode: both roles are on this computer
	if role != &"":
		won = winner_role == role
	ABTest.log_event(&"match_ended", {
		"winner": String(winner_role),
		"reason": String(reason),
		"duration": snappedf(MatchState.match_time, 0.01),
		"role": String(role),
		"won": won,
		"index": _matches_ended,
	})


## The menu router tells us when the menu was first shown.
func note_exposure() -> void:
	if _first_exposure_t < 0.0:
		_first_exposure_t = Time.get_ticks_msec() / 1000.0


func _seconds_since_first_exposure() -> float:
	if _first_exposure_t < 0.0:
		return -1.0
	return snappedf(Time.get_ticks_msec() / 1000.0 - _first_exposure_t, 0.01)


func _log_session_end(reason: StringName) -> void:
	if _session_logged:
		return
	_session_logged = true
	ABTest.log_event(&"session_end", {
		"reason": String(reason),
		"duration": snappedf(Time.get_ticks_msec() / 1000.0, 0.01),
		"matches_started": _matches_started,
		"matches_ended": _matches_ended,
	})
