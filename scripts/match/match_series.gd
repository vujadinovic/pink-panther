class_name MatchSeries
extends RefCounted
## A series of rounds between the same two players (one game = one series).
##
## The two players swap roles every round (Panther <-> Clouseau) and every round is played on a
## different map. A player wins the series by winning TWO ROUNDS IN A ROW, so once with each character
## ("win by two": a 1-1 tie goes on until someone wins twice in a row).
##
## Players: 0 and 1. Over the network player 0 is the host and player 1 the client. On one computer
## player 0 sits at WASD + Space + I/O/P and player 1 at the arrows + Right Shift + , . / (they keep their
## keys when the roles swap; see SeriesDirector).
##
## Static state (like MapCatalog) so it survives the scene change between rounds. Only the host (or the
## one local computer) advances the series; the client gets it from the host with every round (Net).
## Off by default: a match scene opened without start() (tests, `godot -- local`) is a single match.

## Next round: this many seconds after a round ends (unless someone presses NEXT ROUND / R first).
## (9 s: the end animation plays for about 3 s first, then the end screen shows for 6 s.)
const NEXT_ROUND_DELAY: float = 9.0

## True while a series runs (a match started from the menu).
static var active: bool = false
## 1, 2, 3, ...
static var round_index: int = 1
## The role player 0 plays in round 1 (the host's / player 1's choice in the menu).
static var first_role: StringName = Roles.PANTHER
## The map of the current round (also MapCatalog.selected_id while the series runs).
static var map_id: String = MapCatalog.DEFAULT_ID
## The map of round 1 (the menu's choice).
static var first_map_id: String = MapCatalog.DEFAULT_ID
## Maps played since the last time every map was used (no repeats until all were played).
static var played_maps: Array[String] = []
## Rounds won by player 0 and player 1.
static var wins: Array[int] = [0, 0]
## Who won the last round (-1 = nobody yet), and how many rounds in a row.
static var last_winner: int = -1
static var streak: int = 0
## The series winner (-1 = not decided).
static var series_winner: int = -1
## True when the series ended because a player left.
static var aborted: bool = false
## True after the current round's result was recorded (the next round has not started yet).
static var round_done: bool = false
## One entry per finished round: {round, map_id, winner (player), winner_role, reason}.
static var history: Array[Dictionary] = []
## Local mode: which player's view (camera, fog, HUD) is shown first in every round.
static var view_player: int = 0


## Start a new series. `player0_role` = the role player 0 plays in round 1, `start_map` = round 1's map
## (the standard map instead if it is unknown or a locked paid map).
static func start(player0_role: StringName, start_map: String) -> void:
	active = true
	first_role = player0_role
	var playable: bool = MapCatalog.has_map(start_map) and not MapCatalog.is_locked(start_map)
	first_map_id = start_map if playable else MapCatalog.DEFAULT_ID
	view_player = 0
	_reset_rounds()


## Local mode (one computer): player 1 (WASD) is the Panther in round 1, on the menu's map. `view_role`
## = whose view is shown first (it follows that player when the roles swap).
static func start_local(view_role: StringName) -> void:
	start(Roles.PANTHER, MapCatalog.selected_id)
	view_player = player_of_role(view_role)


## Back to round 1 with the same players and the same first role and map (NEW SERIES).
static func restart() -> void:
	if active:
		_reset_rounds()


## End the series (left the session, back to the menu). Net.go_to_menu() puts round 1's map back in
## the menu's picker.
static func stop() -> void:
	active = false
	round_done = false


static func _reset_rounds() -> void:
	round_index = 1
	wins = [0, 0]
	last_winner = -1
	streak = 0
	series_winner = -1
	aborted = false
	round_done = false
	history.clear()
	map_id = first_map_id
	played_maps = [map_id]
	MapCatalog.selected_id = map_id


static func is_finished() -> bool:
	return active and (series_winner >= 0 or aborted)


## The role a player (0 / 1) has in the current round. Roles swap every round.
static func role_of_player(player: int) -> StringName:
	var role: StringName = first_role if player == 0 else Roles.other(first_role)
	return role if round_index % 2 == 1 else Roles.other(role)


## The player (0 / 1) who plays a role in the current round.
static func player_of_role(role: StringName) -> int:
	return 0 if role_of_player(0) == role else 1


## The player on this computer: 0 = host, 1 = client, -1 = local mode (both players here).
static func local_player() -> int:
	if not Net.is_networked():
		return -1
	return 0 if Net.is_host() else 1


## "YOU" and the rival's name (or "RIVAL") over the network, "PLAYER 1" / "PLAYER 2" on one computer.
static func player_name(player: int) -> String:
	var me: int = local_player()
	if me >= 0:
		if player == me:
			return "YOU"
		var rival: String = PlayerProfile.get_rival_name()
		return rival if rival != "" else "RIVAL"
	return "PLAYER %d" % (player + 1)


## The name shown for a player in the HUD: the chosen name of the player at this computer, the rival's name sent over
## the network, or PLAYER 1 / PLAYER 2 on one computer (player 1 uses the chosen name there too, if there is one).
static func display_name_of_player(player: int) -> String:
	var me: int = local_player()
	if me >= 0:
		if player == me:
			return PlayerProfile.get_display_name()
		var rival: String = PlayerProfile.get_rival_name()
		return rival if rival != "" else "RIVAL"
	if player == 0 and PlayerProfile.get_player_name() != "":
		return PlayerProfile.get_display_name()
	return "PLAYER %d" % (player + 1)



## Record the result of the current round (once per round). Called on every computer when the match
## ends; the host's copy wins anyway (it is sent with the next round).
static func record_round(winner_role: StringName, reason: StringName) -> void:
	if not active or round_done or is_finished():
		return
	round_done = true
	if reason == MatchTypes.REASON_DISCONNECT:
		aborted = true
		return
	if winner_role != Roles.PANTHER and winner_role != Roles.CLOUSEAU:
		return
	var winner: int = player_of_role(winner_role)
	wins[winner] += 1
	streak = streak + 1 if winner == last_winner else 1
	last_winner = winner
	history.append({
		"round": round_index, "map_id": map_id, "winner": winner,
		"winner_role": winner_role, "reason": reason,
	})
	if streak >= 2:
		series_winner = winner


## Host / local: after a round, go on: the next round (swapped roles, a new map), or round 1 of a new
## series when this one is decided. Does nothing while the round is still being played.
static func prepare_next_round() -> void:
	if not active or not round_done:
		return
	if is_finished():
		_reset_rounds()
		return
	round_index += 1
	round_done = false
	map_id = pick_next_map()
	played_maps.append(map_id)
	MapCatalog.selected_id = map_id


## The next round's map: a random unlocked map not played yet in this cycle, never the current one.
static func pick_next_map() -> String:
	var all_ids: Array[String] = []
	for entry: Dictionary in MapCatalog.list_playable_maps():
		all_ids.append(String(entry["id"]))
	var candidates: Array[String] = []
	for id: String in all_ids:
		if id not in played_maps:
			candidates.append(id)
	if candidates.is_empty():
		# Every map was played: start a new cycle (still not the map just played).
		played_maps.clear()
		for id: String in all_ids:
			if id != map_id:
				candidates.append(id)
	if candidates.is_empty():
		return map_id  # only one map exists
	return candidates[randi() % candidates.size()]


## The text of the button that goes on after a round.
static func continue_label() -> String:
	return "NEW SERIES" if is_finished() else "NEXT ROUND"


## The score: "YOU  1 - 0  RIVAL" (network) or "PLAYER 1  1 - 0  PLAYER 2" (one computer).
static func score_text() -> String:
	return "%s  %d - %d  %s" % [player_name(0), wins[0], wins[1], player_name(1)]


# --- Network (the host sends its series to the client with every round) --------------------

static func to_dict() -> Dictionary:
	return {
		"active": active, "round_index": round_index, "first_role": first_role, "map_id": map_id,
		"first_map_id": first_map_id, "played_maps": played_maps.duplicate(), "wins": wins.duplicate(),
		"last_winner": last_winner, "streak": streak, "series_winner": series_winner,
		"aborted": aborted, "round_done": round_done, "history": history.duplicate(true),
	}


static func from_dict(data: Dictionary) -> void:
	active = bool(data.get("active", false))
	round_index = int(data.get("round_index", 1))
	first_role = StringName(data.get("first_role", Roles.PANTHER))
	map_id = String(data.get("map_id", MapCatalog.DEFAULT_ID))
	first_map_id = String(data.get("first_map_id", map_id))
	played_maps.assign(data.get("played_maps", []))
	wins.assign(data.get("wins", [0, 0]))
	last_winner = int(data.get("last_winner", -1))
	streak = int(data.get("streak", 0))
	series_winner = int(data.get("series_winner", -1))
	aborted = bool(data.get("aborted", false))
	round_done = bool(data.get("round_done", false))
	history.assign(data.get("history", []))
