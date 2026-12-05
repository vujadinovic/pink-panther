class_name TopBarView
extends Control
## The top of the match HUD, small and in the game's pixel style: three little plates with a dark outline and the
## Silkscreen font instead of big floating labels.
##   left:   who you watch (a colored tag + name), the round and score of the series, and your effects under it
##   middle: the match timer (it turns red and throbs in the last 30 s)
##   right:  the diamond (a pixel gem, "IN THE VAULT" or a blinking "STOLEN!")
## It only reads MatchState, LocalView and MatchSeries and draws itself every frame (MatchHud adds it).

const FONT: Font = preload("res://assets/ui/fonts/silkscreen_bold.ttf")
const FONT_LIGHT: Font = preload("res://assets/ui/fonts/silkscreen_regular.ttf")
const OUTLINE := Color("1b1020")
const PLATE := Color(0.105, 0.063, 0.125, 0.78)
const PLATE_LIGHT := Color(1.0, 1.0, 1.0, 0.10)
const TEXT := Color("f4e9d8")
const MUTED := Color(0.957, 0.914, 0.847, 0.62)
const PANTHER_COLOR := Color("ff4fa8")
const CLOUSEAU_COLOR := Color("e2c08a")
const GEM := Color("7fe8ff")
const ALERT := Color("ff4f5a")
const AMBER := Color("ffc94a")
## The whole bar is 1.2x its first size (font sizes, plates, spacing).
const MARGIN: float = 17.0
const PLATE_HEIGHT: float = 46.0
const S_NAME: int = 20
const S_SMALL: int = 18
const S_TINY: int = 16
const S_TIMER: int = 36
const LOW_TIME: float = 30.0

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
	var color: Color = PANTHER_COLOR if role == Roles.PANTHER else CLOUSEAU_COLOR
	var role_text: String = Roles.display_name(role).to_upper()
	# The player's name first (the chosen name, the rival's, or PLAYER 1 / 2), the character after it.
	var main_text: String = role_text
	var sub_text: String = ""
	if MatchSeries.active:
		main_text = MatchSeries.display_name_of_player(MatchSeries.player_of_role(role))
		sub_text = role_text
	var main_w: float = _text_width(main_text, S_NAME, FONT)
	var sub_w: float = _text_width(sub_text, S_SMALL, FONT_LIGHT) if sub_text != "" else 0.0
	var series_text: String = ""
	if MatchSeries.active:
		series_text = "R%d  %s" % [MatchSeries.round_index, MatchSeries.score_text()]
	var series_w: float = _text_width(series_text, S_SMALL, FONT_LIGHT) if series_text != "" else 0.0
	var tab_w: float = 53.0 if LocalView.allow_switch else 0.0
	var width: float = 17.0 + 26.0 + main_w + (10.0 + sub_w if sub_text != "" else 0.0) \
			+ (22.0 + series_w if series_text != "" else 0.0) + (12.0 + tab_w if tab_w > 0.0 else 0.0) + 17.0
	var rect := Rect2(MARGIN, MARGIN, width, PLATE_HEIGHT)
	_plate(rect, PLATE)
	var x: float = rect.position.x + 17.0
	var mid_y: float = rect.position.y + PLATE_HEIGHT * 0.5
	# a colored tag (a little pixel badge in the role's color)
	var tag := Rect2(x, mid_y - 10.0, 19.0, 19.0)
	draw_rect(tag.grow(2.0), OUTLINE)
	draw_rect(tag, color)
	draw_rect(Rect2(tag.position, Vector2(19.0, 4.0)), color.lightened(0.35))
	draw_rect(Rect2(tag.position + Vector2(0.0, 15.0), Vector2(19.0, 4.0)), color.darkened(0.3))
	x += 26.0
	_text(main_text, Vector2(x, mid_y + 7.0), S_NAME, FONT, TEXT)
	x += main_w
	if sub_text != "":
		x += 10.0
		_text(sub_text, Vector2(x, mid_y + 6.0), S_SMALL, FONT_LIGHT, Color(color, 0.85))
		x += sub_w
	if series_text != "":
		x += 12.0
		draw_rect(Rect2(x, mid_y - 11.0, 2.0, 22.0), Color(TEXT, 0.25))
		x += 10.0
		_text(series_text, Vector2(x, mid_y + 6.0), S_SMALL, FONT_LIGHT, MUTED)
		x += series_w
	if tab_w > 0.0:
		x += 12.0
		var key := Rect2(x, mid_y - 11.0, tab_w - 5.0, 22.0)
		draw_rect(key.grow(2.0), OUTLINE)
		draw_rect(key, Color(1.0, 1.0, 1.0, 0.16))
		_text("TAB", Vector2(key.position.x + 7.0, key.position.y + 17.0), S_TINY, FONT, MUTED)
	_draw_effects(Vector2(MARGIN, MARGIN + PLATE_HEIGHT + 7.0), role)


## Small amber chips for the effects on the viewed character (ROOTED, SLOWED...).
func _draw_effects(origin: Vector2, role: StringName) -> void:
	var x: float = origin.x
	for effect_id: StringName in MatchState.get_effects(role):
		var label: String = String(effect_id).to_upper().replace("_", " ")
		var w: float = _text_width(label, S_TINY, FONT) + 19.0
		var rect := Rect2(x, origin.y, w, 29.0)
		_plate(rect, Color(0.25, 0.14, 0.05, 0.85), 2.0)
		_text(label, Vector2(rect.position.x + 9.0, rect.position.y + 21.0), S_TINY, FONT, AMBER)
		x += w + 7.0


# --- Middle: the timer ------------------------------------------------------------------------------------

func _draw_timer() -> void:
	var seconds: int = ceili(MatchState.time_left)
	@warning_ignore("integer_division")
	var text: String = "%d:%02d" % [seconds / 60, seconds % 60]
	var low: bool = MatchState.is_playing() and MatchState.time_left < LOW_TIME
	var font_size: int = S_TIMER
	var width: float = _text_width(text, font_size, FONT) + 43.0
	var rect := Rect2((self.size.x - width) * 0.5, MARGIN, width, PLATE_HEIGHT + 2.0)
	var color: Color = TEXT
	var plate_color: Color = PLATE
	if low:
		var beat: float = 0.5 + 0.5 * sin(_clock * 7.0)
		color = ALERT.lerp(Color.WHITE, 0.25 * beat)
		plate_color = Color(0.32, 0.06, 0.1, 0.85).lerp(Color(0.5, 0.08, 0.14, 0.9), beat)
	_plate(rect, plate_color)
	_text(text, Vector2(rect.position.x + 21.0, rect.position.y + rect.size.y * 0.5 + 13.0), font_size, FONT, color)


# --- Right: the diamond -----------------------------------------------------------------------------------

func _draw_diamond() -> void:
	var stolen: bool = MatchState.diamond_holder != &""
	var text: String = "STOLEN!" if stolen else "IN THE VAULT"
	var w: float = _text_width(text, S_NAME - 1, FONT) + 17.0 + 34.0 + 17.0
	var rect := Rect2(size.x - MARGIN - w, MARGIN, w, PLATE_HEIGHT)
	var blink: bool = stolen and MatchState.phase != MatchTypes.Phase.ENDED and int(_clock * 3.0) % 2 == 0
	_plate(rect, Color(0.32, 0.06, 0.1, 0.85) if blink else PLATE)
	var mid_y: float = rect.position.y + PLATE_HEIGHT * 0.5
	_gem(Vector2(rect.position.x + 17.0 + 14.0, mid_y + 1.0), 1.2 if not stolen else 1.1 + 0.12 * sin(_clock * 8.0))
	var color: Color = ALERT if stolen else MUTED
	_text(text, Vector2(rect.position.x + 17.0 + 34.0, mid_y + 7.0), S_NAME - 1, FONT, color)


## A small pixel gem like the one on the pedestal.
func _gem(center: Vector2, scale_value: float) -> void:
	var s: float = scale_value
	var points := PackedVector2Array([
		center + Vector2(-5.0, -8.0) * s, center + Vector2(5.0, -8.0) * s, center + Vector2(10.0, -2.0) * s,
		center + Vector2(0.0, 9.0) * s, center + Vector2(-10.0, -2.0) * s,
	])
	var outline := points.duplicate()
	outline.append(points[0])
	draw_colored_polygon(points, GEM)
	draw_colored_polygon(PackedVector2Array([center + Vector2(-5.0, -8.0) * s, center + Vector2(0.0, -2.0) * s, center + Vector2(-10.0, -2.0) * s]), GEM.lightened(0.55))
	draw_polyline(outline, OUTLINE, 3.0)


# --- Drawing helpers --------------------------------------------------------------------------------------

## A plate with a dark outline, notched corners (pixel look), a light top edge and a shaded bottom edge.
func _plate(rect: Rect2, fill: Color, notch: float = 3.0) -> void:
	draw_colored_polygon(_notched(rect, notch + 1.0), OUTLINE)
	var inner: Rect2 = rect.grow(-3.0)
	draw_colored_polygon(_notched(inner, notch - 1.0 if notch > 1.0 else 0.0), fill)
	draw_rect(Rect2(inner.position + Vector2(notch, 0.0), Vector2(inner.size.x - notch * 2.0, 2.0)), PLATE_LIGHT)
	draw_rect(Rect2(inner.position + Vector2(notch, inner.size.y - 2.0), Vector2(inner.size.x - notch * 2.0, 2.0)), Color(0.0, 0.0, 0.0, 0.25))


static func _notched(rect: Rect2, n: float) -> PackedVector2Array:
	var p: Vector2 = rect.position
	var e: Vector2 = rect.end
	if n <= 0.0:
		return PackedVector2Array([p, Vector2(e.x, p.y), e, Vector2(p.x, e.y)])
	return PackedVector2Array([
		p + Vector2(n, 0.0), Vector2(e.x - n, p.y), Vector2(e.x, p.y + n), Vector2(e.x, e.y - n),
		Vector2(e.x - n, e.y), Vector2(p.x + n, e.y), Vector2(p.x, e.y - n), Vector2(p.x, p.y + n),
	])


func _text_width(text: String, font_size: int, font: Font) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


func _text(text: String, at: Vector2, font_size: int, font: Font, color: Color) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, OUTLINE)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
