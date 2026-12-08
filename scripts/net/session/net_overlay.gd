extends CanvasLayer
## Network overlay on top of the match HUD (only in a network session; Net adds it to the match):
## the ping in the top-right corner and the end-of-match buttons (Rematch for the host, Main menu).

const FONT_SIZE: int = 32
## Ping colors: good below GOOD_MS, playable below OK_MS, bad above.
const GOOD_MS: int = 60
const OK_MS: int = 150

var _ping_label: Label
var _end_box: BoxContainer
var _rematch_button: Button
var _wait_label: Label
var _design2: bool = false
## Design 3 ("Pink Caper"): the ping is a plate chip, the end buttons sit side by side under the card.
var _design3: bool = false
var _ping_plate: PanelContainer
var _end_shown: bool = false


func _ready() -> void:
	layer = 20
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_design3 = ABTest.get_variant(ABConfig.MENU_EXPERIMENT) == &"design3"
	if _design3:
		_build_design3(root)
		return

	_ping_label = Label.new()
	_ping_label.add_theme_font_size_override("font_size", FONT_SIZE)
	_ping_label.add_theme_constant_override("outline_size", 8)
	_ping_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_ping_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ping_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_ping_label.offset_left = -600.0
	_ping_label.offset_right = -24.0
	_ping_label.offset_top = 80.0
	_ping_label.offset_bottom = 124.0
	root.add_child(_ping_label)

	_end_box = VBoxContainer.new()
	_end_box.set_anchors_preset(Control.PRESET_CENTER)
	_end_box.offset_left = -220.0
	_end_box.offset_right = 220.0
	# End buttons in the style of this launch's menu design (A/B test, scripts/ab/); the end banner
	# of the same design sits above them (match_hud.gd).
	_design2 = ABTest.get_variant(ABConfig.MENU_EXPERIMENT) == &"design2"
	_end_box.offset_top = 170.0 if _design2 else 150.0
	_end_box.offset_bottom = 380.0 if _design2 else 360.0
	_end_box.add_theme_constant_override("separation", 16 if _design2 else 22)
	_end_box.visible = false
	root.add_child(_end_box)

	_rematch_button = _make_button("REMATCH", Net.request_rematch)
	if _design2:
		_wait_label = Label.new()
		_wait_label.text = "Waiting for the host..."
		_wait_label.add_theme_font_size_override("font_size", FONT_SIZE)
		_wait_label.add_theme_font_override("font", D2Style.BOLD)
		_wait_label.add_theme_color_override("font_color", Color.WHITE)
	else:
		_wait_label = D1Style.label("Waiting for the host...", &"bold", 30, D1Style.INK)
	_wait_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_box.add_child(_wait_label)
	_make_button("MAIN MENU", Net.go_to_menu)


func _process(_delta: float) -> void:
	if _design3:
		_process_design3()
		return
	var ping: int = Net.get_ping_ms()
	if ping < 0:
		_ping_label.text = "PING -- (no connection)" if not Net.is_host() else "PING -- (waiting)"
		_ping_label.modulate = Color("ff5555")
	else:
		_ping_label.text = "PING %d ms" % ping
		_ping_label.modulate = Color("6fe07a") if ping < GOOD_MS else (Color("ffd24a") if ping < OK_MS else Color("ff5555"))
	var ended: bool = MatchState.phase == MatchTypes.Phase.ENDED
	# The buttons wait for the end animation (the catch, the escape) like the end banner does.
	var show_end: bool = ended and EndCutscene.banner_ready()
	_end_box.visible = show_end
	if show_end:
		_place_end_box()
		var can_rematch: bool = Net.is_host() and Net.get_other_peer_id() != 0
		_rematch_button.visible = can_rematch
		if MatchSeries.active:
			_rematch_button.text = MatchSeries.continue_label()
		_wait_label.visible = not Net.is_host()


## Right under the end banner's card (it centers itself with the buttons; D1EndBanner / D2EndBanner).
func _place_end_box() -> void:
	var banner: Node = get_tree().get_first_node_in_group("end_banner")
	if banner == null or not banner.has_method("get_card_bottom"):
		return
	var root := _end_box.get_parent() as Control
	if _design3:
		_end_box.offset_top = float(banner.call("get_card_bottom")) + float(UiPalette.L)
		_end_box.offset_bottom = _end_box.offset_top
		return
	var top: float = float(banner.call("get_card_bottom")) + 24.0 - root.size.y * 0.5
	_end_box.offset_top = top
	_end_box.offset_bottom = top + 210.0


func _make_button(text: String, action: Callable) -> Button:
	var button: Button
	if _design2:
		button = Button.new()
		button.text = text
		button.custom_minimum_size = Vector2(440.0, 72.0)
		D2Style.style_small_button(button, D2Style.INK, D2Style.CREAM, D2Style.PINK, 28)
	else:
		button = D1Style.button(text, Vector2(440.0, 72.0), 30)
	button.pressed.connect(action)
	_end_box.add_child(button)
	return button


# --- Design 3 ("Pink Caper", docs/design/ui-style-guide.md) -----------------------------------------

func _build_design3(root: Control) -> void:
	UiTheme.apply(root)
	# The ping: a small plate chip in the top-right corner (under the HUD's top bar).
	_ping_plate = PanelContainer.new()
	_ping_plate.theme_type_variation = UiTheme.PLATE_PANEL
	_ping_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ping_plate.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_ping_plate.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_ping_plate.offset_right = -float(UiPalette.L)
	_ping_plate.offset_top = float(UiPalette.HUGE)
	root.add_child(_ping_plate)
	_ping_label = UiTheme.label("", UiTheme.HUD_LABEL)
	_ping_plate.add_child(_ping_label)

	# The end buttons: side by side, centered, right under the end banner's card (_place_end_box).
	var row := HBoxContainer.new()
	row.theme_type_variation = UiTheme.WIDE_ROW
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_preset(Control.PRESET_CENTER_TOP)
	row.anchor_left = 0.0
	row.anchor_right = 1.0
	row.offset_left = 0.0
	row.offset_right = 0.0
	row.visible = false
	root.add_child(row)
	_end_box = row

	# The rematch button must come before MAIN MENU (tests/net1/net_edge_test.gd finds them in this
	# order and by text), and there must be no other Buttons here.
	_rematch_button = UiTheme.button("REMATCH", UiTheme.PRIMARY_BUTTON)
	_rematch_button.custom_minimum_size.x = float(UiPalette.HUGE) * 4.0
	_rematch_button.pressed.connect(Net.request_rematch)
	_end_box.add_child(_rematch_button)
	var wait_panel := PanelContainer.new()
	wait_panel.theme_type_variation = UiTheme.INSET_PANEL
	wait_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wait_label = UiTheme.label("Waiting for the host...", UiTheme.MUTED_LABEL)
	_wait_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wait_panel.add_child(_wait_label)
	_end_box.add_child(wait_panel)
	var menu_button := UiTheme.button("MAIN MENU", &"", &"back")
	menu_button.custom_minimum_size.x = float(UiPalette.HUGE) * 3.0
	menu_button.pressed.connect(Net.go_to_menu)
	_end_box.add_child(menu_button)


func _process_design3() -> void:
	var ping: int = Net.get_ping_ms()
	var quality: Color = UiPalette.DANGER
	if ping < 0:
		_ping_label.text = "PING -- (no connection)" if not Net.is_host() else "PING -- (waiting)"
	else:
		_ping_label.text = "PING %d ms" % ping
		quality = UiPalette.GOOD if ping < GOOD_MS else (UiPalette.AMBER if ping < OK_MS else UiPalette.DANGER)
	_ping_label.add_theme_color_override("font_color", quality)

	var ended: bool = MatchState.phase == MatchTypes.Phase.ENDED
	# The buttons wait for the end animation (the catch, the escape) like the end banner does.
	var show_end: bool = ended and EndCutscene.banner_ready()
	_end_box.visible = show_end
	if show_end:
		_place_end_box()
		var can_rematch: bool = Net.is_host() and Net.get_other_peer_id() != 0
		_rematch_button.visible = can_rematch
		if MatchSeries.active:
			_rematch_button.text = MatchSeries.continue_label()
		_wait_label.get_parent().visible = not Net.is_host()
		if not _end_shown:
			# Enter = next round for the host. The client gets no focus: Space (roll) must not leave the game.
			if can_rematch:
				_rematch_button.grab_focus()
			UiMotion.stagger(_end_box.get_children(), true)
	_end_shown = show_end
