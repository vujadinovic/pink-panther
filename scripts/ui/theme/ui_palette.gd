class_name UiPalette
extends RefCounted
## The "Pink Caper" UI tokens (docs/design/ui-style-guide.md): colors, spacing, radii, outlines,
## motion timings and fonts. The single source of truth: tools/build_ui_theme.gd builds the Theme
## (assets/ui/theme/pink_heist_theme.tres) from these, and `_draw()` code (HUD, backdrops) reads
## them directly. Never write a Color("...") or a spacing number in a UI script: add a token here.

# --- Colors -------------------------------------------------------------------------------
## Screen background (60 %).
const BG := Color("ffe8f1")
## Cards, buttons, fields.
const PAPER := Color("fffbfd")
## Insets, disabled buttons, stripes.
const PAPER_2 := Color("fbe1ec")
## Thin lines, the border of disabled things (shape only, never text).
const LINE := Color("e7c6d5")
## Text, outlines, hard shadows (30 %). 16.4:1 on PAPER.
const INK := Color("2a1530")
## Secondary text. 7.4:1 on PAPER, 6.5:1 on BG.
const INK_SOFT := Color("6a4a63")
## The one accent (10 %): the primary button, the selection, the logo. Big text / shapes only.
const PINK := Color("ff3d96")
## Hover of the primary button.
const PINK_HOT := Color("ff63ad")
## Hover of a secondary button, a selected background.
const PINK_SOFT := Color("ffc9e0")
## Small pink text and the focus ring. 5.1:1 on PAPER, 4.5:1 on BG.
const PINK_DEEP := Color("d0156c")
## The Inspector's color (shapes).
const TRENCH := Color("c98a3e")
## Text in the Inspector's color on light backgrounds. 6.0:1 on PAPER.
const TRENCH_DEEP := Color("8a5518")
## The Inspector's color on a dark HUD plate. 8.6:1 on INK.
const TRENCH_LIGHT := Color("e2b073")
## The Panther's color on a dark HUD plate. 6.6:1 on INK.
const PANTHER_LIGHT := Color("ff6fb3")
const GEM := Color("4fc3f0")
const GEM_LIGHT := Color("c9f1ff")
const GEM_DARK := Color("1f8fc4")
## The exit, success, a good ping.
const GOOD := Color("3fbf6a")
## Success text. 5.2:1 on PAPER.
const GOOD_DEEP := Color("1e7a43")
## Alarm, errors, a bad ping.
const DANGER := Color("e5383b")
## Error text. 6.7:1 on PAPER.
const DANGER_DEEP := Color("b3122a")
## Warnings, a middling ping, the last 30 s. 11:1 on INK.
const AMBER := Color("ffc93c")
## HUD plates over the map.
const PLATE := Color(0.165, 0.082, 0.188, 0.88)
## The dim behind a modal sheet (pause, paywall).
const SCRIM := Color(0.165, 0.082, 0.188, 0.72)
const CLEAR := Color(0, 0, 0, 0)

# --- Spacing (8 px grid with a 4 px half-step) ---------------------------------------------
const XS: int = 4
const S: int = 8
const M: int = 16
const L: int = 24
const XL: int = 32
const XXL: int = 48
const XXXL: int = 64
const HUGE: int = 96

# --- Shape ---------------------------------------------------------------------------------
const R_SM: int = 8
const R_MD: int = 14
const R_LG: int = 24
const R_PILL: int = 999
## Every outline (cards, buttons, fields).
const OUTLINE: int = 4
## The selected card's outline.
const OUTLINE_SELECTED: int = 6
## Hard (unblurred) shadows: a button sits 6 px above it, a card 10 px.
const SHADOW_BUTTON := Vector2(0.0, 6.0)
const SHADOW_CARD := Vector2(8.0, 10.0)
## The focus ring: width and the gap outside the control.
const FOCUS_WIDTH: int = 4
const FOCUS_GAP: int = 6
## The smallest click target and the primary button's height.
const TARGET_MIN: int = 64
const TARGET_PRIMARY: int = 88

# --- Type sizes (px on the 1920x1080 canvas; nothing below 22) -----------------------------
const SIZE_LOGO: int = 132
const SIZE_DISPLAY: int = 88
const SIZE_TITLE: int = 60
const SIZE_HEADING: int = 40
const SIZE_SUBHEADING: int = 30
const SIZE_BODY: int = 28
const SIZE_MUTED: int = 26
const SIZE_CAPTION: int = 22
const SIZE_BUTTON: int = 30
const SIZE_PRIMARY: int = 36
const SIZE_BIG_VALUE: int = 72
const SIZE_HUD: int = 24
const SIZE_HUD_VALUE: int = 40

# --- Motion (seconds) ----------------------------------------------------------------------
const T_HOVER: float = 0.10
const T_PRESS: float = 0.06
const T_RELEASE: float = 0.16
const T_PANEL: float = 0.22
const T_SCREEN_IN: float = 0.28
const T_SCREEN_OUT: float = 0.18
const T_STAGGER: float = 0.045
const T_IRIS_CLOSE: float = 0.40
const T_IRIS_OPEN: float = 0.40
const T_FADE: float = 0.15
const HOVER_SCALE: float = 1.04
## How far a sub-screen slides in / out (px).
const SCREEN_SLIDE: float = 48.0

# --- Fonts ---------------------------------------------------------------------------------
## Titan One (OFL, assets/ui/fonts/OFL_titan_one.txt): logo, titles, big numbers. CAPITALS only.
const TITAN: FontFile = preload("res://assets/ui/fonts/titan_one.ttf")
## Nunito (OFL, assets/ui/fonts/OFL_nunito.txt), variable weight 200-1000: everything else.
const NUNITO: FontFile = preload("res://assets/ui/fonts/nunito.ttf")

static var _fonts: Dictionary = {}


## &"display" = Titan One; a Nunito weight otherwise: &"body" 700, &"bold" 800, &"black" 900.
## For `_draw()` code; Controls get their font from the theme.
static func font(kind: StringName) -> Font:
	if _fonts.has(kind):
		return _fonts[kind] as Font
	var result: Font
	match kind:
		&"display":
			result = TITAN
		&"black":
			result = nunito(900)
		&"bold":
			result = nunito(800)
		_:
			result = nunito(700)
	_fonts[kind] = result
	return result


## Nunito at one weight (a FontVariation on the variable font's "wght" axis).
static func nunito(weight: int) -> FontVariation:
	var variation := FontVariation.new()
	variation.base_font = NUNITO
	variation.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return variation


## The color of a role (shapes, light background). Text on light backgrounds: role_text_color().
static func role_color(role: StringName) -> Color:
	return PINK if role == &"panther" else TRENCH


static func role_text_color(role: StringName) -> Color:
	return PINK_DEEP if role == &"panther" else TRENCH_DEEP


## The role's color on a dark HUD plate.
static func role_hud_color(role: StringName) -> Color:
	return PANTHER_LIGHT if role == &"panther" else TRENCH_LIGHT
