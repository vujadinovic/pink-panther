extends Control
## Every variation of the shared UI theme on one screen (docs/design/ui-style-guide.md).
## Look: godot res://tests/ui/theme_gallery.tscn   Test: godot --headless res://tests/ui/theme_gallery.tscn -- autotest
## The autotest checks that the theme loads and every variation the code names exists in it.


func _ready() -> void:
	UiTheme.apply(self)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(D3Backdrop.new())
	var margin := MarginContainer.new()
	margin.theme_type_variation = UiTheme.SCREEN_MARGIN
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(margin)
	var cols := HBoxContainer.new()
	cols.theme_type_variation = UiTheme.WIDE_ROW
	margin.add_child(cols)

	var a := VBoxContainer.new()
	cols.add_child(a)
	a.add_child(UiTheme.label("PINK HEIST", UiTheme.LOGO_LABEL))
	a.add_child(UiTheme.label("DISPLAY 88", UiTheme.DISPLAY_LABEL))
	a.add_child(UiTheme.label("TITLE 60", UiTheme.TITLE_LABEL))
	a.add_child(UiTheme.label("HEADING 40", UiTheme.HEADING_LABEL))
	a.add_child(UiTheme.label("Subheading 30 (Nunito Black)", UiTheme.SUBHEADING_LABEL))
	a.add_child(UiTheme.label("Body 28: steal the diamond and escape.", &""))
	a.add_child(UiTheme.label("Muted 26: roles swap every round.", UiTheme.MUTED_LABEL))
	a.add_child(UiTheme.label("Caption 22: the smallest text we use.", UiTheme.CAPTION_LABEL))
	a.add_child(UiTheme.label("TAG LABEL · ROUND 2", UiTheme.TAG_LABEL))
	a.add_child(UiTheme.label("✕ Could not reach 192.168.1.20.", UiTheme.ERROR_LABEL))
	a.add_child(UiTheme.label("✓ Connected!", UiTheme.SUCCESS_LABEL))
	a.add_child(UiTheme.label("192.168.1.20", UiTheme.BIG_VALUE_LABEL))

	var b := VBoxContainer.new()
	b.custom_minimum_size.x = 520.0
	cols.add_child(b)
	b.add_child(UiTheme.button("PLAY ON THIS PC", UiTheme.PRIMARY_BUTTON))
	b.add_child(UiTheme.button("HOST A LAN GAME"))
	var off := UiTheme.button("DISABLED")
	off.disabled = true
	b.add_child(off)
	b.add_child(UiTheme.button("SETTINGS", UiTheme.GHOST_BUTTON))
	b.add_child(UiTheme.button("EXIT GAME", UiTheme.DANGER_BUTTON))
	var row := HBoxContainer.new()
	b.add_child(row)
	var left := UiTheme.button("", UiTheme.ICON_BUTTON)
	left.icon = load(UiTheme.ARROW_LEFT)
	row.add_child(left)
	var right := UiTheme.button("", UiTheme.ICON_BUTTON)
	right.icon = load(UiTheme.ARROW_RIGHT)
	row.add_child(right)
	row.add_child(UiTheme.label("I", UiTheme.KEY_CAP_LABEL))
	row.add_child(UiTheme.label("SPACE", UiTheme.KEY_CAP_LABEL))
	var edit := LineEdit.new()
	edit.text = "Pera"
	b.add_child(edit)
	var big := LineEdit.new()
	big.theme_type_variation = UiTheme.BIG_LINE_EDIT
	big.placeholder_text = "192.168.1.20"
	b.add_child(big)
	var slider := HSlider.new()
	slider.value = 70.0
	b.add_child(slider)
	var toggle := CheckButton.new()
	toggle.text = "Full screen"
	toggle.button_pressed = true
	b.add_child(toggle)
	var check := CheckBox.new()
	check.text = "Reduce motion"
	b.add_child(check)

	var c := VBoxContainer.new()
	c.custom_minimum_size.x = 480.0
	cols.add_child(c)
	var card_on := UiTheme.button("PANTHER (selected)", UiTheme.CARD_BUTTON)
	card_on.toggle_mode = true
	card_on.button_pressed = true
	card_on.custom_minimum_size.y = 120.0
	c.add_child(card_on)
	var card_off := UiTheme.button("INSPECTOR", UiTheme.CARD_BUTTON)
	card_off.toggle_mode = true
	card_off.custom_minimum_size.y = 120.0
	c.add_child(card_off)
	var panel := PanelContainer.new()
	panel.theme_type_variation = UiTheme.CARD_PANEL
	panel.add_child(UiTheme.label("Card panel", &""))
	c.add_child(panel)
	var inset := PanelContainer.new()
	inset.theme_type_variation = UiTheme.INSET_PANEL
	inset.add_child(UiTheme.label("Inset panel", UiTheme.MUTED_LABEL))
	c.add_child(inset)
	var chip := PanelContainer.new()
	chip.theme_type_variation = UiTheme.CHIP_PANEL
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	chip.add_child(UiTheme.label("MAP: MUSEUM", UiTheme.CAPTION_LABEL))
	c.add_child(chip)
	var plate := PanelContainer.new()
	plate.theme_type_variation = UiTheme.PLATE_PANEL
	var plate_row := HBoxContainer.new()
	plate.add_child(plate_row)
	plate_row.add_child(UiTheme.label("PERA · PANTHER", UiTheme.HUD_LABEL))
	plate_row.add_child(UiTheme.label("3:42", UiTheme.HUD_VALUE_LABEL))
	c.add_child(plate)
	var bar := ProgressBar.new()
	bar.value = 40.0
	bar.custom_minimum_size.y = 24.0
	c.add_child(bar)

	if "autotest" in OS.get_cmdline_user_args():
		_autotest.call_deferred()


func _autotest() -> void:
	var theme_res: Theme = UiTheme.get_theme()
	var failures: Array[String] = []
	if theme_res == null:
		failures.append("the theme does not load")
	else:
		var names: Array[StringName] = [UiTheme.LOGO_LABEL, UiTheme.DISPLAY_LABEL, UiTheme.TITLE_LABEL,
			UiTheme.HEADING_LABEL, UiTheme.SUBHEADING_LABEL, UiTheme.MUTED_LABEL, UiTheme.CAPTION_LABEL,
			UiTheme.TAG_LABEL, UiTheme.ERROR_LABEL, UiTheme.SUCCESS_LABEL, UiTheme.BIG_VALUE_LABEL,
			UiTheme.KEY_CAP_LABEL, UiTheme.HUD_LABEL, UiTheme.HUD_VALUE_LABEL, UiTheme.PRIMARY_BUTTON,
			UiTheme.GHOST_BUTTON, UiTheme.DANGER_BUTTON, UiTheme.ICON_BUTTON, UiTheme.CARD_BUTTON,
			UiTheme.BIG_LINE_EDIT, UiTheme.CARD_PANEL, UiTheme.SHEET_PANEL, UiTheme.INSET_PANEL,
			UiTheme.CHIP_PANEL, UiTheme.PLATE_PANEL, UiTheme.SCRIM_PANEL, UiTheme.SCREEN_MARGIN, UiTheme.HUD_COUNTDOWN_LABEL,
			UiTheme.SECTION_BOX, UiTheme.TIGHT_BOX, UiTheme.WIDE_ROW]
		for n: StringName in names:
			if theme_res.get_type_variation_base(n) == &"":
				failures.append("missing variation %s" % n)
	for f: String in failures:
		print("FAIL: ", f)
	print("THEME GALLERY TEST: ", "PASS" if failures.is_empty() else "FAIL")
	get_tree().quit(0 if failures.is_empty() else 1)
