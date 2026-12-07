class_name D3Screen
extends Control
## One screen of the design 3 menu ("Pink Caper", docs/design/ui-style-guide.md). The menu
## (D3Menu, main_menu_design3.gd) makes every screen once, keeps it, and shows one at a time with a
## slide + fade. A screen only builds its look and calls the menu's actions (`menu.start_local()`,
## `menu.start_host()`, ...); it never calls Net itself, so the network logic stays in one place.
##
## Rules (style guide): theme variations only (no colors, fonts or sizes in code), containers and
## anchors (no absolute positions), one PrimaryButton, every button made with UiTheme.button()
## (hover = focus, sound, motion), a default focus for the keyboard.
##
## Override: build() (once), on_enter(data), on_exit(), get_first_focus(), handle_back().

## Set by the menu before build().
var menu: D3Menu


## Make the children (once, before the first on_enter). The root is a full-rect Control.
func build() -> void:
	pass


## The screen is shown. data: whatever the caller passed to menu.go_to().
func on_enter(_data: Dictionary) -> void:
	pass


## The screen is hidden (another one is shown, or the menu closes).
func on_exit() -> void:
	pass


## The control that gets the keyboard focus when the screen opens (usually the PrimaryButton).
func get_first_focus() -> Control:
	return null


## Esc / the back button. Return true when handled; false = the menu goes back one screen.
func handle_back() -> bool:
	return false


## A full-rect MarginContainer with the screen margins (UiTheme.SCREEN_MARGIN), added to this
## screen: the usual first child of build().
func make_margin() -> MarginContainer:
	var margin := MarginContainer.new()
	margin.theme_type_variation = UiTheme.SCREEN_MARGIN
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	return margin
