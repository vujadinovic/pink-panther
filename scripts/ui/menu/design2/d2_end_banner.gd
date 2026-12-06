class_name D2EndBanner
extends Control
## End-of-match screen in menu design 2's "Pink Board" look (2026-12-06; was the dark "Case File").
## A white board: the winner's photo card on the left (the character bounces), the verdict on the
## right, and a stamp (ESCAPED / CAUGHT / TIME'S UP) that slams onto the board. Deep pink when the
## Pink Panther wins, red-brown when Clouseau wins. All text Montserrat, no faded text.
## Shows itself when MatchState.phase becomes ENDED and reads winner / end_reason every frame, so
## it is right on a network client too (the snapshot may bring the winner a frame later than the
## phase). Ends above y 650; the network overlay's Rematch / Main menu buttons go below it.

const SHEET_SIZE := Vector2(1100.0, 440.0)
## Top of the sheet (px, on the 1080 px screen).
const SHEET_TOP: float = 180.0
const CARD := Rect2(40.0, 38.0, 330.0, 364.0)
const PHOTO := Rect2(54.0, 52.0, 302.0, 250.0)
const TEXT_X: float = 420.0
const TEXT_WIDTH: float = 630.0
const TITLE_SIZE: int = 66
const CLOUSEAU_INK := Color("9a2a2a")
const SUBTITLES: Dictionary = {
	&"escaped": "Escaped with the diamond.",
	&"caught": "Caught the Pink Panther red-handed.",
	&"time_up": "Time's up. The diamond is safe.",
	&"disconnect": "The other player left the case.",
}
const STAMPS: Dictionary = {
	&"escaped": "ESCAPED",
	&"caught": "CAUGHT",
	&"time_up": "TIME'S UP",
	&"disconnect": "CASE DROPPED",
}

var _shown_winner: StringName = &"-"
var _shown_reason: StringName = &"-"
var _clock: float = 0.0
var _dim: ColorRect
var _sheet: Control
var _photo_clip: Control
var _visual: Node2D
var _tag_label: Label
var _name_label: Label
var _you_label: Label
var _title_label: Label
var _subtitle_label: Label
var _hint_label: Label
var _stamp: Label
var _photo_texture: GradientTexture2D
var _panther_won: bool = true


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	_dim = ColorRect.new()
	_dim.color = Color(D2Style.NIGHT, 0.72)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)

	_sheet = Control.new()
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.size = SHEET_SIZE
	_sheet.pivot_offset = SHEET_SIZE * 0.5
	_sheet.draw.connect(_draw_sheet)
	add_child(_sheet)

	_photo_clip = Control.new()
	_photo_clip.clip_contents = true
	_photo_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	D2Style.place(_photo_clip, PHOTO.position, PHOTO.size)
	_sheet.add_child(_photo_clip)

	_tag_label = D2Style.label("", D2Style.BLACK, 20, Color.WHITE, 1)
	D2Style.place(_tag_label, PHOTO.position + Vector2(10.0, 10.0))
	_sheet.add_child(_tag_label)
	_name_label = D2Style.label("", D2Style.BLACK, 32, D2Style.PINK_INK)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	D2Style.place(_name_label, Vector2(CARD.position.x, PHOTO.end.y + 22.0), Vector2(CARD.size.x, 40.0))
	_sheet.add_child(_name_label)

	var header := D2Style.label("ROUND OVER", D2Style.BLACK, 26, D2Style.PINK_INK, 1)
	D2Style.place(header, Vector2(TEXT_X, 42.0))
	_sheet.add_child(header)
	_you_label = D2Style.label("", D2Style.BLACK, 30, D2Style.PLUM, 1)
	D2Style.place(_you_label, Vector2(TEXT_X, 88.0))
	_sheet.add_child(_you_label)
	_title_label = D2Style.label("", D2Style.BLACK, TITLE_SIZE, D2Style.PINK_INK, -1)
	_title_label.add_theme_constant_override("line_spacing", -14)
	D2Style.place(_title_label, Vector2(TEXT_X - 3.0, 126.0), Vector2(TEXT_WIDTH, 0.0))
	_sheet.add_child(_title_label)
	_subtitle_label = D2Style.label("", D2Style.BOLD, 32, D2Style.PLUM)
	D2Style.place(_subtitle_label, Vector2(TEXT_X, 272.0))
	_sheet.add_child(_subtitle_label)
	_hint_label = D2Style.label("", D2Style.BLACK, 26, D2Style.PLUM_SOFT, 1)
	D2Style.place(_hint_label, Vector2(TEXT_X, 352.0))
	_sheet.add_child(_hint_label)

	_stamp = D2Style.label("", D2Style.BLACK, 46, D2Style.PINK_INK, 2)
	_stamp.z_index = 2
	_sheet.add_child(_stamp)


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
		_clock = 0.0
		_pop_in()
	if MatchState.winner != _shown_winner or MatchState.end_reason != _shown_reason:
		_show(MatchState.winner, MatchState.end_reason)
	_clock += delta
	_sheet.position = Vector2((size.x - SHEET_SIZE.x) * 0.5, SHEET_TOP)
	if _visual != null:
		# A small happy bounce inside the photo.
		_visual.position = Vector2(PHOTO.size.x * 0.5, PHOTO.size.y - 8.0 - absf(sin(_clock * 3.0)) * 12.0)


func _show(winner: StringName, reason: StringName) -> void:
	_shown_winner = winner
	_shown_reason = reason
	_panther_won = winner == Roles.PANTHER
	var ink: Color = D2Style.PINK_INK if _panther_won else CLOUSEAU_INK

	_photo_texture = D2Style.radial(Color("ffe3f0") if _panther_won else Color("fff1e6"),
			Color("ffadd3") if _panther_won else Color("f3cfb8"))
	_photo_texture.fill_to = Vector2(1.25, 0.45)
	if _visual != null:
		_visual.queue_free()
	if _panther_won:
		_visual = PantherVisual.new()
	else:
		_visual = ClouseauVisual.new()
	_visual.set("sprite_scale", 3.6)
	_visual.set("look_dir", Vector2.DOWN)
	_photo_clip.add_child(_visual)

	var tag_box := D2Style.box(D2Style.PINK_INK if _panther_won else Color("8a5a2e"), 8)
	tag_box.content_margin_left = 10.0
	tag_box.content_margin_right = 10.0
	tag_box.content_margin_top = 2.0
	tag_box.content_margin_bottom = 2.0
	_tag_label.add_theme_stylebox_override("normal", tag_box)
	_tag_label.text = "THE THIEF" if _panther_won else "THE INSPECTOR"
	_name_label.text = "PINK PANTHER" if _panther_won else "INSP. CLOUSEAU"
	_name_label.add_theme_color_override("font_color", ink)

	_title_label.text = ("THE PINK PANTHER" if _panther_won else "INSPECTOR CLOUSEAU") + "\nWINS!"
	_title_label.add_theme_color_override("font_color", ink)
	_fit_title()
	_subtitle_label.text = str(SUBTITLES.get(reason, ""))
	var local_role: StringName = Net.get_local_role() if Net.is_networked() else &""
	if local_role == &"":
		_you_label.text = ""
	else:
		_you_label.text = "YOU WIN!" if local_role == winner else "YOU LOSE"
		_you_label.add_theme_color_override("font_color", ink if local_role == winner else D2Style.INK)
	# Without "YOU WIN" the title moves up into its place.
	_title_label.position.y = (126.0 if _you_label.text != "" else 92.0) + (TITLE_SIZE - _title_label.get_theme_font_size("font_size")) * 0.5
	_hint_label.text = "" if Net.is_networked() else "[R]  PLAY AGAIN"

	_stamp.text = str(STAMPS.get(reason, "CLOSED"))
	_stamp.add_theme_color_override("font_color", ink)
	var stamp_box := D2Style.box(Color(1.0, 0.98, 0.94, 0.0), 10, ink, 8)
	stamp_box.content_margin_left = 22.0
	stamp_box.content_margin_right = 22.0
	stamp_box.content_margin_top = 2.0
	stamp_box.content_margin_bottom = 2.0
	_stamp.add_theme_stylebox_override("normal", stamp_box)
	_stamp.size = Vector2.ZERO
	var stamp_size: Vector2 = _stamp.get_combined_minimum_size()
	_stamp.size = stamp_size
	_stamp.pivot_offset = stamp_size * 0.5
	_stamp.position = Vector2(SHEET_SIZE.x - 44.0 - stamp_size.x, 346.0)
	_stamp.rotation_degrees = -7.0
	_slam_stamp()
	_sheet.queue_redraw()


## The title gets smaller until its longest line fits.
func _fit_title() -> void:
	var font: Font = _title_label.get_theme_font("font")
	var font_size: int = TITLE_SIZE
	for line: String in _title_label.text.split("\n"):
		while font_size > 30 and font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > TEXT_WIDTH:
			font_size -= 2
	_title_label.add_theme_font_size_override("font_size", font_size)


func _pop_in() -> void:
	_sheet.scale = Vector2(0.8, 0.8)
	_sheet.modulate = Color(1, 1, 1, 0)
	_dim.modulate = Color(1, 1, 1, 0)
	var tween: Tween = create_tween().set_parallel(true)
	tween.tween_property(_sheet, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_sheet, "modulate", Color.WHITE, 0.2)
	tween.tween_property(_dim, "modulate", Color.WHITE, 0.3)


## The stamp comes down hard a moment after the sheet appears.
func _slam_stamp() -> void:
	_stamp.scale = Vector2(2.2, 2.2)
	_stamp.modulate = Color(1, 1, 1, 0)
	var tween: Tween = create_tween()
	tween.tween_interval(0.45)
	tween.set_parallel(true)
	tween.tween_property(_stamp, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(_stamp, "modulate", Color(1, 1, 1, 0.9), 0.12)
	tween.set_parallel(false)
	tween.tween_property(_sheet, "position:y", SHEET_TOP + 6.0, 0.05)
	tween.tween_property(_sheet, "position:y", SHEET_TOP, 0.08)


func _draw_sheet() -> void:
	var area := Rect2(Vector2.ZERO, SHEET_SIZE)
	# The white board with a deep pink frame and a soft plum shadow.
	var board := D2Style.box(D2Style.PAPER, 28, D2Style.PINK_INK, 6)
	board.shadow_color = Color(D2Style.NIGHT, 0.45)
	board.shadow_size = 30
	board.shadow_offset = Vector2(0.0, 18.0)
	_sheet.draw_style_box(board, area)
	# A thin pink line after "ROUND OVER".
	_sheet.draw_line(Vector2(TEXT_X + 215.0, 58.0), Vector2(SHEET_SIZE.x - 44.0, 58.0), D2Style.PINK_SOFT, 3.0)
	# The winner's photo card.
	_sheet.draw_style_box(D2Style.box(Color.WHITE, 18, D2Style.PINK_SOFT, 3), CARD)
	if _photo_texture != null:
		_sheet.draw_texture_rect(_photo_texture, PHOTO, false)
