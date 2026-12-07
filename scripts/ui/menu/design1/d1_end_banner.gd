class_name D1EndBanner
extends Control
## End-of-match screen in menu design 1's style (docs/dizajn1.png): the light museum wall with its
## laser beams washes over the game, and a white exhibit card shows the winner in a dashed frame,
## a pixel title in his color (pink for the Pink Panther, trench brown for the Inspector), the
## reason and "press R". Pixel confetti falls in the winner's colors.
## In a series (MatchSeries) the card is taller and also holds the series part: the round in the tag, the
## score with each player's name in the color of the character they played, what the result means and when
## the next round starts (texts from SeriesHud.banner_*). The decided game gets "PLAYER 1 WINS THE GAME!".
## Works like EndBanner (scripts/ui/end_banner.gd), which it replaces in the match HUD: shows itself
## when MatchState.phase becomes ENDED and reads winner / end_reason every frame, so it is right on a
## network client too. Sits above the screen center; the network overlay's Rematch / Main menu
## buttons go below it.

const BANNER_SIZE := Vector2(1180.0, 420.0)
## The card in a series (room for the score, the note and the next round). It ends above the network
## overlay's end buttons (y 690).
const SERIES_BANNER_SIZE := Vector2(1180.0, 530.0)
## The card (with the diamond on top of it) is centered on the screen; in a network game the card and the
## network overlay's end buttons under it are centered together. Height of the diamond above the card:
const DIAMOND_ABOVE: float = 98.0
## Room for the network overlay's end buttons under the card (gap + two 72 px buttons).
const NET_BUTTONS_SPACE: float = 190.0
const FRAME_RECT := Rect2(40.0, 40.0, 300.0, 340.0)
const TEXT_X: float = 384.0
const TEXT_W: float = 756.0
## How much of the game still shows through the museum wall (0 = none).
const SEE_THROUGH: float = 0.08
const TITLES: Dictionary = {
	Roles.PANTHER: "PINK PANTHER WINS!",
	Roles.CLOUSEAU: "THE INSPECTOR WINS!",
}
const TAGS: Dictionary = {
	&"escaped": "CASE FILE · DIAMOND GONE",
	&"caught": "CASE FILE · CAUGHT",
	&"time_up": "CASE FILE · TIME UP",
	&"disconnect": "CASE FILE · CLOSED",
}
const SUBTITLES: Dictionary = {
	&"escaped": "Escaped with the diamond!",
	&"caught": "Caught the thief red-handed!",
	&"time_up": "Time's up. The diamond is safe.",
	&"disconnect": "The other player left.",
}
const CONFETTI_COUNT: int = 70

var _shown_winner: StringName = &"-"
var _shown_reason: StringName = &"-"
var _clock: float = 0.0
var _accent: Color = D1Style.PINK
var _backdrop: D1Backdrop
var _confetti_layer: Control
var _panel: Panel
var _frame: Control
var _visual: Node2D
var _tag_label: Label
var _you_label: Label
var _title_label: Label
var _subtitle_label: Label
var _hint_label: Label
var _series_box: VBoxContainer
var _score_chip: PanelContainer
var _score_names: Array[Label] = []
var _score_label: Label
var _note_label: Label
var _series: bool = false
var _banner_size: Vector2 = BANNER_SIZE
## Confetti: { "pos": Vector2, "speed": float, "phase": float, "color": int }
var _confetti: Array[Dictionary] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	add_to_group("end_banner")

	_backdrop = D1Backdrop.new()
	_backdrop.modulate = Color(1.0, 1.0, 1.0, 1.0 - SEE_THROUGH)
	add_child(_backdrop)
	_confetti_layer = Control.new()
	_confetti_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_confetti_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confetti_layer.draw.connect(_draw_confetti)
	add_child(_confetti_layer)

	_panel = Panel.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.size = BANNER_SIZE
	_panel.pivot_offset = BANNER_SIZE * 0.5
	add_child(_panel)

	_frame = Control.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.position = FRAME_RECT.position
	_frame.size = FRAME_RECT.size
	_frame.draw.connect(_draw_frame)
	_panel.add_child(_frame)

	_tag_label = D1Style.label("", &"title", 28, D1Style.PINK, 1)
	_tag_label.position = Vector2(TEXT_X, 48.0)
	_panel.add_child(_tag_label)
	_you_label = D1Style.label("", &"title", 26, D1Style.WHITE, 1)
	_you_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_you_label.position = Vector2(BANNER_SIZE.x - 40.0 - 230.0, 36.0)
	_you_label.size = Vector2(230.0, 0.0)
	_panel.add_child(_you_label)
	_title_label = D1Style.label("", &"title", 64, D1Style.PINK)
	_title_label.position = Vector2(TEXT_X, 92.0)
	_title_label.size = Vector2(TEXT_W, 0.0)
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_label.add_theme_constant_override("line_spacing", -6)
	# A dark outline keeps the pink / brown letters sharp on the white card.
	_title_label.add_theme_color_override("font_outline_color", D1Style.INK)
	_title_label.add_theme_constant_override("outline_size", 8)
	_title_label.add_theme_color_override("font_shadow_color", Color(D1Style.INK, 0.35))
	_title_label.add_theme_constant_override("shadow_offset_x", 6)
	_title_label.add_theme_constant_override("shadow_offset_y", 6)
	_panel.add_child(_title_label)
	_subtitle_label = D1Style.label("", &"bold", 34, D1Style.INK)
	_subtitle_label.size = Vector2(TEXT_W, 0.0)
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel.add_child(_subtitle_label)
	# The reason sits under the title, which takes one or two lines.
	_title_label.resized.connect(_place_subtitle)
	_hint_label = D1Style.label("", &"title", 28, D1Style.INK, 1)
	_hint_label.position = Vector2(TEXT_X, BANNER_SIZE.y - 40.0 - 26.0)
	_panel.add_child(_hint_label)
	_build_series_part()

	# The diamond rests on top of the card, like on its pedestal in the menu.
	var diamond := D1Diamond.new()
	diamond.position = Vector2(BANNER_SIZE.x * 0.5 - 70.0, -104.0)
	diamond.size = Vector2(140.0, 110.0)
	_panel.add_child(diamond)

	for i in CONFETTI_COUNT:
		_confetti.append({
			"pos": Vector2(randf() * 1920.0, randf() * 1080.0),
			"speed": randf_range(70.0, 160.0),
			"phase": randf() * TAU,
			"color": i % 3,
		})


func _process(delta: float) -> void:
	var ended: bool = MatchState.phase == MatchTypes.Phase.ENDED
	if not ended:
		visible = false
		_shown_winner = &"-"
		return
	if not EndCutscene.banner_ready():
		return  # the catch / escape animation is still playing: the full-screen banner would hide it
	if not visible:
		visible = true
		_pop_in()
	if MatchState.winner != _shown_winner or MatchState.end_reason != _shown_reason:
		_show(MatchState.winner, MatchState.end_reason)
	_clock += delta
	_panel.position = Vector2((size.x - _banner_size.x) * 0.5, _card_top())
	if _series:
		_hint_label.text = SeriesHud.banner_hint(get_tree())
	if _visual != null:
		# A small happy bounce, in whole pixel steps.
		_visual.position = Vector2(FRAME_RECT.size.x * 0.5, FRAME_RECT.size.y - 22.0 - roundf(absf(sin(_clock * 3.0)) * 4.0) * 4.0)
	for c: Dictionary in _confetti:
		var pos: Vector2 = c["pos"]
		pos.y += float(c["speed"]) * delta
		pos.x += sin(_clock * 2.0 + float(c["phase"])) * 30.0 * delta
		if pos.y > size.y:
			pos = Vector2(randf() * size.x, -10.0)
		c["pos"] = pos
	_confetti_layer.queue_redraw()


func _show(winner: StringName, reason: StringName) -> void:
	_shown_winner = winner
	_shown_reason = reason
	_series = SeriesHud.banner_has_series()
	_banner_size = SERIES_BANNER_SIZE if _series else BANNER_SIZE
	_panel.size = _banner_size
	_panel.pivot_offset = _banner_size * 0.5
	_frame.size = Vector2(FRAME_RECT.size.x, _banner_size.y - FRAME_RECT.position.y * 2.0)
	_hint_label.position = Vector2(TEXT_X, _banner_size.y - 40.0 - 26.0)
	var panther_won: bool = winner == Roles.PANTHER
	_accent = D1Style.PINK if panther_won else D1Style.TRENCH
	_panel.add_theme_stylebox_override("panel", D1Style.box(D1Style.WHITE, D1Style.INK, 6.0, _accent))

	if _visual != null:
		_visual.queue_free()
	if panther_won:
		_visual = PantherVisual.new()
	else:
		_visual = ClouseauVisual.new()
	_visual.set("sprite_scale", 4.4)
	_visual.set("look_dir", Vector2.DOWN)
	_frame.add_child(_visual)
	_frame.queue_redraw()

	_tag_label.text = str(TAGS.get(reason, "CASE FILE"))
	if _series:
		_tag_label.text = _tag_label.text.replace("CASE FILE", SeriesHud.banner_round_text())
	# Darker than the accent: small text needs more contrast on white.
	_tag_label.add_theme_color_override("font_color", _accent.darkened(0.3))
	_title_label.text = str(TITLES.get(winner, "GAME OVER"))
	if _series and SeriesHud.banner_game_title() != "":
		_title_label.text = SeriesHud.banner_game_title()
	_title_label.add_theme_color_override("font_color", _accent)
	_subtitle_label.text = str(SUBTITLES.get(reason, ""))
	var local_role: StringName = Net.get_local_role() if Net.is_networked() else &""
	if local_role == &"":
		_you_label.visible = false
	else:
		var won: bool = local_role == winner
		_you_label.visible = true
		_you_label.text = "YOU WIN!" if won else "YOU LOSE"
		var chip: D1Box = D1Style.box(_accent if won else D1Style.INK, D1Style.INK, 4.0, D1Style.INK)
		chip.content_margin_top = 10.0
		chip.content_margin_bottom = 10.0
		_you_label.add_theme_stylebox_override("normal", chip)
	_hint_label.text = "" if Net.is_networked() else "PRESS R TO PLAY AGAIN"
	_series_box.visible = _series
	if _series:
		_fill_series_part()
	_place_subtitle()
	_place_subtitle.call_deferred()


## The card's top: the card (and the buttons under it over the network) centered on the screen.
func _card_top() -> float:
	var below: float = NET_BUTTONS_SPACE if Net.is_networked() else 0.0
	return roundf((size.y - DIAMOND_ABOVE - _banner_size.y - below) * 0.5 + DIAMOND_ABOVE)


## Where the network overlay puts its end buttons (y of the card's bottom edge).
func get_card_bottom() -> float:
	return _card_top() + _banner_size.y


## Under the title, which takes one or two lines (the title's size can lag one frame behind its text).
func _place_subtitle() -> void:
	var title_height: float = maxf(_title_label.size.y, _title_label.get_minimum_size().y)
	_subtitle_label.position = Vector2(TEXT_X, _title_label.position.y + title_height + 14.0)
	var subtitle_height: float = maxf(_subtitle_label.size.y, _subtitle_label.get_minimum_size().y)
	_series_box.position = Vector2(TEXT_X, _subtitle_label.position.y + subtitle_height + 16.0)
	if _series:
		# The hint sits at the bottom of the card, or under the note when the title took two lines.
		var box_end: float = _series_box.position.y + _series_box.get_combined_minimum_size().y
		_hint_label.position.y = maxf(_banner_size.y - 40.0 - 26.0, box_end + 14.0)


## The series part under the reason: a score chip and one line about the next round.
func _build_series_part() -> void:
	_series_box = VBoxContainer.new()
	_series_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_series_box.add_theme_constant_override("separation", 12)
	_series_box.size = Vector2(TEXT_W, 0.0)
	_series_box.visible = false
	_panel.add_child(_series_box)
	_score_chip = PanelContainer.new()
	_score_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_score_chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var chip: D1Box = D1Style.box(D1Style.BG, D1Style.INK, 4.0, D1Style.INK)
	chip.content_margin_left = 22.0
	chip.content_margin_right = 22.0
	chip.content_margin_top = 4.0
	chip.content_margin_bottom = 4.0
	_score_chip.add_theme_stylebox_override("panel", chip)
	_series_box.add_child(_score_chip)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 22)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_score_chip.add_child(row)
	for i in 2:
		_score_names.append(D1Style.label("", &"title", 28, D1Style.INK, 1))
	_score_label = D1Style.label("", &"title", 44, D1Style.INK)
	for label: Label in [_score_names[0], _score_label, _score_names[1]]:
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(label)
	_note_label = D1Style.label("", &"bold", 28, D1Style.INK)
	_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note_label.custom_minimum_size = Vector2(TEXT_W, 0.0)
	_series_box.add_child(_note_label)


func _fill_series_part() -> void:
	var score: Array = SeriesHud.banner_score()
	for i in 2:
		_score_names[i].text = str(score[i * 3])
		_score_names[i].add_theme_color_override("font_color", _ink_of(score[i * 3 + 2]))
	_score_label.text = "%d – %d" % [score[1], score[4]]
	_note_label.text = SeriesHud.banner_note()
	_hint_label.text = SeriesHud.banner_hint(get_tree())


## A role's color dark enough for text on the white card.
static func _ink_of(role: StringName) -> Color:
	return D1Style.PINK_DEEP if role == Roles.PANTHER else D1Style.TRENCH.darkened(0.3)


func _pop_in() -> void:
	_panel.scale = Vector2(0.7, 0.7)
	_panel.modulate = Color(1, 1, 1, 0)
	_backdrop.modulate.a = 0.0
	var tween: Tween = create_tween().set_parallel(true)
	tween.tween_property(_panel, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_panel, "modulate", Color.WHITE, 0.2)
	tween.tween_property(_backdrop, "modulate:a", 1.0 - SEE_THROUGH, 0.3)


## The dashed frame around the winner, in his color.
func _draw_frame() -> void:
	var s: Vector2 = _frame.size
	_frame.draw_rect(Rect2(Vector2.ZERO, s), Color(_accent, 0.12))
	var line: Color = Color(_accent, 0.6)
	var dash: float = 10.0
	var gap: float = 7.0
	var width: float = 4.0
	var x: float = 0.0
	while x < s.x:
		var len_x: float = minf(dash, s.x - x)
		_frame.draw_rect(Rect2(x, 0.0, len_x, width), line)
		_frame.draw_rect(Rect2(x, s.y - width, len_x, width), line)
		x += dash + gap
	var y: float = 0.0
	while y < s.y:
		var len_y: float = minf(dash, s.y - y)
		_frame.draw_rect(Rect2(0.0, y, width, len_y), line)
		_frame.draw_rect(Rect2(s.x - width, y, width, len_y), line)
		y += dash + gap


## Square pixel confetti: the winner's color, diamond blue and soft pink. It flips as it falls.
func _draw_confetti() -> void:
	var colors: Array[Color] = [_accent, D1Style.DIAMOND_DARK, D1Style.PINK_SOFT]
	for c: Dictionary in _confetti:
		var flip: float = absf(sin(_clock * 4.0 + float(c["phase"])))
		var w: float = 4.0 + roundf(flip * 2.0) * 3.0
		var pos: Vector2 = (c["pos"] as Vector2).round()
		_confetti_layer.draw_rect(Rect2(pos - Vector2(w * 0.5, 5.0), Vector2(w, 10.0)), colors[int(c["color"])])
