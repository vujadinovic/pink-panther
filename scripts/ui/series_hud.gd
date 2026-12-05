class_name SeriesHud
extends CanvasLayer
## The series on screen (MatchSeries; SeriesDirector adds this layer to the match):
## - during the countdown: "ROUND 2", the map, who plays which character (roles swap every round);
## - during the round: a small score line under the view label (top left);
## - after the round: a strip at the top with the round winner, the series score and the next round.

const PANTHER_COLOR := Color("ff4fa8")
const CLOUSEAU_COLOR := Color("e2c08a")
const TEXT_COLOR := Color("f4e9d8")
const DARK := Color("1b1020")
## Seconds the round intro stays after "GO!".
const INTRO_AFTER_GO: float = 1.5

var director: SeriesDirector

var _score_label: Label
var _intro: PanelContainer
var _intro_round: Label
var _intro_map: Label
var _intro_roles: Label
var _intro_rule: Label
var _result: PanelContainer
var _result_title: Label
var _result_line: Label
var _result_hint: Label
var _intro_left: float = 0.0


func _ready() -> void:
	layer = 19  # above the match HUD and its end banner, below the network overlay (20)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_score_label = _label(28, TEXT_COLOR)
	_score_label.position = Vector2(24.0, 76.0)
	root.add_child(_score_label)

	# Round intro (top middle, above the countdown digits).
	_intro = _panel(Color(DARK, 0.82))
	_intro.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_intro.offset_left = -620.0
	_intro.offset_right = 620.0
	_intro.offset_top = 150.0
	root.add_child(_intro)
	var intro_box := VBoxContainer.new()
	intro_box.add_theme_constant_override("separation", 2)
	_intro.add_child(intro_box)
	_intro_round = _label(64, TEXT_COLOR, true)
	_intro_map = _label(30, Color(TEXT_COLOR, 0.8), true)
	_intro_roles = _label(40, TEXT_COLOR, true)
	_intro_rule = _label(26, Color(TEXT_COLOR, 0.75), true)
	for label: Label in [_intro_round, _intro_map, _intro_roles, _intro_rule]:
		intro_box.add_child(label)

	# Result strip (top of the screen, over the timer, while the end banner shows the round's winner).
	_result = _panel(Color(DARK, 0.92))
	_result.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_result.offset_bottom = 146.0
	root.add_child(_result)
	var result_box := VBoxContainer.new()
	result_box.add_theme_constant_override("separation", 0)
	result_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_result.add_child(result_box)
	_result_title = _label(50, TEXT_COLOR, true)
	_result_line = _label(28, Color(TEXT_COLOR, 0.85), true)
	_result_hint = _label(24, Color(TEXT_COLOR, 0.6), true)
	for label: Label in [_result_title, _result_line, _result_hint]:
		result_box.add_child(label)

	MatchState.phase_changed.connect(_on_phase_changed)
	_intro_left = INTRO_AFTER_GO


func _process(delta: float) -> void:
	var phase: int = MatchState.phase
	if phase == MatchTypes.Phase.PLAYING:
		_intro_left = maxf(_intro_left - delta, 0.0)
	_score_label.text = "ROUND %d   %s" % [MatchSeries.round_index, MatchSeries.score_text()]
	_score_label.visible = false  # the round and score are in the small top bar now (TopBarView)
	_intro.visible = phase == MatchTypes.Phase.IDLE or phase == MatchTypes.Phase.COUNTDOWN or (
			phase == MatchTypes.Phase.PLAYING and _intro_left > 0.0)
	_result.visible = phase == MatchTypes.Phase.ENDED
	if _intro.visible:
		_update_intro()
	if _result.visible:
		_update_result()


func _on_phase_changed(new_phase: int) -> void:
	if new_phase == MatchTypes.Phase.PLAYING:
		_intro_left = INTRO_AFTER_GO


func _update_intro() -> void:
	_intro_round.text = "ROUND %d" % MatchSeries.round_index
	_intro_map.text = "MAP: %s" % MapCatalog.get_map_name(MatchSeries.map_id).to_upper()
	if MatchSeries.round_index > 1:
		_intro_map.text += "     SCORE: %s" % MatchSeries.score_text()
	if MatchSeries.local_player() >= 0 and PlayerProfile.get_rival_name() != "":
		_intro_map.text += "     VS %s" % PlayerProfile.get_rival_name()
	var me: int = MatchSeries.local_player()
	if me >= 0:
		var role: StringName = MatchSeries.role_of_player(me)
		_intro_roles.text = "YOU ARE %s" % Roles.display_name(role).to_upper()
		_intro_roles.add_theme_color_override("font_color", _role_color(role))
	else:
		_intro_roles.text = "P1 (WASD): %s     P2 (ARROWS): %s" % [
			_short_name(MatchSeries.role_of_player(0)), _short_name(MatchSeries.role_of_player(1))]
		_intro_roles.add_theme_color_override("font_color", TEXT_COLOR)
	if MatchSeries.round_index == 1:
		_intro_rule.text = "Roles swap every round. Win 2 rounds in a row (once as each character) to win the game."
	elif MatchSeries.last_winner >= 0 and MatchSeries.streak == 1:
		_intro_rule.text = "%s won the last round: one more win takes the game." % MatchSeries.player_name(MatchSeries.last_winner)
	else:
		_intro_rule.text = "Roles swapped. Win 2 rounds in a row to win the game."


func _update_result() -> void:
	var me: int = MatchSeries.local_player()
	if MatchSeries.aborted:
		_result_title.text = "GAME OVER: THE OTHER PLAYER LEFT"
		_result_title.add_theme_color_override("font_color", TEXT_COLOR)
		_result_line.text = "Score: %s" % MatchSeries.score_text()
		_result_hint.text = ""
		return
	var winner: int = MatchSeries.last_winner
	var winner_role: StringName = MatchSeries.role_of_player(winner) if winner >= 0 else &""
	var color: Color = _role_color(winner_role) if winner >= 0 else TEXT_COLOR
	_result_title.add_theme_color_override("font_color", color)
	if MatchSeries.series_winner >= 0:
		if MatchSeries.series_winner == me:
			_result_title.text = "YOU WIN THE GAME!"
		elif me >= 0:
			_result_title.text = "%s WINS THE GAME" % MatchSeries.player_name(MatchSeries.series_winner)
		else:
			_result_title.text = "%s WINS THE GAME!" % MatchSeries.player_name(MatchSeries.series_winner)
		_result_line.text = "Two rounds in a row, as both characters.   Final score: %s" % MatchSeries.score_text()
		_result_hint.text = _hint("new game")
		return
	if winner < 0:
		_result_title.text = "ROUND %d OVER" % MatchSeries.round_index
	elif winner == me:
		_result_title.text = "YOU WIN ROUND %d" % MatchSeries.round_index
	elif me >= 0:
		_result_title.text = "%s WINS ROUND %d" % [MatchSeries.player_name(winner), MatchSeries.round_index]
	else:
		_result_title.text = "%s WINS ROUND %d" % [MatchSeries.player_name(winner), MatchSeries.round_index]
	var next_role: String = ""
	if winner >= 0:
		# Next round the winner plays the other character.
		next_role = "%s must win again as %s.   " % [
			"You" if winner == me else MatchSeries.player_name(winner).capitalize(),
			_short_name(Roles.other(winner_role))]
	_result_line.text = "%sScore: %s" % [next_role, MatchSeries.score_text()]
	var seconds: int = ceili(director.next_round_left) if director != null else 0
	_result_hint.text = "Round %d (roles swapped, new map) in %d s.   %s" % [
		MatchSeries.round_index + 1, maxi(seconds, 0), _hint("go now")]


## What starts the next round on this computer.
func _hint(action: String) -> String:
	if not Net.is_networked():
		return "R: %s" % action
	if Net.is_host():
		return "%s button: %s" % [MatchSeries.continue_label(), action]
	return "Waiting for the host..." if MatchSeries.is_finished() else ""


func _short_name(role: StringName) -> String:
	return "PANTHER" if role == Roles.PANTHER else "CLOUSEAU"


func _role_color(role: StringName) -> Color:
	return PANTHER_COLOR if role == Roles.PANTHER else CLOUSEAU_COLOR


func _label(font_size: int, color: Color, centered: bool = false) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", DARK)
	label.add_theme_constant_override("outline_size", 10)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _panel(color: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(14)
	style.content_margin_left = 28.0
	style.content_margin_right = 28.0
	style.content_margin_top = 12.0
	style.content_margin_bottom = 14.0
	panel.add_theme_stylebox_override("panel", style)
	return panel
