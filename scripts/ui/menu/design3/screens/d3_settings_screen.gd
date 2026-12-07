class_name D3SettingsScreen
extends D3Screen
## Design 3 menu: the SETTINGS screen. STUB: replaced in Phase 3 (see docs/design/ui-style-guide.md).

var _title: Label
var _first: Button


func build() -> void:
	var margin := make_margin()
	var column := VBoxContainer.new()
	column.theme_type_variation = UiTheme.SECTION_BOX
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(column)
	_title = UiTheme.label("SETTINGS", UiTheme.TITLE_LABEL)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	_first = UiTheme.button("BACK", UiTheme.GHOST_BUTTON, &"back")
	_first.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_first.pressed.connect(func() -> void: menu.back())
	column.add_child(_first)


func get_first_focus() -> Control:
	return _first
