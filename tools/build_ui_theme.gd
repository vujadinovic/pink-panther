extends SceneTree
## Builds the shared UI Theme from the tokens in scripts/ui/theme/ui_palette.gd and saves it to
## assets/ui/theme/pink_heist_theme.tres. Never edit the .tres by hand: change UiPalette or this file
## and run
##     godot --headless --script res://tools/build_ui_theme.gd
## Style guide: docs/design/ui-style-guide.md. Variation names: scripts/ui/theme/ui_theme.gd.

const OUT_PATH: String = "res://assets/ui/theme/pink_heist_theme.tres"
const TEX: String = "res://assets/ui/theme/"

const P = preload("res://scripts/ui/theme/ui_palette.gd")

var t: Theme


func _initialize() -> void:
	t = Theme.new()
	t.default_font = P.nunito(700)
	t.default_font_size = P.SIZE_BODY
	_labels()
	_buttons()
	_fields()
	_panels()
	_containers()
	_ranges()
	_misc()
	var error: Error = ResourceSaver.save(t, OUT_PATH)
	print("UI THEME: saved %s (error %d)" % [OUT_PATH, error])
	quit(0 if error == OK else 1)


# --- Helpers -----------------------------------------------------------------------------

func box(bg: Color, border: Color = P.CLEAR, border_width: int = 0, radius: int = P.R_MD,
		shadow: Color = P.CLEAR, shadow_offset: Vector2 = Vector2.ZERO, push: Vector2 = Vector2.ZERO) -> UiBox:
	var b := UiBox.new()
	b.bg_color = bg
	b.border_color = border
	b.border_width = border_width
	b.corner_radius = radius
	b.shadow_color = shadow
	b.shadow_offset = shadow_offset
	b.push = push
	return b


func margins(b: StyleBox, h: float, v: float) -> StyleBox:
	b.content_margin_left = h
	b.content_margin_right = h
	b.content_margin_top = v
	b.content_margin_bottom = v
	return b


## The focus ring: a PINK_DEEP outline FOCUS_GAP px outside the control, drawn over its normal box.
func ring(radius: int) -> UiBox:
	var b := box(P.CLEAR, P.PINK_DEEP, P.FOCUS_WIDTH, radius + P.FOCUS_GAP)
	b.draw_center = false
	b.grow = float(P.FOCUS_GAP)
	return b


func variation(name: StringName, base: StringName) -> void:
	t.set_type_variation(name, base)


func spaced(weight: int, spacing: int) -> FontVariation:
	var f := P.nunito(weight)
	f.spacing_glyph = spacing
	return f


func label_style(type: StringName, font: Font, size: int, color: Color) -> void:
	variation(type, &"Label")
	t.set_font(&"font", type, font)
	t.set_font_size(&"font_size", type, size)
	t.set_color(&"font_color", type, color)


func button_colors(type: StringName, normal: Color, hover: Color, pressed: Color, disabled: Color) -> void:
	t.set_color(&"font_color", type, normal)
	t.set_color(&"font_focus_color", type, hover)
	t.set_color(&"font_hover_color", type, hover)
	t.set_color(&"font_pressed_color", type, pressed)
	t.set_color(&"font_hover_pressed_color", type, pressed)
	t.set_color(&"font_disabled_color", type, disabled)


func button_boxes(type: StringName, normal: StyleBox, hover: StyleBox, pressed: StyleBox,
		disabled: StyleBox, focus: StyleBox) -> void:
	t.set_stylebox(&"normal", type, normal)
	t.set_stylebox(&"hover", type, hover)
	t.set_stylebox(&"pressed", type, pressed)
	t.set_stylebox(&"hover_pressed", type, pressed)
	t.set_stylebox(&"disabled", type, disabled)
	t.set_stylebox(&"focus", type, focus)


# --- Types -------------------------------------------------------------------------------

func _labels() -> void:
	t.set_color(&"font_color", &"Label", P.INK)
	t.set_font_size(&"font_size", &"Label", P.SIZE_BODY)
	t.set_constant(&"line_spacing", &"Label", 0)

	label_style(UiTheme.LOGO_LABEL, P.TITAN, P.SIZE_LOGO, P.PINK)
	t.set_color(&"font_shadow_color", UiTheme.LOGO_LABEL, P.INK)
	t.set_constant(&"shadow_offset_x", UiTheme.LOGO_LABEL, 8)
	t.set_constant(&"shadow_offset_y", UiTheme.LOGO_LABEL, 8)
	t.set_color(&"font_outline_color", UiTheme.LOGO_LABEL, P.INK)
	t.set_constant(&"outline_size", UiTheme.LOGO_LABEL, 10)

	label_style(UiTheme.DISPLAY_LABEL, P.TITAN, P.SIZE_DISPLAY, P.INK)
	label_style(UiTheme.TITLE_LABEL, P.TITAN, P.SIZE_TITLE, P.INK)
	label_style(UiTheme.HEADING_LABEL, P.TITAN, P.SIZE_HEADING, P.INK)
	label_style(UiTheme.SUBHEADING_LABEL, P.nunito(900), P.SIZE_SUBHEADING, P.INK)
	label_style(UiTheme.MUTED_LABEL, P.nunito(700), P.SIZE_MUTED, P.INK_SOFT)
	label_style(UiTheme.CAPTION_LABEL, P.nunito(800), P.SIZE_CAPTION, P.INK_SOFT)
	label_style(UiTheme.TAG_LABEL, spaced(900, 2), P.SIZE_CAPTION, P.PINK_DEEP)
	label_style(UiTheme.ERROR_LABEL, P.nunito(800), P.SIZE_MUTED, P.DANGER_DEEP)
	label_style(UiTheme.SUCCESS_LABEL, P.nunito(800), P.SIZE_MUTED, P.GOOD_DEEP)
	label_style(UiTheme.BIG_VALUE_LABEL, P.TITAN, P.SIZE_BIG_VALUE, P.INK)

	label_style(UiTheme.HUD_LABEL, P.nunito(900), P.SIZE_HUD, P.PAPER)
	label_style(UiTheme.HUD_VALUE_LABEL, P.TITAN, P.SIZE_HUD_VALUE, P.PAPER)
	t.set_color(&"font_outline_color", UiTheme.HUD_VALUE_LABEL, P.INK)
	t.set_constant(&"outline_size", UiTheme.HUD_VALUE_LABEL, 8)

	label_style(UiTheme.HUD_COUNTDOWN_LABEL, P.TITAN, P.SIZE_LOGO, P.PAPER)
	t.set_color(&"font_outline_color", UiTheme.HUD_COUNTDOWN_LABEL, P.INK)
	t.set_constant(&"outline_size", UiTheme.HUD_COUNTDOWN_LABEL, 16)

	label_style(UiTheme.KEY_CAP_LABEL, P.nunito(900), P.SIZE_CAPTION, P.INK)
	t.set_stylebox(&"normal", UiTheme.KEY_CAP_LABEL,
		margins(box(P.PAPER, P.INK, 3, P.R_SM, P.INK, Vector2(0.0, 3.0)), 10.0, 2.0))

	t.set_color(&"default_color", &"RichTextLabel", P.INK)
	t.set_font(&"normal_font", &"RichTextLabel", P.nunito(700))
	t.set_font(&"bold_font", &"RichTextLabel", P.nunito(900))
	t.set_font_size(&"normal_font_size", &"RichTextLabel", P.SIZE_BODY)
	t.set_font_size(&"bold_font_size", &"RichTextLabel", P.SIZE_BODY)


func _buttons() -> void:
	var lift := Vector2(0.0, -2.0)
	var deep := P.SHADOW_BUTTON + Vector2(0.0, 2.0)
	var sink := P.SHADOW_BUTTON

	# Button = the secondary button.
	t.set_font(&"font", &"Button", P.nunito(800))
	t.set_font_size(&"font_size", &"Button", P.SIZE_BUTTON)
	button_colors(&"Button", P.INK, P.INK, P.INK, P.INK_SOFT)
	button_boxes(&"Button",
		margins(box(P.PAPER, P.INK, P.OUTLINE, P.R_MD, P.INK, P.SHADOW_BUTTON), P.XL, P.M),
		margins(box(P.PINK_SOFT, P.INK, P.OUTLINE, P.R_MD, P.INK, deep, lift), P.XL, P.M),
		margins(box(P.PINK_SOFT, P.INK, P.OUTLINE, P.R_MD, P.CLEAR, Vector2.ZERO, sink), P.XL, P.M),
		margins(box(P.PAPER_2, P.LINE, P.OUTLINE, P.R_MD), P.XL, P.M),
		ring(P.R_MD))
	t.set_constant(&"h_separation", &"Button", P.M)
	t.set_color(&"icon_normal_color", &"Button", P.INK)
	t.set_color(&"icon_hover_color", &"Button", P.INK)
	t.set_color(&"icon_pressed_color", &"Button", P.INK)
	t.set_color(&"icon_focus_color", &"Button", P.INK)

	# PrimaryButton: the one pink button of a screen. PAPER text with an INK outline (big text).
	variation(UiTheme.PRIMARY_BUTTON, &"Button")
	t.set_font(&"font", UiTheme.PRIMARY_BUTTON, P.nunito(900))
	t.set_font_size(&"font_size", UiTheme.PRIMARY_BUTTON, P.SIZE_PRIMARY)
	button_colors(UiTheme.PRIMARY_BUTTON, P.PAPER, P.PAPER, P.PAPER, P.PAPER)
	t.set_color(&"font_outline_color", UiTheme.PRIMARY_BUTTON, P.INK)
	t.set_constant(&"outline_size", UiTheme.PRIMARY_BUTTON, 8)
	button_boxes(UiTheme.PRIMARY_BUTTON,
		margins(box(P.PINK, P.INK, P.OUTLINE, P.R_MD, P.INK, P.SHADOW_BUTTON), 40.0, P.L),
		margins(box(P.PINK_HOT, P.INK, P.OUTLINE, P.R_MD, P.INK, deep, lift), 40.0, P.L),
		margins(box(P.PINK, P.INK, P.OUTLINE, P.R_MD, P.CLEAR, Vector2.ZERO, sink), 40.0, P.L),
		# Disabled: a faded pink without the shadow (PAPER text keeps its INK outline: not "hollow").
		margins(box(P.PINK_SOFT, P.INK_SOFT, P.OUTLINE, P.R_MD), 40.0, P.L),
		ring(P.R_MD))

	# GhostButton: tertiary (BACK, SETTINGS, QUIT): text only until hovered.
	variation(UiTheme.GHOST_BUTTON, &"Button")
	t.set_font_size(&"font_size", UiTheme.GHOST_BUTTON, P.SIZE_MUTED)
	button_colors(UiTheme.GHOST_BUTTON, P.INK_SOFT, P.INK, P.INK, Color(P.INK_SOFT, 0.5))
	button_boxes(UiTheme.GHOST_BUTTON,
		margins(box(P.CLEAR, P.CLEAR, 0, P.R_MD), P.L, P.S + 2),
		margins(box(P.PAPER_2, P.CLEAR, 0, P.R_MD), P.L, P.S + 2),
		margins(box(P.PINK_SOFT, P.CLEAR, 0, P.R_MD), P.L, P.S + 2),
		margins(box(P.CLEAR, P.CLEAR, 0, P.R_MD), P.L, P.S + 2),
		ring(P.R_MD))

	# DangerButton: leaving the game (EXIT GAME).
	variation(UiTheme.DANGER_BUTTON, &"Button")
	button_colors(UiTheme.DANGER_BUTTON, P.DANGER_DEEP, P.PAPER, P.PAPER, P.INK_SOFT)
	button_boxes(UiTheme.DANGER_BUTTON,
		margins(box(P.PAPER, P.INK, P.OUTLINE, P.R_MD, P.INK, P.SHADOW_BUTTON), P.XL, P.M),
		margins(box(P.DANGER, P.INK, P.OUTLINE, P.R_MD, P.INK, deep, lift), P.XL, P.M),
		margins(box(P.DANGER_DEEP, P.INK, P.OUTLINE, P.R_MD, P.CLEAR, Vector2.ZERO, sink), P.XL, P.M),
		margins(box(P.PAPER_2, P.LINE, P.OUTLINE, P.R_MD), P.XL, P.M),
		ring(P.R_MD))

	# IconButton: a dark square with a light icon (map arrows, close).
	variation(UiTheme.ICON_BUTTON, &"Button")
	for state: StringName in [&"icon_normal_color", &"icon_hover_color", &"icon_pressed_color",
			&"icon_focus_color", &"icon_hover_pressed_color"]:
		t.set_color(state, UiTheme.ICON_BUTTON, P.PAPER)
	t.set_color(&"icon_disabled_color", UiTheme.ICON_BUTTON, P.PAPER_2)
	button_colors(UiTheme.ICON_BUTTON, P.PAPER, P.PAPER, P.PAPER, P.PAPER_2)
	button_boxes(UiTheme.ICON_BUTTON,
		margins(box(P.INK, P.INK, 0, P.R_SM, P.CLEAR), P.M, P.M),
		margins(box(P.PINK, P.INK, P.OUTLINE, P.R_SM, P.INK, Vector2(0.0, 4.0), lift), P.M, P.M),
		margins(box(P.PINK_DEEP, P.INK, P.OUTLINE, P.R_SM, P.CLEAR, Vector2.ZERO, Vector2(0.0, 2.0)), P.M, P.M),
		margins(box(P.LINE, P.LINE, 0, P.R_SM), P.M, P.M),
		ring(P.R_SM))
	t.set_constant(&"icon_max_width", UiTheme.ICON_BUTTON, 32)

	# CardButton: a big toggle card (the character pick). Selected = pink outline + pink shadow.
	variation(UiTheme.CARD_BUTTON, &"Button")
	button_colors(UiTheme.CARD_BUTTON, P.INK, P.INK, P.INK, P.INK_SOFT)
	button_boxes(UiTheme.CARD_BUTTON,
		margins(box(P.PAPER, P.LINE, P.OUTLINE, P.R_LG), P.L, P.L),
		margins(box(P.PAPER, P.INK, P.OUTLINE, P.R_LG, P.INK, Vector2(0.0, 6.0), lift), P.L, P.L),
		margins(box(P.PAPER, P.PINK, P.OUTLINE_SELECTED, P.R_LG, P.PINK, P.SHADOW_CARD), P.L, P.L),
		margins(box(P.PAPER_2, P.LINE, P.OUTLINE, P.R_LG), P.L, P.L),
		ring(P.R_LG))


func _fields() -> void:
	t.set_font(&"font", &"LineEdit", P.nunito(800))
	t.set_font_size(&"font_size", &"LineEdit", 32)
	t.set_color(&"font_color", &"LineEdit", P.INK)
	t.set_color(&"font_placeholder_color", &"LineEdit", P.INK_SOFT)
	t.set_color(&"font_uneditable_color", &"LineEdit", P.INK_SOFT)
	t.set_color(&"caret_color", &"LineEdit", P.PINK_DEEP)
	t.set_color(&"selection_color", &"LineEdit", P.PINK_SOFT)
	t.set_color(&"font_selected_color", &"LineEdit", P.INK)
	t.set_constant(&"caret_width", &"LineEdit", 3)
	t.set_stylebox(&"normal", &"LineEdit", margins(box(P.PAPER, P.INK, P.OUTLINE, P.R_MD), 20.0, 12.0))
	t.set_stylebox(&"focus", &"LineEdit", ring(P.R_MD))
	t.set_stylebox(&"read_only", &"LineEdit", margins(box(P.PAPER_2, P.LINE, P.OUTLINE, P.R_MD), 20.0, 12.0))

	# BigLineEdit: the host IP the player types (Titan One, big).
	variation(UiTheme.BIG_LINE_EDIT, &"LineEdit")
	t.set_font(&"font", UiTheme.BIG_LINE_EDIT, P.TITAN)
	t.set_font_size(&"font_size", UiTheme.BIG_LINE_EDIT, 52)
	t.set_stylebox(&"normal", UiTheme.BIG_LINE_EDIT,
		margins(box(P.PAPER, P.INK, P.OUTLINE, P.R_MD, P.INK, P.SHADOW_BUTTON), P.L, P.M))
	t.set_stylebox(&"read_only", UiTheme.BIG_LINE_EDIT,
		margins(box(P.PAPER_2, P.LINE, P.OUTLINE, P.R_MD), P.L, P.M))


func _panels() -> void:
	var card := margins(box(P.PAPER, P.INK, P.OUTLINE, P.R_LG, P.INK, P.SHADOW_CARD), P.XL, P.XL)
	t.set_stylebox(&"panel", &"PanelContainer", card)
	t.set_stylebox(&"panel", &"Panel", card)

	variation(UiTheme.CARD_PANEL, &"PanelContainer")
	t.set_stylebox(&"panel", UiTheme.CARD_PANEL, card)

	variation(UiTheme.SHEET_PANEL, &"PanelContainer")
	t.set_stylebox(&"panel", UiTheme.SHEET_PANEL,
		margins(box(P.PAPER, P.INK, P.OUTLINE, P.R_LG, P.INK, Vector2(10.0, 14.0)), P.XXL, P.XL + P.S))

	variation(UiTheme.INSET_PANEL, &"PanelContainer")
	t.set_stylebox(&"panel", UiTheme.INSET_PANEL, margins(box(P.PAPER_2, P.CLEAR, 0, P.R_MD), P.L, P.M))

	variation(UiTheme.CHIP_PANEL, &"PanelContainer")
	t.set_stylebox(&"panel", UiTheme.CHIP_PANEL, margins(box(P.PAPER, P.INK, 3, P.R_PILL), P.M, P.XS))

	variation(UiTheme.PLATE_PANEL, &"PanelContainer")
	t.set_stylebox(&"panel", UiTheme.PLATE_PANEL, margins(box(P.PLATE, P.INK, P.OUTLINE, P.R_MD), P.M, P.S))

	variation(UiTheme.SCRIM_PANEL, &"Panel")
	t.set_stylebox(&"panel", UiTheme.SCRIM_PANEL, box(P.SCRIM, P.CLEAR, 0, 0))


func _containers() -> void:
	for type: StringName in [&"BoxContainer", &"VBoxContainer", &"HBoxContainer"]:
		t.set_constant(&"separation", type, P.M)
	t.set_constant(&"h_separation", &"GridContainer", P.M)
	t.set_constant(&"v_separation", &"GridContainer", P.M)
	for side: String in ["left", "right", "top", "bottom"]:
		t.set_constant(StringName("margin_" + side), &"MarginContainer", 0)

	variation(UiTheme.SCREEN_MARGIN, &"MarginContainer")
	t.set_constant(&"margin_left", UiTheme.SCREEN_MARGIN, P.HUGE)
	t.set_constant(&"margin_right", UiTheme.SCREEN_MARGIN, P.HUGE)
	t.set_constant(&"margin_top", UiTheme.SCREEN_MARGIN, P.XXXL)
	t.set_constant(&"margin_bottom", UiTheme.SCREEN_MARGIN, P.XXXL)

	variation(UiTheme.SECTION_BOX, &"VBoxContainer")
	t.set_constant(&"separation", UiTheme.SECTION_BOX, P.XXL)
	variation(UiTheme.TIGHT_BOX, &"VBoxContainer")
	t.set_constant(&"separation", UiTheme.TIGHT_BOX, P.S)
	variation(UiTheme.WIDE_ROW, &"HBoxContainer")
	t.set_constant(&"separation", UiTheme.WIDE_ROW, P.L)


func _ranges() -> void:
	var track := box(P.PAPER_2, P.INK, 3, P.R_PILL)
	track.content_margin_top = 7.0
	track.content_margin_bottom = 7.0
	var fill := box(P.PINK, P.INK, 3, P.R_PILL)
	fill.content_margin_top = 7.0
	fill.content_margin_bottom = 7.0
	t.set_stylebox(&"slider", &"HSlider", track)
	t.set_stylebox(&"grabber_area", &"HSlider", fill)
	t.set_stylebox(&"grabber_area_highlight", &"HSlider", fill)
	t.set_icon(&"grabber", &"HSlider", load(TEX + "grabber.png") as Texture2D)
	t.set_icon(&"grabber_highlight", &"HSlider", load(TEX + "grabber_hover.png") as Texture2D)
	t.set_icon(&"grabber_disabled", &"HSlider", load(TEX + "grabber_disabled.png") as Texture2D)
	t.set_stylebox(&"focus", &"HSlider", ring(P.R_PILL))

	var bar_bg := box(P.PAPER_2, P.INK, 3, P.R_PILL)
	var bar_fill := box(P.PINK, P.CLEAR, 0, P.R_PILL)
	t.set_stylebox(&"background", &"ProgressBar", bar_bg)
	t.set_stylebox(&"fill", &"ProgressBar", bar_fill)
	t.set_font_size(&"font_size", &"ProgressBar", P.SIZE_CAPTION)
	t.set_color(&"font_color", &"ProgressBar", P.INK)


func _misc() -> void:
	for type: StringName in [&"CheckButton", &"CheckBox"]:
		t.set_font(&"font", type, P.nunito(800))
		t.set_font_size(&"font_size", type, P.SIZE_BODY)
		button_colors(type, P.INK, P.INK, P.INK, P.INK_SOFT)
		button_boxes(type,
			margins(box(P.CLEAR, P.CLEAR, 0, P.R_MD), P.M, P.S),
			margins(box(P.PAPER_2, P.CLEAR, 0, P.R_MD), P.M, P.S),
			margins(box(P.CLEAR, P.CLEAR, 0, P.R_MD), P.M, P.S),
			margins(box(P.CLEAR, P.CLEAR, 0, P.R_MD), P.M, P.S),
			ring(P.R_MD))
		t.set_stylebox(&"hover_pressed", type, margins(box(P.PAPER_2, P.CLEAR, 0, P.R_MD), P.M, P.S))
		t.set_constant(&"h_separation", type, P.M)
	var on := load(TEX + "toggle_on.png") as Texture2D
	var off := load(TEX + "toggle_off.png") as Texture2D
	for icon: StringName in [&"checked", &"checked_disabled", &"checked_mirrored", &"checked_disabled_mirrored"]:
		t.set_icon(icon, &"CheckButton", on)
	for icon: StringName in [&"unchecked", &"unchecked_disabled", &"unchecked_mirrored", &"unchecked_disabled_mirrored"]:
		t.set_icon(icon, &"CheckButton", off)
	var check_on := load(TEX + "check_on.png") as Texture2D
	var check_off := load(TEX + "check_off.png") as Texture2D
	for icon: StringName in [&"checked", &"checked_disabled", &"radio_checked", &"radio_checked_disabled"]:
		t.set_icon(icon, &"CheckBox", check_on)
	for icon: StringName in [&"unchecked", &"unchecked_disabled", &"radio_unchecked", &"radio_unchecked_disabled"]:
		t.set_icon(icon, &"CheckBox", check_off)

	t.set_stylebox(&"panel", &"TooltipPanel", margins(box(P.INK, P.INK, 0, P.R_SM), P.M, P.S))
	t.set_color(&"font_color", &"TooltipLabel", P.PAPER)
	t.set_font_size(&"font_size", &"TooltipLabel", P.SIZE_CAPTION)
