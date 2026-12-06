class_name D1Style
extends RefCounted
## Menu design 1 ("museum exhibit", dizajn/dizajn1.png): colors, fonts and the hard-shadow box.
## Light pink room, dark plum outlines, hot pink accents. Text in Nunito (a clean rounded font, since
## 2026-12-06: the pixel fonts were hard to read); only the big logo and VS stay pixel (Silkscreen).

const BG := Color("fff0f5")
const INK := Color("2a1530")
const MAROON := Color("7a2a4f")
const PINK := Color("ff3d96")
const PINK_SOFT := Color("f7a8c9")
const WHITE := Color("ffffff")
const GREY_LINE := Color("d6c3cd")
const GREY_TEXT := Color("6e5a66")
## Darker pink for small pink text on white (4.9:1; PINK is only 3.3:1).
const PINK_DEEP := Color("d81b72")
## The Inspector's trench coat: his color on the end screen.
const TRENCH := Color("b5793a")
const DIAMOND_LIGHT := Color("e8f9ff")
const DIAMOND_MID := Color("9fe3ff")
const DIAMOND_DARK := Color("4fb8e8")
## Hard shadow under boxes and buttons (px).
const SHADOW := Vector2(9.0, 9.0)

const SILKSCREEN: FontFile = preload("res://assets/ui/fonts/silkscreen_regular.ttf")
const SILKSCREEN_BOLD: FontFile = preload("res://assets/ui/fonts/silkscreen_bold.ttf")
const PIXELIFY: FontFile = preload("res://assets/ui/fonts/pixelify_sans.ttf")
## Nunito (OFL, assets/ui/fonts/OFL_nunito.txt), a variable font: weight 200-1000. Has č ć š ž đ.
const NUNITO: FontFile = preload("res://assets/ui/fonts/nunito.ttf")

static var _fonts: Dictionary = {}


## kind: &"logo" (pixel Silkscreen Bold: the big PINK HEIST and VS only), &"title" (Nunito Black),
## &"caps" (Nunito ExtraBold, for small labels in capitals), &"bold" (Nunito ExtraBold), &"body"
## (Nunito Bold). spacing: extra px between letters.
static func font(kind: StringName, spacing: int = 0) -> Font:
	var key: String = "%s:%d" % [kind, spacing]
	if _fonts.has(key):
		return _fonts[key] as Font
	var variation := FontVariation.new()
	match kind:
		&"logo":
			variation.base_font = SILKSCREEN_BOLD
		&"title":
			variation.base_font = NUNITO
			variation.variation_opentype = _weight(900)
		&"caps", &"bold":
			variation.base_font = NUNITO
			variation.variation_opentype = _weight(800)
		_:
			variation.base_font = NUNITO
			variation.variation_opentype = _weight(700)
	variation.spacing_glyph = spacing
	_fonts[key] = variation
	return variation


## A variable font's weight axis (the key must be the OpenType tag as a number, not the string "wght").
static func _weight(value: int) -> Dictionary:
	return {TextServerManager.get_primary_interface().name_to_tag("wght"): value}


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


## The design's button: white with a dark border and a hard shadow, pink while hovered or focused
## (keyboard focus looks like hover: the mockup's pink LOCAL GAME is the focused button), and it
## sinks onto its shadow when pressed.
static func button(text: String, min_size: Vector2, font_size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = min_size
	b.add_theme_font_override("font", font(&"bold", 2))
	b.add_theme_font_size_override("font_size", font_size)
	var cold: D1Box = box(WHITE, INK, 4.0, INK)
	var hot: D1Box = box(PINK, INK, 4.0, INK)
	var sunk: D1Box = box(PINK.darkened(0.1), INK, 4.0, Color(0, 0, 0, 0), SHADOW)
	b.add_theme_stylebox_override("normal", cold)
	b.add_theme_stylebox_override("hover", hot)
	b.add_theme_stylebox_override("pressed", sunk)
	b.add_theme_stylebox_override("hover_pressed", sunk)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("disabled", box(Color("f6eef2"), GREY_LINE, 4.0))
	b.add_theme_color_override("font_color", INK)
	for state: String in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, WHITE)
	b.add_theme_color_override("font_disabled_color", GREY_TEXT)
	b.focus_entered.connect(func() -> void:
		b.add_theme_stylebox_override("normal", hot)
		b.add_theme_color_override("font_color", WHITE)
		b.add_theme_color_override("font_focus_color", WHITE))
	b.focus_exited.connect(func() -> void:
		b.add_theme_stylebox_override("normal", cold)
		b.add_theme_color_override("font_color", INK)
		b.add_theme_color_override("font_focus_color", INK))
	return b
