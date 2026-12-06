class_name D2Style
extends RefCounted
## Menu design 2 ("Pink Board"; until 2026-12-06 the dark "Case File" of docs/dizajn2.png):
## colors, fonts and small widget helpers. A bright pink room, one white board, deep plum text.
## Made simpler and easier to read on 2026-12-06: one font family (Montserrat), no wide letter
## spacing, no faded text, small text at least 4.5:1 against its background.
## Fonts: assets/ui/fonts/design2/ (Montserrat: OFL).

## Bright pink: the room and big shapes (white on it only for very big titles: 3:1).
const PINK := Color("ff4fa8")
const PINK_SOFT := Color("ffd1e6")
## Deep pink: buttons with white text and pink text on white (4.6:1).
const PINK_INK := Color("d6267f")
## Very light pink: panels on the white board.
const BLUSH := Color("ffeef6")
## Deep plum: the text color (on white, blush and the bright pink).
const PLUM := Color("3a0b2a")
## Softer plum for second lines (7:1 on white).
const PLUM_SOFT := Color("6b3a58")
const TRENCH := Color("d8b26e")
## Old names, still used by the end banner, the pause menu and the end buttons, now in the pink
## board's colors: CREAM = light text on a plum button, PAPER = the white board, PAPER_BROWN =
## second-line text, INK = dark plum (buttons), NIGHT = the dim behind dialogs.
const CREAM := Color("fff4f9")
const PAPER := Color("fff7fb")
const PAPER_BROWN := PLUM_SOFT
const INK := Color("4a1238")
const NIGHT := Color("2a0820")

const BLACK: Font = preload("res://assets/ui/fonts/design2/montserrat_black.otf")
const BOLD: Font = preload("res://assets/ui/fonts/design2/montserrat_bold.otf")
## The typewriter and serif fonts were hard to read: these old names now give Montserrat Bold.
const MONO: Font = BOLD
const MONO_BOLD: Font = BOLD
const SERIF_ITALIC: Font = BOLD


## base with extra space between letters (px), like CSS letter-spacing.
static func spaced(base: Font, spacing: int) -> Font:
	if spacing == 0:
		return base
	var variation := FontVariation.new()
	variation.base_font = base
	variation.spacing_glyph = spacing
	return variation


static func label(text: String, base: Font, font_size: int, color: Color, spacing: int = 0) -> Label:
	var result := Label.new()
	result.text = text
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.add_theme_font_override("font", spaced(base, spacing))
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_color_override("font_color", color)
	return result


static func box(bg: Color, radius: int, border_color: Color = Color.TRANSPARENT, border: int = 0) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = bg
	result.set_corner_radius_all(radius)
	result.border_color = border_color
	result.set_border_width_all(border)
	result.anti_aliasing = true
	return result


## Places a control at a fixed spot (the menu is laid out on the 1920x1080 design canvas).
static func place(control: Control, at: Vector2, control_size: Vector2 = Vector2.ZERO) -> void:
	control.position = at
	if control_size != Vector2.ZERO:
		control.size = control_size


## A radial glow texture: color in the middle fading to clear at the edge.
static func radial(inner: Color, outer: Color, inner_stop: float = 0.0) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, inner)
	gradient.set_color(1, outer)
	gradient.set_offset(0, inner_stop)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 256
	texture.height = 256
	return texture


## Small button (Cancel, Connect, the pause menu, the end buttons): bg with fg text and a border.
static func style_small_button(button: Button, bg: Color, fg: Color, border: Color, font_size: int) -> void:
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_override("font", spaced(BOLD, 1))
	button.add_theme_font_size_override("font_size", font_size)
	var light: bool = bg.get_luminance() > 0.5
	var normal := box(bg, 10, border, 3)
	normal.content_margin_left = 20.0
	normal.content_margin_right = 20.0
	normal.content_margin_top = 6.0
	normal.content_margin_bottom = 6.0
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = PINK_SOFT if light else bg.lightened(0.12)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.1 if light else 0.2)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(bg, 0.5)
	disabled.border_color = Color(border, 0.35)
	var focus := box(Color.TRANSPARENT, 12, PINK_INK if light else WHITE_FOCUS, 4)
	focus.set_expand_margin_all(5.0)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_stylebox_override("focus", focus)
	for key: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		button.add_theme_color_override(key, fg)
	button.add_theme_color_override("font_disabled_color", Color(fg, 0.5))


## The focus ring around a dark button.
const WHITE_FOCUS := Color("ff8cc6")
