class_name D1Style
extends RefCounted
## Menu design 1 ("museum exhibit", dizajn/dizajn1.png): colors, fonts and the hard-shadow box.
## Light pink room, dark plum outlines, hot pink accents, pixel fonts (Silkscreen, Pixelify Sans).

const BG := Color("fff0f5")
const INK := Color("2a1530")
const MAROON := Color("7a2a4f")
const PINK := Color("ff3d96")
const PINK_SOFT := Color("f7a8c9")
const WHITE := Color("ffffff")
const GREY_LINE := Color("d6c3cd")
const GREY_TEXT := Color("8f7a86")
const DIAMOND_LIGHT := Color("e8f9ff")
const DIAMOND_MID := Color("9fe3ff")
const DIAMOND_DARK := Color("4fb8e8")
## Hard shadow under boxes and buttons (px).
const SHADOW := Vector2(9.0, 9.0)

const SILKSCREEN: FontFile = preload("res://assets/ui/fonts/silkscreen_regular.ttf")
const SILKSCREEN_BOLD: FontFile = preload("res://assets/ui/fonts/silkscreen_bold.ttf")
const PIXELIFY: FontFile = preload("res://assets/ui/fonts/pixelify_sans.ttf")

static var _fonts: Dictionary = {}


## Pixel font. kind: &"title" (Silkscreen Bold), &"caps" (Silkscreen), &"body" (Pixelify 400),
## &"bold" (Pixelify 700). spacing: extra px between letters.
static func font(kind: StringName, spacing: int = 0) -> Font:
	var key: String = "%s:%d" % [kind, spacing]
	if _fonts.has(key):
		return _fonts[key] as Font
	var variation := FontVariation.new()
	match kind:
		&"title":
			variation.base_font = SILKSCREEN_BOLD
		&"caps":
			variation.base_font = SILKSCREEN
		&"bold":
			variation.base_font = PIXELIFY
			variation.variation_opentype = {"wght": 700}
		_:
			variation.base_font = PIXELIFY
			variation.variation_opentype = {"wght": 400}
	variation.spacing_glyph = spacing
	_fonts[key] = variation
	return variation


static func label(text: String, kind: StringName, size: int, color: Color, spacing: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font(kind, spacing))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


## A flat box with a border and an optional hard (not blurred) offset shadow.
static func box(bg: Color, border: Color, border_width: float, shadow: Color = Color(0, 0, 0, 0),
		push: Vector2 = Vector2.ZERO) -> D1Box:
	var b := D1Box.new()
	b.bg = bg
	b.border = border
	b.border_width = border_width
	b.shadow = shadow
	b.push = push
	b.content_margin_left = 18.0
	b.content_margin_right = 18.0
	b.content_margin_top = 6.0
	b.content_margin_bottom = 6.0
	return b
