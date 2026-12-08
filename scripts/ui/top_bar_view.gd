class_name TopBarView
extends Control
## The top of the match HUD in the "Pink Caper" style (docs/design/ui-style-guide.md, section 7): three dark
## PLATE plates with an INK outline, a hard shadow and PAPER text (Nunito 900 for words, Titan One for the timer).
##   left:   who you watch (a badge in the character's color + the player's name + the character), the round and
##           score of the series, a TAB key cap, and your effects under it as amber chips
##   middle: the match timer (AMBER, then DANGER and throbbing in the last 30 s)
##   right:  the diamond (a gem and "IN THE VAULT", or a blinking "STOLEN!")
## It only reads MatchState, LocalView and MatchSeries and draws itself every frame (MatchHud adds it).
## The static helpers `draw_box()` and `draw_text()` are shared by the other HUD views.

## Edge gap of the whole bar (px).
const MARGIN: float = UiPalette.M
const PLATE_HEIGHT: float = 60.0
const S_NAME: int = UiPalette.SIZE_HUD
const S_SMALL: int = UiPalette.SIZE_CAPTION
const S_TINY: int = UiPalette.SIZE_CAPTION
const S_TIMER: int = UiPalette.SIZE_HUD_VALUE
const LOW_TIME: float = 30.0
## From this many seconds left the timer is fully DANGER (AMBER at LOW_TIME).
const CRITICAL_TIME: float = 10.0
## Room kept free left of the timer plate: half its width plus a gap (px).
const TIMER_HALF_WIDTH: float = 120.0
## The hard shadow under a plate (px down).
const SHADOW: float = 4.0

static var _face: StyleBoxFlat
static var _shade: StyleBoxFlat

var _clock: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_clock += delta
	queue_redraw()


func _draw() -> void:
	_draw_left()
	_draw_timer()
	_draw_diamond()


# --- Left: the viewed player, the series, the effects ------------------------------------------------------

func _draw_left() -> void:
	var role: StringName = LocalView.view_role
	var color: Color = UiPalette.role_hud_color(role)
	var role_text: String = "PANTHER" if role == Roles.PANTHER else "CLOUSEAU"
	# The player's name first (the chosen name, the rival's, or PLAYER 1 / 2), the character after it.
	var main_text: String = role_text
	var sub_text: String = ""
	if MatchSeries.active:
		main_text = MatchSeries.display_name_of_player(MatchSeries.player_of_role(role))
		sub_text = role_text
	var black: Font = UiPalette.font(&"black")
	var main_w: float = _text_width(main_text, S_NAME, black)
	var sub_w: float = _text_width(sub_text, S_SMALL, black) if sub_text != "" else 0.0
	var series_text: String = ""
	if MatchSeries.active:
		series_text = "R%d  %s" % [MatchSeries.round_index, MatchSeries.score_text()]
	var series_w: float = _text_width(series_text, S_SMALL, black) if series_text != "" else 0.0
	var tab_w: float = _text_width("TAB", S_TINY, black) + UiPalette.M * 1.5 if LocalView.allow_switch else 0.0
	var badge: float = 26.0
	var pad: float = UiPalette.M + 2.0
	var gap: float = UiPalette.M
	var width: float = pad + badge + UiPalette.S + main_w \
			+ (UiPalette.S + sub_w if sub_text != "" else 0.0) \
			+ (gap * 2.0 + UiPalette.XS + series_w if series_text != "" else 0.0) \
			+ (gap + tab_w if tab_w > 0.0 else 0.0) + pad
	if MARGIN + width > size.x * 0.5 - TIMER_HALF_WIDTH and series_text != "":
		# Long names would run into the timer: keep only the score.
		series_text = "R%d  %d - %d" % [MatchSeries.round_index, MatchSeries.wins[0], MatchSeries.wins[1]]
		width += _text_width(series_text, S_SMALL, black) - series_w
		series_w = _text_width(series_text, S_SMALL, black)
	var rect := Rect2(MARGIN, MARGIN, width, PLATE_HEIGHT)
	draw_box(self, rect, UiPalette.PLATE)
	var x: float = rect.position.x + pad
	var mid_y: float = rect.position.y + PLATE_HEIGHT * 0.5
	# a badge in the character's color
	var tag := Rect2(x, mid_y - badge * 0.5, badge, badge)
	draw_box(self, tag, color, UiPalette.INK, 3, UiPalette.R_SM, 0.0)
	x += badge + UiPalette.S
	draw_text(self, black, Vector2(x, baseline_for(black, S_NAME, mid_y)), main_text, S_NAME, UiPalette.PAPER)
	x += main_w
	if sub_text != "":
		x += UiPalette.S
		draw_text(self, black, Vector2(x, baseline_for(black, S_SMALL, mid_y)), sub_text, S_SMALL, color)
		x += sub_w
	if series_text != "":
		x += gap
		draw_rect(Rect2(x, mid_y - 13.0, 3.0, 26.0), Color(UiPalette.PAPER, 0.35))
		x += gap + UiPalette.XS
		draw_text(self, black, Vector2(x, baseline_for(black, S_SMALL, mid_y)), series_text, S_SMALL, UiPalette.PAPER)
		x += series_w
	if tab_w > 0.0:
		x += gap
		_keycap(Vector2(x, mid_y), "TAB", tab_w)
	_draw_effects(Vector2(MARGIN, MARGIN + PLATE_HEIGHT + UiPalette.M), role)


## A key cap (PAPER, INK text) centered vertically on `at.y`, its left edge at `at.x`.
func _keycap(at: Vector2, text: String, width: float) -> void:
	var black: Font = UiPalette.font(&"black")
	var key := Rect2(at.x, at.y - 15.0, width, 30.0)
	draw_box(self, key, UiPalette.PAPER, UiPalette.INK, 3, UiPalette.R_SM, 3.0, UiPalette.LINE)
	draw_text(self, black, Vector2(key.position.x + (width - _text_width(text, S_TINY, black)) * 0.5,
			baseline_for(black, S_TINY, at.y - 1.0)), text, S_TINY, UiPalette.INK, 0)


## Amber chips for the effects on the viewed character (ROOTED, SLOWED...): INK text on AMBER.
func _draw_effects(origin: Vector2, role: StringName) -> void:
	var black: Font = UiPalette.font(&"black")
	var x: float = origin.x
	for effect_id: StringName in MatchState.get_effects(role):
		var label: String = String(effect_id).to_upper().replace("_", " ")
		var w: float = _text_width(label, S_TINY, black) + UiPalette.L
		var rect := Rect2(x, origin.y, w, 34.0)
		draw_box(self, rect, UiPalette.AMBER, UiPalette.INK, 3, UiPalette.R_PILL, 3.0)
		draw_text(self, black, Vector2(rect.position.x + UiPalette.L * 0.5, baseline_for(black, S_TINY, rect.get_center().y - 1.0)),
				label, S_TINY, UiPalette.INK, 0)
		x += w + UiPalette.S


# --- Middle: the timer ------------------------------------------------------------------------------------

func _draw_timer() -> void:
	var seconds: int = ceili(MatchState.time_left)
	@warning_ignore("integer_division")
	var text: String = "%d:%02d" % [seconds / 60, seconds % 60]
	var low: bool = MatchState.is_playing() and MatchState.time_left < LOW_TIME
	var titan: Font = UiPalette.font(&"display")
	var width: float = _text_width(text, S_TIMER, titan) + UiPalette.XL * 1.5
	var rect := Rect2((self.size.x - width) * 0.5, MARGIN, width, PLATE_HEIGHT)
	var color: Color = UiPalette.PAPER
	var fill: Color = UiPalette.PLATE
	var border: Color = UiPalette.INK
	if low:
		# AMBER at 30 s, DANGER from 10 s; the plate throbs with a heartbeat in the same color.
		var beat: float = 0.5 + 0.5 * sin(_clock * 7.0)
		color = UiPalette.AMBER.lerp(UiPalette.DANGER, clampf((LOW_TIME - MatchState.time_left) / (LOW_TIME - CRITICAL_TIME), 0.0, 1.0))
		border = color
		color = color.lerp(UiPalette.PAPER, 0.3 * beat)
		rect = rect.grow(3.0 * beat)
	draw_box(self, rect, fill, border)
	# Digits have no descender: center their cap height, not the whole line.
	var base: float = rect.get_center().y + titan.get_ascent(S_TIMER) * 0.36
	draw_text(self, titan, Vector2(rect.get_center().x - _text_width(text, S_TIMER, titan) * 0.5, base), text, S_TIMER, color, 8)


# --- Right: the diamond -----------------------------------------------------------------------------------

func _draw_diamond() -> void:
	var stolen: bool = MatchState.diamond_holder != &""
	var text: String = "STOLEN!" if stolen else "IN THE VAULT"
	var black: Font = UiPalette.font(&"black")
	var pad: float = UiPalette.M + 2.0
	var gem_w: float = 38.0
	var w: float = pad + gem_w + _text_width(text, S_NAME, black) + pad
	var rect := Rect2(size.x - MARGIN - w, MARGIN, w, PLATE_HEIGHT)
	var blink: bool = stolen and MatchState.phase != MatchTypes.Phase.ENDED and int(_clock * 3.0) % 2 == 0
	var fill: Color = UiPalette.DANGER if blink else UiPalette.PLATE
	var border: Color = UiPalette.DANGER if stolen else UiPalette.INK
	draw_box(self, rect, fill, border)
	var mid_y: float = rect.get_center().y
	_gem(Vector2(rect.position.x + pad + 14.0, mid_y + 1.0), 1.2 if not stolen else 1.1 + 0.12 * sin(_clock * 8.0))
	var color: Color = UiPalette.PAPER
	if stolen and not blink:
		color = UiPalette.AMBER
	draw_text(self, black, Vector2(rect.position.x + pad + gem_w, baseline_for(black, S_NAME, mid_y)), text, S_NAME, color)


## A small gem like the one on the pedestal.
func _gem(center: Vector2, scale_value: float) -> void:
	var s: float = scale_value
	var points := PackedVector2Array([
		center + Vector2(-5.0, -8.0) * s, center + Vector2(5.0, -8.0) * s, center + Vector2(10.0, -2.0) * s,
		center + Vector2(0.0, 9.0) * s, center + Vector2(-10.0, -2.0) * s,
	])
	var outline := points.duplicate()
	outline.append(points[0])
	draw_colored_polygon(points, UiPalette.GEM)
	draw_colored_polygon(PackedVector2Array([center + Vector2(-5.0, -8.0) * s, center + Vector2(0.0, -2.0) * s, center + Vector2(-10.0, -2.0) * s]), UiPalette.GEM_LIGHT)
	draw_polyline(outline, UiPalette.INK, 3.0)


# --- Drawing helpers --------------------------------------------------------------------------------------

## A rounded box with an outline and a hard (unblurred) shadow `shadow` px below it: the HUD's plate.
## Shared by the HUD views (it draws on `item`, which must be inside its draw callback).
static func draw_box(item: CanvasItem, rect: Rect2, fill: Color, border: Color = UiPalette.INK,
		border_width: int = UiPalette.OUTLINE, radius: int = UiPalette.R_MD, shadow: float = SHADOW,
		shadow_color: Color = Color(UiPalette.INK, 0.6)) -> void:
	if _face == null:
		_face = StyleBoxFlat.new()
		_face.anti_aliasing = true
		_shade = StyleBoxFlat.new()
		_shade.anti_aliasing = true
	if shadow > 0.0:
		_shade.bg_color = shadow_color
		_shade.set_corner_radius_all(radius)
		item.draw_style_box(_shade, Rect2(rect.position + Vector2(0.0, shadow), rect.size))
	_face.bg_color = fill
	_face.border_color = border
	_face.set_border_width_all(border_width)
	_face.set_corner_radius_all(radius)
	item.draw_style_box(_face, rect)


## Text with an INK outline (`outline` px, 0 = none); `at` is the left end of the baseline.
static func draw_text(item: CanvasItem, font: Font, at: Vector2, text: String, font_size: int, color: Color,
		outline: int = 0) -> void:
	if outline > 0:
		item.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline, UiPalette.INK)
	item.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


## The baseline that centers a line of text vertically on `mid_y`.
static func baseline_for(font: Font, font_size: int, mid_y: float) -> float:
	return mid_y + (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5


func _text_width(text: String, font_size: int, font: Font) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
