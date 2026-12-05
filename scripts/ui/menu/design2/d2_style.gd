class_name D2Style
extends RefCounted
## Menu design 2 ("Case File", mockup docs/dizajn2.png): colors, fonts and small widget helpers.
## Fonts: assets/ui/fonts/design2/ (Montserrat: OFL; Nimbus Mono PS, URW Bookman: URW base35 license).

const PINK := Color("ff4fa8")
const PINK_SOFT := Color("ffb3d6")
const PINK_INK := Color("d6267f")
const TRENCH := Color("d8b26e")
const CREAM := Color("f4e9d8")
const PAPER := Color("efe3cc")
const PAPER_BROWN := Color("8a6a44")
const INK := Color("241a22")
const NIGHT := Color("120c16")
const BLUEPRINT := Color("1c4f86")
const BLUE := Color("96cdff")

const BLACK: Font = preload("res://assets/ui/fonts/design2/montserrat_black.otf")
const BOLD: Font = preload("res://assets/ui/fonts/design2/montserrat_bold.otf")
const MONO: Font = preload("res://assets/ui/fonts/design2/nimbus_mono_regular.otf")
const MONO_BOLD: Font = preload("res://assets/ui/fonts/design2/nimbus_mono_bold.otf")
const SERIF_ITALIC: Font = preload("res://assets/ui/fonts/design2/bookman_light_italic.otf")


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


## Small dark-on-paper or light-on-dark button (Cancel, Connect, map arrows).
static func style_small_button(button: Button, bg: Color, fg: Color, border: Color, font_size: int) -> void:
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_override("font", spaced(MONO_BOLD, 2))
	button.add_theme_font_size_override("font_size", font_size)
	var normal := box(bg, 8, border, 3)
	normal.content_margin_left = 18.0
	normal.content_margin_right = 18.0
	normal.content_margin_top = 6.0
	normal.content_margin_bottom = 6.0
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.12)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.2)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(bg, 0.35)
	disabled.border_color = Color(border, 0.3)
	var focus := box(Color.TRANSPARENT, 10, PINK, 3)
	focus.set_expand_margin_all(4.0)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_stylebox_override("focus", focus)
	for key: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		button.add_theme_color_override(key, fg)
	button.add_theme_color_override("font_disabled_color", Color(fg, 0.35))
