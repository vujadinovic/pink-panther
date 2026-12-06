class_name D1EndBanner
extends Control
## End-of-match screen in menu design 1's style (docs/dizajn1.png): the light museum wall with its
## laser beams washes over the game, and a white exhibit card shows the winner in a dashed frame,
## a pixel title in his color (pink for the Pink Panther, trench brown for the Inspector), the
## reason and "press R". Pixel confetti falls in the winner's colors.
## Works like EndBanner (scripts/ui/end_banner.gd), which it replaces in the match HUD: shows itself
## when MatchState.phase becomes ENDED and reads winner / end_reason every frame, so it is right on a
## network client too. Sits above the screen center; the network overlay's Rematch / Main menu
## buttons go below it.

const BANNER_SIZE := Vector2(1180.0, 420.0)
## Top of the card (px, on the 1080 px screen).
const BANNER_TOP: float = 150.0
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
## Confetti: { "pos": Vector2, "speed": float, "phase": float, "color": int }
var _confetti: Array[Dictionary] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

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
	_panel.position = Vector2((size.x - BANNER_SIZE.x) * 0.5, BANNER_TOP)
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
	# Darker than the accent: small text needs more contrast on white.
	_tag_label.add_theme_color_override("font_color", _accent.darkened(0.3))
	_title_label.text = str(TITLES.get(winner, "GAME OVER"))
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
	_place_subtitle()
	_place_subtitle.call_deferred()


## Under the title, which takes one or two lines (the title's size can lag one frame behind its text).
func _place_subtitle() -> void:
	var title_height: float = maxf(_title_label.size.y, _title_label.get_minimum_size().y)
	_subtitle_label.position = Vector2(TEXT_X, _title_label.position.y + title_height + 14.0)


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
