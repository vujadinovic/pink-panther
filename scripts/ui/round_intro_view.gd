class_name RoundIntroView
extends TopBarView
## The round intro (SeriesHud shows it in the countdown and for a moment after GO), in the match HUD's "Pink Caper"
## style: the same dark plate with an INK outline and a hard shadow as the top bar (TopBarView).
##   ROUND 2            the round (Titan One), with a gem on each side
##   PLAYER 1  1 - 0  PLAYER 2      the series score, each name in the color of the character it plays now
##   [WASD] PLAYER 1  >  PANTHER   |   [ARROWS] PLAYER 2  >  CLOUSEAU      (one computer)
##   YOU ARE  > PANTHER                                                      (network)
##   PANTHER: steal the diamond and escape  ·  CLOUSEAU: catch him in time    (the goals)
## It drops in from above and fades out; `shown` says whether it should be on screen.

## Top of the plate (px, on the 1080 px screen); it ends above the countdown digits.
const TOP: float = 128.0
const S_ROUND: int = UiPalette.SIZE_TITLE
const S_SCORE: int = UiPalette.SIZE_HUD_VALUE
const S_NAME_ROW: int = UiPalette.SIZE_HUD
const S_ROLE: int = UiPalette.SIZE_SUBHEADING
const PAD: float = UiPalette.XL
## The goal of each side, under the roles (a first-time player reads it here, once a round).
const GOALS: String = "PANTHER: steal the diamond and escape  ·  CLOUSEAU: catch him in time"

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
	var titan: Font = UiPalette.font(&"display")
	var black: Font = UiPalette.font(&"black")

	var round_text: String = "ROUND %d" % MatchSeries.round_index
	var round_w: float = _text_width(round_text, S_ROUND, titan)
	var score_parts: Array[String] = [
		MatchSeries.display_name_of_player(0), "%d - %d" % [MatchSeries.wins[0], MatchSeries.wins[1]],
		MatchSeries.display_name_of_player(1)]
	var score_gap: float = UiPalette.L + UiPalette.XS
	var score_w: float = _text_width(score_parts[0], S_NAME_ROW, black) + score_gap \
			+ _text_width(score_parts[1], S_SCORE, titan) + score_gap + _text_width(score_parts[2], S_NAME_ROW, black)
	var roles_w: float = _roles_width(me)
	var goals_w: float = _text_width(GOALS, S_NAME_ROW, black)
	var width: float = maxf(maxf(maxf(round_w + 120.0, score_w), roles_w), goals_w) + PAD * 2.0
	var height: float = 280.0
	var rect := Rect2((size.x - width) * 0.5, TOP + drop, width, height)
	draw_box(self, rect, UiPalette.PLATE)
	var cx: float = rect.get_center().x

	# ROUND 2, between two gems
	var y: float = rect.position.y + 70.0
	draw_text(self, titan, Vector2(cx - round_w * 0.5, y), round_text, S_ROUND, UiPalette.PAPER, 10)
	var bob: float = roundf(sin(_clock * 4.0) * 1.5) * 2.0
	_gem(Vector2(cx - round_w * 0.5 - 42.0, y - 23.0 + bob), 1.5)
	_gem(Vector2(cx + round_w * 0.5 + 42.0, y - 23.0 - bob), 1.5)

	# the score: names in the color of the character each player has this round
	y += 54.0
	var x: float = cx - score_w * 0.5
	for i in 3:
		var part: String = score_parts[i]
		if i == 1:
			draw_text(self, titan, Vector2(x, y + 2.0), part, S_SCORE, UiPalette.PAPER, 8)
			x += _text_width(part, S_SCORE, titan) + score_gap
		else:
			var player: int = 0 if i == 0 else 1
			draw_text(self, black, Vector2(x, y), part, S_NAME_ROW, UiPalette.role_hud_color(MatchSeries.role_of_player(player)))
			x += _text_width(part, S_NAME_ROW, black) + score_gap

	# a dotted divider
	y += 30.0
	var dot_x: float = rect.position.x + PAD
	while dot_x < rect.end.x - PAD:
		draw_rect(Rect2(dot_x, y, 8.0, 4.0), Color(UiPalette.PAPER, 0.3))
		dot_x += 16.0

	# who plays what this round
	y += 48.0
	if me >= 0:
		_draw_you_are(cx, y, MatchSeries.role_of_player(me))
	else:
		var half: float = (width - PAD * 2.0) * 0.5
		_draw_player_role(rect.position.x + PAD + half * 0.5, y, 0, "WASD")
		draw_rect(Rect2(cx - 1.0, y - 34.0, 3.0, 44.0), Color(UiPalette.PAPER, 0.3))
		_draw_player_role(rect.position.x + PAD + half * 1.5, y, 1, "ARROWS")

	# what each side wants
	y += 46.0
	draw_text(self, black, Vector2(cx - goals_w * 0.5, y), GOALS, S_NAME_ROW, UiPalette.PINK_SOFT)


## [KEYS] NAME  > ROLE, centered on center_x.
func _draw_player_role(center_x: float, baseline: float, player: int, keys: String) -> void:
	var black: Font = UiPalette.font(&"black")
	var w: float = _player_role_width(player, keys)
	var x: float = center_x - w * 0.5
	x = _keycap_at(keys, x, baseline) + UiPalette.M
	var name_text: String = MatchSeries.display_name_of_player(player)
	draw_text(self, black, Vector2(x, baseline - 2.0), name_text, S_NAME_ROW, UiPalette.PAPER)
	x += _text_width(name_text, S_NAME_ROW, black) + UiPalette.M
	_role_tag(MatchSeries.role_of_player(player), x, baseline)


func _player_role_width(player: int, keys: String) -> float:
	var black: Font = UiPalette.font(&"black")
	return _text_width(keys, S_TINY, black) + UiPalette.M * 1.5 + UiPalette.M \
			+ _text_width(MatchSeries.display_name_of_player(player), S_NAME_ROW, black) + UiPalette.M \
			+ _role_tag_width(MatchSeries.role_of_player(player))


func _draw_you_are(center_x: float, baseline: float, role: StringName) -> void:
	var black: Font = UiPalette.font(&"black")
	var lead: String = "YOU ARE"
	var lead_w: float = _text_width(lead, S_NAME_ROW, black)
	var w: float = lead_w + UiPalette.M + _role_tag_width(role)
	var x: float = center_x - w * 0.5
	draw_text(self, black, Vector2(x, baseline - 2.0), lead, S_NAME_ROW, UiPalette.PAPER)
	_role_tag(role, x + lead_w + UiPalette.M, baseline)


func _roles_width(me: int) -> float:
	if me >= 0:
		return _text_width("YOU ARE", S_NAME_ROW, UiPalette.font(&"black")) + UiPalette.M + _role_tag_width(MatchSeries.role_of_player(me))
	return 2.0 * maxf(_player_role_width(0, "WASD"), _player_role_width(1, "ARROWS")) + UiPalette.XXL


## A little badge in the character's color and the character's name in its color.
func _role_tag(role: StringName, x: float, baseline: float) -> void:
	var color: Color = UiPalette.role_hud_color(role)
	var tag := Rect2(x, baseline - 28.0, 28.0, 28.0)
	draw_box(self, tag, color, UiPalette.INK, 3, UiPalette.R_SM, 0.0)
	draw_text(self, UiPalette.font(&"black"), Vector2(x + 28.0 + UiPalette.S, baseline), _role_name(role), S_ROLE, color)


func _role_tag_width(role: StringName) -> float:
	return 28.0 + UiPalette.S + _text_width(_role_name(role), S_ROLE, UiPalette.font(&"black"))


## A key cap like the top bar's TAB key; returns its right edge.
func _keycap_at(keys: String, x: float, baseline: float) -> float:
	var w: float = _text_width(keys, S_TINY, UiPalette.font(&"black")) + UiPalette.M * 1.5
	_keycap(Vector2(x, baseline - 10.0), keys, w)
	return x + w


static func _role_name(role: StringName) -> String:
	return "PANTHER" if role == Roles.PANTHER else "CLOUSEAU"
