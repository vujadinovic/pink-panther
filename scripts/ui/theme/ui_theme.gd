class_name UiTheme
extends RefCounted
## The shared UI Theme (assets/ui/theme/pink_heist_theme.tres, built by tools/build_ui_theme.gd from
## UiPalette) and the names of its type variations. Use them as `control.theme_type_variation =
## UiTheme.PRIMARY_BUTTON`. Style guide: docs/design/ui-style-guide.md.
##
## A CanvasLayer stops theme inheritance: call UiTheme.apply(first_control) on the first Control
## under every CanvasLayer (and on a menu's root). Everything below it inherits.

const PATH: String = "res://assets/ui/theme/pink_heist_theme.tres"

# Label variations.
const LOGO_LABEL: StringName = &"LogoLabel"
const DISPLAY_LABEL: StringName = &"DisplayLabel"
const TITLE_LABEL: StringName = &"TitleLabel"
const HEADING_LABEL: StringName = &"HeadingLabel"
const SUBHEADING_LABEL: StringName = &"SubheadingLabel"
const MUTED_LABEL: StringName = &"MutedLabel"
const CAPTION_LABEL: StringName = &"CaptionLabel"
const TAG_LABEL: StringName = &"TagLabel"
const ERROR_LABEL: StringName = &"ErrorLabel"
const SUCCESS_LABEL: StringName = &"SuccessLabel"
const BIG_VALUE_LABEL: StringName = &"BigValueLabel"
const KEY_CAP_LABEL: StringName = &"KeyCapLabel"
const HUD_LABEL: StringName = &"HudLabel"
const HUD_VALUE_LABEL: StringName = &"HudValueLabel"
const HUD_COUNTDOWN_LABEL: StringName = &"HudCountdownLabel"  ## 3 2 1 GO! over the map

# Button variations (plain Button = the secondary button).
const PRIMARY_BUTTON: StringName = &"PrimaryButton"
const GHOST_BUTTON: StringName = &"GhostButton"
const DANGER_BUTTON: StringName = &"DangerButton"
const ICON_BUTTON: StringName = &"IconButton"
const CARD_BUTTON: StringName = &"CardButton"

# Field variations.
const BIG_LINE_EDIT: StringName = &"BigLineEdit"

# Panel variations (PanelContainer, except SCRIM_PANEL = Panel).
const CARD_PANEL: StringName = &"CardPanel"
const SHEET_PANEL: StringName = &"SheetPanel"
const INSET_PANEL: StringName = &"InsetPanel"
const CHIP_PANEL: StringName = &"ChipPanel"
const PLATE_PANEL: StringName = &"PlatePanel"
const SCRIM_PANEL: StringName = &"ScrimPanel"

# Container variations.
const SCREEN_MARGIN: StringName = &"ScreenMargin"  ## MarginContainer: 96 left/right, 64 top/bottom
const SECTION_BOX: StringName = &"SectionBox"  ## VBoxContainer, 48 between groups
const TIGHT_BOX: StringName = &"TightBox"  ## VBoxContainer, 8 (a title and its caption)
const WIDE_ROW: StringName = &"WideRow"  ## HBoxContainer, 24

# Small textures that go with the theme.
const ARROW_LEFT: String = "res://assets/ui/theme/arrow_left.png"
const ARROW_RIGHT: String = "res://assets/ui/theme/arrow_right.png"

static var _theme: Theme


static func get_theme() -> Theme:
	if _theme == null:
		_theme = load(PATH) as Theme
	return _theme


## Give `control` (and everything under it) the shared theme.
static func apply(control: Control) -> void:
	control.theme = get_theme()


## A Label with a variation, in one line: UiTheme.label("ROUND 2", UiTheme.TAG_LABEL).
static func label(text: String, variation: StringName = &"") -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = variation
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## A Button with a variation, wired for hover = focus, motion and sound (UiMotion.wire_button).
## sound: &"confirm" (default) or &"back".
static func button(text: String, variation: StringName = &"", sound: StringName = &"confirm") -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = variation
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size.y = UiPalette.TARGET_PRIMARY if variation == PRIMARY_BUTTON else UiPalette.TARGET_MIN
	UiMotion.wire_button(b, sound)
	return b
