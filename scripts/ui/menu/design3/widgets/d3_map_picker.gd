extends PanelContainer
## Design 3 widget: the map picker. [<] a preview of the layout [>], the map's name and "MAP 3 / 8".
## A new map (MapCatalog.is_new) gets a pink NEW badge next to its name.
## A paid map this computer has not unlocked is dimmed with a LOCKED tag and a DONATE TO UNLOCK button.
## Left / Right on an arrow button step the map (Enter / click too). It only calls the menu's
## step_map() and open_paywall() and listens to map_changed. No class_name: preload this script.

const D3MapPreview := preload("res://scripts/ui/menu/design3/widgets/d3_map_preview.gd")

## The preview's smallest size (canvas px).
@export var preview_min_size: Vector2 = Vector2(520.0, 220.0)

var menu: D3Menu
var prev_button: Button
var next_button: Button
var donate_button: Button

var _preview: Control
var _name: Label
var _new_badge: PanelContainer
var _count: Label
var _lock_tag: Label
var _lock_hint: Label


func setup(owner_menu: D3Menu) -> void:
	menu = owner_menu
	theme_type_variation = UiTheme.CARD_PANEL
	var column := VBoxContainer.new()
	column.theme_type_variation = UiTheme.TIGHT_BOX
	add_child(column)

	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(row)
	prev_button = _arrow_button(UiTheme.ARROW_LEFT, -1)
	row.add_child(prev_button)
	_preview = D3MapPreview.new()
	_preview.custom_minimum_size = preview_min_size
	_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(_preview)
	next_button = _arrow_button(UiTheme.ARROW_RIGHT, 1)
	row.add_child(next_button)

	var title_row := HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override(&"separation", 12)
	column.add_child(title_row)
	_new_badge = _make_new_badge()
	title_row.add_child(_new_badge)
	_name = UiTheme.label("", UiTheme.HEADING_LABEL)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_row.add_child(_name)
	var meta := HBoxContainer.new()
	meta.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(meta)
	_count = UiTheme.label("", UiTheme.CAPTION_LABEL)
	meta.add_child(_count)
	_lock_tag = UiTheme.label("· LOCKED", UiTheme.TAG_LABEL)
	meta.add_child(_lock_tag)
	_lock_hint = UiTheme.label("A paid map. Donate to unlock it, or pick another.", UiTheme.CAPTION_LABEL)
	_lock_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lock_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_lock_hint)
	donate_button = UiTheme.button("DONATE TO UNLOCK")
	donate_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	donate_button.pressed.connect(func() -> void: menu.open_paywall())
	column.add_child(donate_button)

	menu.map_changed.connect(refresh)
	refresh()


## Redraw for the menu's current map (the menu emits map_changed; call it also on screen entry).
func refresh() -> void:
	if menu == null:
		return
	var locked: bool = menu.is_map_locked()
	_preview.call("show_map", menu.get_map_path())
	_preview.call("set_locked", locked)
	_name.text = menu.get_map_name().to_upper()
	_new_badge.visible = MapCatalog.is_new(menu.get_map_id())
	var index: int = 0
	var maps: Array[Dictionary] = MapCatalog.list_maps()
	for i in maps.size():
		if maps[i]["id"] == menu.get_map_id():
			index = i
	_count.text = "MAP %d / %d" % [index + 1, menu.get_map_count()]
	_lock_tag.visible = locked
	_lock_hint.visible = locked
	donate_button.visible = locked
	var several: bool = menu.get_map_count() > 1
	prev_button.disabled = not several
	next_button.disabled = not several


## A small pink "NEW" plate (white text on PINK_DEEP: readable, matches the theme's accents).
func _make_new_badge() -> PanelContainer:
	var badge := PanelContainer.new()
	badge.name = "NewBadge"
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var box := StyleBoxFlat.new()
	box.bg_color = UiPalette.PINK_DEEP
	box.set_corner_radius_all(8)
	box.content_margin_left = 12.0
	box.content_margin_right = 12.0
	box.content_margin_top = 2.0
	box.content_margin_bottom = 2.0
	badge.add_theme_stylebox_override(&"panel", box)
	var text := UiTheme.label("NEW", UiTheme.TAG_LABEL)
	text.add_theme_color_override(&"font_color", UiPalette.PAPER)
	badge.add_child(text)
	return badge


func _arrow_button(icon_path: String, step: int) -> Button:
	var button := UiTheme.button("", UiTheme.ICON_BUTTON)
	button.icon = load(icon_path) as Texture2D
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.custom_minimum_size = Vector2(UiPalette.TARGET_MIN, UiPalette.TARGET_MIN)
	button.tooltip_text = "Previous map" if step < 0 else "Next map"
	button.pressed.connect(func() -> void: menu.step_map(step))
	# Left on the left arrow and Right on the right arrow step the map too (the other direction
	# moves the focus as usual).
	button.gui_input.connect(func(event: InputEvent) -> void:
		var action: StringName = &"ui_left" if step < 0 else &"ui_right"
		if event.is_action_pressed(action) and not button.disabled:
			button.accept_event()
			menu.step_map(step)
			UiSfx.play(&"hover")
			UiMotion.press(button))
	return button
