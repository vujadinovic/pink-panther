class_name RoundIntroView
extends TopBarView
## The round intro (SeriesHud shows it in the countdown and for a moment after GO), in the match HUD's pixel
## style: the same dark plates with a notched outline and the Silkscreen font as the top bar (TopBarView).
##   ROUND 2            the round, with a pixel gem on each side
##   PLAYER 1  1 - 0  PLAYER 2      the series score, each name in the color of the character it plays now
##   [WASD] PLAYER 1  >  PANTHER   |   [ARROWS] PLAYER 2  >  CLOUSEAU      (one computer)
##   YOU ARE  > PANTHER                                                      (network)
## It drops in from above and fades out; `shown` says whether it should be on screen.

## Top of the plate (px, on the 1080 px screen); it ends above the countdown digits.
const TOP: float = 128.0
const S_ROUND: int = 58
const S_SCORE: int = 34
const S_NAME_ROW: int = 22
const S_ROLE: int = 28
const PAD: float = 34.0

## True while the intro should be on screen (SeriesHud sets it every frame).
var shown: bool = false
## 0 = hidden, 1 = fully in.
var _show: float = 0.0


func _process(delta: float) -> void:
	_clock += delta
	var target: float = 1.0 if shown else 0.0
	_show = move_toward(_show, target, delta * (5.0 if shown else 3.0))
	visible = _show > 0.0
	if visible:
		queue_redraw()


func _draw() -> void:
	if not MatchSeries.active:
		return
	var eased: float = ease(_show, -2.0)
	modulate.a = eased
	var drop: float = -36.0 * (1.0 - eased)
	var me: int = MatchSeries.local_player()

	var round_text: String = "ROUND %d" % MatchSeries.round_index
	var round_w: float = _text_width(round_text, S_ROUND, FONT)
	var score_parts: Array[String] = [
		MatchSeries.display_name_of_player(0), "%d - %d" % [MatchSeries.wins[0], MatchSeries.wins[1]],
		MatchSeries.display_name_of_player(1)]
	var score_w: float = _text_width(score_parts[0], S_NAME_ROW, FONT_LIGHT) + 26.0 \
			+ _text_width(score_parts[1], S_SCORE, FONT) + 26.0 + _text_width(score_parts[2], S_NAME_ROW, FONT_LIGHT)
	var roles_w: float = _roles_width(me)
	var width: float = maxf(maxf(round_w + 120.0, score_w), roles_w) + PAD * 2.0
	var height: float = 236.0
	var rect := Rect2((size.x - width) * 0.5, TOP + drop, width, height)
	_plate(rect, Color(PLATE, 0.9), 4.0)
	var cx: float = rect.get_center().x

	# ROUND 2, between two gems
	var y: float = rect.position.y + 70.0
	_text(round_text, Vector2(cx - round_w * 0.5, y), S_ROUND, FONT, TEXT)
	var bob: float = roundf(sin(_clock * 4.0) * 1.5) * 2.0
	_gem(Vector2(cx - round_w * 0.5 - 42.0, y - 21.0 + bob), 1.5)
	_gem(Vector2(cx + round_w * 0.5 + 42.0, y - 21.0 - bob), 1.5)

	# the score: names in the color of the character each player has this round
	y += 56.0
	var x: float = cx - score_w * 0.5
	for i in 3:
		var part: String = score_parts[i]
		if i == 1:
			_text(part, Vector2(x, y + 4.0), S_SCORE, FONT, TEXT)
			x += _text_width(part, S_SCORE, FONT) + 26.0
		else:
			var player: int = 0 if i == 0 else 1
			_text(part, Vector2(x, y), S_NAME_ROW, FONT_LIGHT, _role_color(MatchSeries.role_of_player(player)))
			x += _text_width(part, S_NAME_ROW, FONT_LIGHT) + 26.0

	# a dotted divider
	y += 24.0
	var dot_x: float = rect.position.x + PAD
	while dot_x < rect.end.x - PAD:
		draw_rect(Rect2(dot_x, y, 6.0, 3.0), Color(TEXT, 0.22))
		dot_x += 12.0

	# who plays what this round
	y += 48.0
	if me >= 0:
		_draw_you_are(cx, y, MatchSeries.role_of_player(me))
	else:
		var half: float = (width - PAD * 2.0) * 0.5
		_draw_player_role(rect.position.x + PAD + half * 0.5, y, 0, "WASD")
		draw_rect(Rect2(cx - 1.0, y - 30.0, 3.0, 38.0), Color(TEXT, 0.22))
		_draw_player_role(rect.position.x + PAD + half * 1.5, y, 1, "ARROWS")


## [KEYS] NAME  > ROLE, centered on center_x.
func _draw_player_role(center_x: float, baseline: float, player: int, keys: String) -> void:
	var w: float = _player_role_width(player, keys)
	var x: float = center_x - w * 0.5
	x = _keycap(keys, x, baseline) + 12.0
	var name_text: String = MatchSeries.display_name_of_player(player)
	_text(name_text, Vector2(x, baseline - 2.0), S_NAME_ROW, FONT_LIGHT, MUTED)
	x += _text_width(name_text, S_NAME_ROW, FONT_LIGHT) + 12.0
	_role_tag(MatchSeries.role_of_player(player), x, baseline)


func _player_role_width(player: int, keys: String) -> float:
	return _text_width(keys, S_TINY, FONT) + 18.0 + 12.0 \
			+ _text_width(MatchSeries.display_name_of_player(player), S_NAME_ROW, FONT_LIGHT) + 12.0 \
			+ _role_tag_width(MatchSeries.role_of_player(player))


func _draw_you_are(center_x: float, baseline: float, role: StringName) -> void:
	var lead: String = "YOU ARE"
	var w: float = _text_width(lead, S_NAME_ROW, FONT_LIGHT) + 16.0 + _role_tag_width(role)
	var x: float = center_x - w * 0.5
	_text(lead, Vector2(x, baseline - 2.0), S_NAME_ROW, FONT_LIGHT, MUTED)
	_role_tag(role, x + _text_width(lead, S_NAME_ROW, FONT_LIGHT) + 16.0, baseline)


func _roles_width(me: int) -> float:
	if me >= 0:
		return _text_width("YOU ARE", S_NAME_ROW, FONT_LIGHT) + 16.0 + _role_tag_width(MatchSeries.role_of_player(me))
	return 2.0 * maxf(_player_role_width(0, "WASD"), _player_role_width(1, "ARROWS")) + 60.0


## A little colored badge (like the top bar's) and the character's name in its color; returns nothing.
func _role_tag(role: StringName, x: float, baseline: float) -> void:
	var color: Color = _role_color(role)
	var tag := Rect2(x, baseline - 24.0, 22.0, 22.0)
	draw_rect(tag.grow(2.0), OUTLINE)
	draw_rect(tag, color)
	draw_rect(Rect2(tag.position, Vector2(22.0, 5.0)), color.lightened(0.35))
	draw_rect(Rect2(tag.position + Vector2(0.0, 17.0), Vector2(22.0, 5.0)), color.darkened(0.3))
	_text(_role_name(role), Vector2(x + 34.0, baseline), S_ROLE, FONT, color)


func _role_tag_width(role: StringName) -> float:
	return 34.0 + _text_width(_role_name(role), S_ROLE, FONT)


## A key cap like the top bar's TAB key; returns its right edge.
func _keycap(keys: String, x: float, baseline: float) -> float:
	var w: float = _text_width(keys, S_TINY, FONT) + 18.0
	var key := Rect2(x, baseline - 23.0, w, 26.0)
	draw_rect(key.grow(2.0), OUTLINE)
	draw_rect(key, Color(1.0, 1.0, 1.0, 0.16))
	draw_rect(Rect2(key.position.x, key.end.y - 4.0, w, 4.0), Color(0.0, 0.0, 0.0, 0.3))
	_text(keys, Vector2(key.position.x + 9.0, key.position.y + 18.0), S_TINY, FONT, TEXT)
	return key.end.x


static func _role_name(role: StringName) -> String:
	return "PANTHER" if role == Roles.PANTHER else "CLOUSEAU"


static func _role_color(role: StringName) -> Color:
	return PANTHER_COLOR if role == Roles.PANTHER else CLOUSEAU_COLOR
