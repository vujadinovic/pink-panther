class_name SeriesDirector
extends Node
## Runs the series (MatchSeries) inside one match scene. Match adds it when a series is active.
##
## - Records the round result when the match ends (on every computer).
## - Host / local: NEXT_ROUND_DELAY after the end, starts the next round (swapped roles, a new map);
##   NEXT ROUND (host's end button) or R (local) goes at once. A decided series waits for NEW SERIES / R.
## - Local mode: each player keeps their keys when the roles swap (player 1 WASD + Space + I/O/P, player 2
##   arrows + Right Shift + , . /).
## - Adds the SeriesHud (round intro, score, series result).

## Seconds until the next round starts by itself (-1 = no timer: the round is on, or the series is decided).
var next_round_left: float = -1.0

var _match: Match
var _going: bool = false


func _ready() -> void:
	name = "SeriesDirector"
	add_to_group("series_director")
	_match = get_parent() as Match
	MatchState.match_ended.connect(_on_match_ended)
	if _match != null:
		_match.character_spawned.connect(_on_character_spawned)
	var hud := SeriesHud.new()
	hud.name = "SeriesHud"
	hud.director = self
	add_child(hud)


func _process(delta: float) -> void:
	if next_round_left < 0.0:
		return
	next_round_left = maxf(next_round_left - delta, 0.0)
	if next_round_left == 0.0 and _drives_series():
		go_next()


func _unhandled_input(event: InputEvent) -> void:
	# Local mode, after a round: R = the next round now (or a new series). During a round Match's own R
	# replays the round, which keeps the series as it is.
	if Net.is_networked() or MatchState.phase != MatchTypes.Phase.ENDED:
		return
	if event.is_action_pressed("restart"):
		get_viewport().set_input_as_handled()
		go_next()


## Host / local: start the next round (or a new series once this one is decided).
func go_next() -> void:
	if _going or not _drives_series():
		return
	_going = true
	next_round_left = -1.0
	if Net.is_networked():
		Net.request_rematch()  # Net asks MatchSeries for the next round's roles and map
		return
	MatchSeries.prepare_next_round()
	_open_local_round()


## Local mode: the whole game again from round 1, with the same first role and map (the Esc menu).
func restart_series() -> void:
	if _going or Net.is_networked():
		return
	_going = true
	next_round_left = -1.0
	MatchSeries.restart()
	_open_local_round()


## Local mode: replace the match scene with one for the series' current round.
func _open_local_round() -> void:
	MatchState.reset()
	var match_node := (load(Net.MATCH_SCENE) as PackedScene).instantiate() as Match
	match_node.start_view_role = String(MatchSeries.role_of_player(MatchSeries.view_player))
	get_tree().change_scene_to_node(match_node)


## True on the computer that decides when the next round starts (the host, or the local computer).
func _drives_series() -> bool:
	return not Net.is_networked() or Net.is_host()


func _on_match_ended(winner_role: StringName, reason: StringName) -> void:
	MatchSeries.record_round(winner_role, reason)
	# The timer also runs on the client, only to show the countdown (the host starts the round).
	next_round_left = -1.0 if MatchSeries.is_finished() else MatchSeries.NEXT_ROUND_DELAY


func _on_character_spawned(character: Character) -> void:
	if Net.is_networked():
		return  # over the network every player uses the "any" key set on their own computer
	_apply_local_keys.call_deferred(character)


## Local mode: give the character the key set of the player who plays it this round.
func _apply_local_keys(character: Character) -> void:
	if not is_instance_valid(character):
		return
	var wanted: String = "p1" if MatchSeries.player_of_role(character.role) == 0 else "p2"
	var current := character.input as LocalKeyboardInput
	if current != null and current.action_set == wanted:
		return
	var keyboard := LocalKeyboardInput.new()
	keyboard.action_set = wanted
	character.set_input(keyboard)
