class_name EndBanner
extends Control
## End-of-match banner (part of the match HUD): pink when the Pink Panther wins, brown when
## Clouseau wins, with the winner's character standing next to the text. Shows itself when
## MatchState.phase becomes ENDED and reads winner / end_reason every frame, so it is right on a
## network client too (the snapshot may bring the winner a frame later than the phase).
## Sits above the screen center; the network overlay's Rematch / Main menu buttons go below it.

const PINK := Color("ff4fa8")
const BROWN := Color("9a6a36")
const TAN := Color("e2c08a")
const CREAM := Color("f4e9d8")
const DARK := Color("1b1020")
const BANNER_SIZE := Vector2(1180.0, 400.0)
## Top of the banner (px, on the 1080 px screen).
const BANNER_TOP: float = 150.0
const SUBTITLES: Dictionary = {
	&"escaped": "Escaped with the diamond!",
	&"caught": "Caught the Pink Panther red-handed!",
	&"time_up": "Time's up. The diamond is safe.",
	&"disconnect": "The other player left.",
}

var _shown_winner: StringName = &"-"
var _shown_reason: StringName = &"-"
var _clock: float = 0.0
var _dim: ColorRect
var _panel: Panel
var _visual: Node2D
var _you_label: Label
var _title_label: Label
var _subtitle_label: Label
var _hint_label: Label
## Sparkles: { "pos": Vector2, "speed": float, "phase": float }
var _sparkles: Array[Dictionary] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	_dim = ColorRect.new()
	_dim.color = Color(DARK, 0.55)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)

	_panel = Panel.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.size = BANNER_SIZE
	_panel.pivot_offset = BANNER_SIZE * 0.5
	_panel.draw.connect(_draw_sparkles)
	add_child(_panel)

	_you_label = _label(30, CREAM)
	_you_label.position = Vector2(370.0, 52.0)
	_panel.add_child(_you_label)
	_title_label = _label(54, PINK)
	_title_label.position = Vector2(370.0, 104.0)
	_panel.add_child(_title_label)
	_subtitle_label = _label(36, CREAM)
	_subtitle_label.position = Vector2(370.0, 196.0)
	_panel.add_child(_subtitle_label)
	_hint_label = _label(28, Color(CREAM, 0.7))
	_hint_label.position = Vector2(370.0, 300.0)
	_panel.add_child(_hint_label)

	for i in 26:
		_sparkles.append({
			"pos": Vector2(randf() * BANNER_SIZE.x, randf() * BANNER_SIZE.y),
			"speed": randf_range(20.0, 60.0),
			"phase": randf() * TAU,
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
		# A small happy bounce.
		_visual.position = Vector2(200.0, 352.0 - absf(sin(_clock * 3.0)) * 14.0)
	for s: Dictionary in _sparkles:
		var pos: Vector2 = s["pos"]
		pos.y -= float(s["speed"]) * delta
		if pos.y < 0.0:
			pos = Vector2(randf() * BANNER_SIZE.x, BANNER_SIZE.y)
		s["pos"] = pos
	_panel.queue_redraw()


func _show(winner: StringName, reason: StringName) -> void:
	_shown_winner = winner
	_shown_reason = reason
	var panther_won: bool = winner == Roles.PANTHER
	var accent: Color = PINK if panther_won else BROWN
	var text_color: Color = PINK.lightened(0.15) if panther_won else TAN

	var box := StyleBoxFlat.new()
	box.bg_color = accent.darkened(0.72)
	box.border_color = accent
	box.set_border_width_all(8)
	box.set_corner_radius_all(26)
	box.shadow_color = Color(accent, 0.5)
	box.shadow_size = 30
	_panel.add_theme_stylebox_override("panel", box)

	if _visual != null:
		_visual.queue_free()
	if panther_won:
		_visual = PantherVisual.new()
	else:
		_visual = ClouseauVisual.new()
	_visual.set("sprite_scale", 4.4)
	_visual.set("look_dir", Vector2.DOWN)
	_panel.add_child(_visual)

	var name_text: String = "THE PINK PANTHER" if panther_won else "INSPECTOR CLOUSEAU"
	_title_label.text = name_text + " WINS!"
	_title_label.add_theme_color_override("font_color", text_color)
	_subtitle_label.text = str(SUBTITLES.get(reason, ""))
	var local_role: StringName = Net.get_local_role() if Net.is_networked() else &""
	if local_role == &"":
		_you_label.text = ""
	else:
		_you_label.text = "YOU WIN!" if local_role == winner else "YOU LOSE"
	_hint_label.text = "" if Net.is_networked() else "R: play again"


func _pop_in() -> void:
	_panel.scale = Vector2(0.7, 0.7)
	_panel.modulate = Color(1, 1, 1, 0)
	_dim.modulate = Color(1, 1, 1, 0)
	var tween: Tween = create_tween().set_parallel(true)
	tween.tween_property(_panel, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_panel, "modulate", Color.WHITE, 0.2)
	tween.tween_property(_dim, "modulate", Color.WHITE, 0.3)


## Small rising sparkles in the winner's color behind the text.
func _draw_sparkles() -> void:
	var color: Color = PINK if _shown_winner == Roles.PANTHER else TAN
	for s: Dictionary in _sparkles:
		var twinkle: float = 0.5 + 0.5 * sin(_clock * 4.0 + float(s["phase"]))
		var pos: Vector2 = s["pos"]
		var r: float = 3.0 + twinkle * 3.0
		var c := Color(color, 0.25 + 0.45 * twinkle)
		_panel.draw_line(pos - Vector2(r, 0.0), pos + Vector2(r, 0.0), c, 2.0)
		_panel.draw_line(pos - Vector2(0.0, r), pos + Vector2(0.0, r), c, 2.0)


func _label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.size = Vector2(BANNER_SIZE.x - 400.0, 0.0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", DARK)
	label.add_theme_constant_override("outline_size", 12)
	return label
