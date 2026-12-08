class_name D3EndBanner
extends Control
## Design 3 ("Pink Caper") end-of-round card (docs/design/ui-style-guide.md, section 8).
## ONE centered SHEET_PANEL, at most 60 % of the screen width so the catch / escape animation stays
## visible around it: the round (tag), the result in Titan One in the winner's color, the reason, the
## series part (score chip with each name in its character's color, what the result means, the game
## winner) and the hint ("R" to play again, or the next round countdown). The winner of a decided
## series gets a small confetti burst (not with reduce motion).
## Same behavior as D1EndBanner / D2EndBanner: shows itself when MatchState.phase is ENDED and
## EndCutscene.banner_ready(), reads winner / end_reason every frame (right on a network client too),
## is in the group "end_banner" and tells the network overlay where its card ends (get_card_bottom())
## so the end buttons go right under it. In a network game the card and the buttons are centered together.

## The card's width (px on the 1920 canvas): 57 % of the screen, never more than MAX_SHARE of it.
const CARD_WIDTH: float = 1100.0
const MAX_SHARE: float = 0.6
## Room under the card for the network overlay's end buttons (gap + the 88 px primary button + air).
const NET_BUTTONS_SPACE: float = 160.0
const TITLES: Dictionary = {
	&"escaped": "PANTHER ESCAPED!",
	&"caught": "CAUGHT!",
	&"time_up": "TIME UP!",
	&"disconnect": "GAME OVER",
}
const REASONS: Dictionary = {
	&"escaped": "Escaped with the diamond!",
	&"caught": "Caught the thief red-handed!",
	&"time_up": "Time's up. The diamond is safe.",
	&"disconnect": "The other player left.",
}
const CONFETTI_COUNT: int = 70
const CONFETTI_LIFE: float = 2.6
const CONFETTI_GRAVITY: float = 900.0

var _shown_winner: StringName = &"-"
var _shown_reason: StringName = &"-"
var _series: bool = false
var _stage: Control
var _column: VBoxContainer
var _center: CenterContainer
var _spacer: Control
var _card: PanelContainer
var _tag_label: Label
var _you_chip: PanelContainer
var _you_label: Label
var _title_label: Label
var _reason_label: Label
var _series_box: VBoxContainer
var _score_names: Array[Label] = []
var _score_label: Label
var _note_label: Label
var _hint_row: HBoxContainer
var _hint_key: Label
var _hint_label: Label
var _confetti_layer: Control
## Confetti: { "pos": Vector2, "vel": Vector2, "spin": float, "angle": float, "color": Color, "age": float }
var _confetti: Array[Dictionary] = []


func _ready() -> void:
	UiTheme.apply(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	add_to_group("end_banner")

	# The stage is what pops in (scale); a container would reset the scale of its own children.
	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_stage)
	_column = VBoxContainer.new()
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.add_child(_column)
	_center = CenterContainer.new()
	_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_column.add_child(_center)
	_spacer = Control.new()
	_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.add_child(_spacer)
	_build_card()

	_confetti_layer = Control.new()
	_confetti_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_confetti_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confetti_layer.draw.connect(_draw_confetti)
	add_child(_confetti_layer)


func _build_card() -> void:
	_card = PanelContainer.new()
	_card.theme_type_variation = UiTheme.SHEET_PANEL
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center.add_child(_card)
	var box := VBoxContainer.new()
	box.theme_type_variation = UiTheme.TIGHT_BOX
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(box)

	# Top row: the round on the left, "YOU WIN!" / "YOU LOSE" (network) on the right.
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(top)
	_tag_label = UiTheme.label("", UiTheme.TAG_LABEL)
	_tag_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER  # everything else on the card is centered
	top.add_child(_tag_label)
	_you_chip = PanelContainer.new()
	_you_chip.theme_type_variation = UiTheme.CHIP_PANEL
	_you_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_you_chip.visible = false
	top.add_child(_you_chip)
	_you_label = UiTheme.label("", UiTheme.CAPTION_LABEL)
	_you_chip.add_child(_you_label)

	_title_label = UiTheme.label("", UiTheme.TITLE_LABEL)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_title_label)
	_reason_label = UiTheme.label("", UiTheme.MUTED_LABEL)
	_reason_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reason_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_reason_label)

	_series_box = VBoxContainer.new()
	_series_box.theme_type_variation = UiTheme.TIGHT_BOX
	_series_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_series_box.visible = false
	box.add_child(_series_box)
	_series_box.add_child(_make_gap())
	var chip := PanelContainer.new()
	chip.theme_type_variation = UiTheme.CHIP_PANEL
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_series_box.add_child(chip)
	var row := HBoxContainer.new()
	row.theme_type_variation = UiTheme.WIDE_ROW
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	chip.add_child(row)
	_score_names.append(UiTheme.label("", UiTheme.SUBHEADING_LABEL))
	_score_names.append(UiTheme.label("", UiTheme.SUBHEADING_LABEL))
	_score_label = UiTheme.label("", UiTheme.HEADING_LABEL)
	for label: Label in [_score_names[0], _score_label, _score_names[1]]:
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(label)
	_note_label = UiTheme.label("", &"")
	_note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_series_box.add_child(_note_label)

	box.add_child(_make_gap())
	_hint_row = HBoxContainer.new()
	_hint_row.theme_type_variation = UiTheme.TIGHT_BOX
	_hint_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(_hint_row)
	_hint_key = UiTheme.label("R", UiTheme.KEY_CAP_LABEL)
	_hint_row.add_child(_hint_key)
	_hint_label = UiTheme.label("", UiTheme.CAPTION_LABEL)
	_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint_row.add_child(_hint_label)


func _make_gap() -> Control:
	var gap := Control.new()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.custom_minimum_size.y = float(UiPalette.M)
	return gap


func _process(delta: float) -> void:
	var ended: bool = MatchState.phase == MatchTypes.Phase.ENDED
	if not ended:
		visible = false
		_shown_winner = &"-"
		_confetti.clear()
		return
	if not EndCutscene.banner_ready():
		return  # the catch / escape animation is still playing: the card would hide it
	if not visible:
		visible = true
		_card.custom_minimum_size.x = minf(CARD_WIDTH, size.x * MAX_SHARE)
		_pop_in()
	if MatchState.winner != _shown_winner or MatchState.end_reason != _shown_reason:
		_show(MatchState.winner, MatchState.end_reason)
	_spacer.custom_minimum_size.y = NET_BUTTONS_SPACE if Net.is_networked() else 0.0
	_stage.pivot_offset = Vector2(size.x * 0.5, _card_top() + _card.size.y * 0.5)
	if _series:
		_set_hint(SeriesHud.banner_hint(get_tree()), false)
	_update_confetti(delta)


func _show(winner: StringName, reason: StringName) -> void:
	_shown_winner = winner
	_shown_reason = reason
	_series = SeriesHud.banner_has_series()
	var role_color: Color = UiPalette.role_text_color(winner)

	_tag_label.text = SeriesHud.banner_round_text() if _series else "ROUND OVER"
	var title: String = str(TITLES.get(reason, "GAME OVER"))
	if _series and SeriesHud.banner_game_title() != "":
		title = SeriesHud.banner_game_title()
	_title_label.text = title
	_title_label.add_theme_color_override("font_color", role_color)
	_reason_label.text = str(REASONS.get(reason, ""))

	var local_role: StringName = Net.get_local_role() if Net.is_networked() else &""
	_you_chip.visible = local_role != &""
	if local_role != &"":
		var won: bool = local_role == winner
		_you_label.text = "YOU WIN!" if won else "YOU LOSE"
		_you_label.add_theme_color_override("font_color", UiPalette.GOOD_DEEP if won else UiPalette.DANGER_DEEP)

	_series_box.visible = _series
	if _series:
		var score: Array = SeriesHud.banner_score()
		for i in 2:
			_score_names[i].text = str(score[i * 3])
			_score_names[i].add_theme_color_override("font_color", UiPalette.role_text_color(score[i * 3 + 2]))
		_score_label.text = "%d – %d" % [score[1], score[4]]
		_note_label.text = SeriesHud.banner_note()
		_set_hint(SeriesHud.banner_hint(get_tree()), false)
	else:
		_set_hint("to play again" if not Net.is_networked() else "", true)
	if _series and not MatchSeries.aborted and MatchSeries.series_winner >= 0:
		_burst_confetti()


## The hint line. `with_key`: show the "R" key cap before it (single local match).
func _set_hint(text: String, with_key: bool) -> void:
	_hint_key.visible = with_key and text != ""
	_hint_label.text = text
	_hint_row.visible = text != ""


## The card's top edge in the banner's coordinates (the card is centered above the buttons' room).
func _card_top() -> float:
	return _center.position.y + maxf((_center.size.y - _card.size.y) * 0.5, 0.0)


## Where the network overlay puts its end buttons (viewport y of the card's bottom edge).
func get_card_bottom() -> float:
	return _card_top() + _card.size.y


func _pop_in() -> void:
	UiMotion.enter(_card, 0.0, true)
	if UiMotion.reduced():
		_stage.scale = Vector2.ONE
		return
	_stage.scale = Vector2(0.9, 0.9)
	var tw := UiMotion.tween(_stage, &"pop")
	tw.tween_property(_stage, "scale", Vector2.ONE, UiPalette.T_PANEL + 0.08) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Confetti (the winner of the series) ------------------------------------------------------

func _burst_confetti() -> void:
	if UiMotion.reduced():
		return
	_confetti.clear()
	var colors: Array[Color] = [UiPalette.PINK, UiPalette.AMBER, UiPalette.GEM, UiPalette.GOOD,
			UiPalette.TRENCH, UiPalette.PINK_SOFT]
	var origin := Vector2(size.x * 0.5, _card_top() + _card.size.y * 0.35)
	for i in CONFETTI_COUNT:
		var angle: float = randf_range(-PI * 0.95, -PI * 0.05)
		var speed: float = randf_range(350.0, 900.0)
		_confetti.append({
			"pos": origin + Vector2(randf_range(-300.0, 300.0), 0.0),
			"vel": Vector2.from_angle(angle) * speed,
			"spin": randf_range(-9.0, 9.0),
			"angle": randf() * TAU,
			"color": colors[i % colors.size()],
			"age": 0.0,
		})


func _update_confetti(delta: float) -> void:
	if _confetti.is_empty():
		return
	for c: Dictionary in _confetti:
		var vel: Vector2 = c["vel"]
		vel.y += CONFETTI_GRAVITY * delta
		vel.x *= 1.0 - minf(delta * 1.5, 1.0)
		c["vel"] = vel
		c["pos"] = (c["pos"] as Vector2) + vel * delta
		c["angle"] = float(c["angle"]) + float(c["spin"]) * delta
		c["age"] = float(c["age"]) + delta
	var alive: Array[Dictionary] = []
	for c: Dictionary in _confetti:
		if float(c["age"]) < CONFETTI_LIFE:
			alive.append(c)
	_confetti = alive
	_confetti_layer.queue_redraw()


func _draw_confetti() -> void:
	for c: Dictionary in _confetti:
		var color: Color = c["color"]
		color.a = clampf((CONFETTI_LIFE - float(c["age"])) / 0.6, 0.0, 1.0)
		var flip: float = absf(cos(float(c["age"]) * 7.0 + float(c["spin"])))
		_confetti_layer.draw_set_transform(c["pos"], float(c["angle"]), Vector2(1.0, 0.25 + 0.75 * flip))
		_confetti_layer.draw_rect(Rect2(Vector2(-9.0, -6.0), Vector2(18.0, 12.0)), color)
	_confetti_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
