class_name SeriesHud
extends CanvasLayer
## The series on screen (MatchSeries; SeriesDirector adds this layer to the match):
## - during the countdown and for a moment after GO: the round intro (RoundIntroView, the match HUD's pixel
##   style: the round, the score, who plays which character; roles swap every round);
## - during the round: the round and score are in the top bar (TopBarView);
## - after the round: the end banner (D1EndBanner / D2EndBanner) shows the series part in its card, with the
##   texts from the static banner_* functions below (the score, what happens next, how to go on).

## Seconds the round intro stays after "GO!".
const INTRO_AFTER_GO: float = 1.5

var director: SeriesDirector

var _intro: RoundIntroView
var _intro_left: float = 0.0


func _ready() -> void:
	layer = 19  # above the match HUD and its end banner, below the network overlay (20)
	_intro = RoundIntroView.new()
	_intro.name = "RoundIntro"
	add_child(_intro)
	MatchState.phase_changed.connect(_on_phase_changed)
	_intro_left = INTRO_AFTER_GO


func _process(delta: float) -> void:
	var phase: int = MatchState.phase
	if phase == MatchTypes.Phase.PLAYING:
		_intro_left = maxf(_intro_left - delta, 0.0)
	_intro.shown = phase == MatchTypes.Phase.IDLE or phase == MatchTypes.Phase.COUNTDOWN or (
			phase == MatchTypes.Phase.PLAYING and _intro_left > 0.0)


func _on_phase_changed(new_phase: int) -> void:
	if new_phase == MatchTypes.Phase.PLAYING:
		_intro_left = INTRO_AFTER_GO


# --- The series part of the end banners --------------------------------------------------------------------

## True when the end banner should show the series part.
static func banner_has_series() -> bool:
	return MatchSeries.active


## "ROUND 2".
static func banner_round_text() -> String:
	return "ROUND %d" % MatchSeries.round_index


## The banner's big title when the series is decided ("PLAYER 1 WINS THE GAME!"), else "" (the banner keeps
## its own title: the character who won the round).
static func banner_game_title() -> String:
	if MatchSeries.aborted or MatchSeries.series_winner < 0:
		return ""
	if MatchSeries.series_winner == MatchSeries.local_player():
		return "YOU WIN THE GAME!"
	return "%s WINS THE GAME!" % MatchSeries.display_name_of_player(MatchSeries.series_winner)


## One sentence under the score: what this result means for the series.
static func banner_note() -> String:
	if MatchSeries.aborted:
		return "The other player left. The game is over."
	if MatchSeries.series_winner >= 0:
		return "Two rounds in a row, as both characters."
	var winner: int = MatchSeries.last_winner
	if winner < 0:
		return "Roles swap for the next round."
	var who: String = "You" if winner == MatchSeries.local_player() \
			else MatchSeries.display_name_of_player(winner).capitalize()
	var next_role: String = "Panther" if MatchSeries.role_of_player(winner) == Roles.CLOUSEAU else "Clouseau"
	return "%s must win again, now as %s." % [who, next_role]


## How the game goes on from this computer ("ROUND 3 IN 6 S · PRESS R TO START NOW"); "" when nothing to say.
static func banner_hint(tree: SceneTree) -> String:
	if MatchSeries.aborted:
		return ""
	if MatchSeries.is_finished():
		if not Net.is_networked():
			return "PRESS R FOR A NEW GAME"
		return "" if Net.is_host() else "WAITING FOR THE HOST..."
	var series_director: SeriesDirector = null
	if tree != null:
		series_director = tree.get_first_node_in_group("series_director") as SeriesDirector
	var seconds: int = maxi(ceili(series_director.next_round_left), 0) if series_director != null else 0
	var next: String = "ROUND %d IN %d S" % [MatchSeries.round_index + 1, seconds]
	return next + "  ·  PRESS R TO START NOW" if not Net.is_networked() else next


## The two players' names, wins and the role each played this round: [name0, wins0, role0, name1, wins1, role1].
static func banner_score() -> Array:
	return [
		MatchSeries.display_name_of_player(0), MatchSeries.wins[0], MatchSeries.role_of_player(0),
		MatchSeries.display_name_of_player(1), MatchSeries.wins[1], MatchSeries.role_of_player(1),
	]
