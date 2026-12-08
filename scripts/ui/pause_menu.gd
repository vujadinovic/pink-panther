class_name PauseMenu
extends CanvasLayer
## The Esc menu of a match (Match adds one to every match scene). Esc opens and closes it.
##
## - One computer (local game): the game pauses. RESUME, RESTART GAME (the series from round 1 again; a
##   single match, `-- local`, restarts that match), MAIN MENU, EXIT GAME.
## - Network: nothing pauses (the other player goes on), only this player's character stops reading the
##   keyboard. RESUME, MAIN MENU (leaves the session), EXIT GAME.
##
## Drawn in the style of this launch's menu design (A/B test), like the end buttons (net_overlay.gd).

## Above the match HUD, the SeriesHud (19) and the NetOverlay (20).
const LAYER: int = 30
const BUTTON_SIZE := Vector2(480.0, 72.0)
const DIM_COLOR := Color(0.07, 0.03, 0.09, 0.72)

var resume_button: Button
var restart_button: Button  ## null over the network
var main_menu_button: Button
var exit_button: Button

var _root: Control
var _design2: bool = false
## Design 3 ("Pink Caper"): scrim + sheet from the shared theme (docs/design/ui-style-guide.md, section 8).
var _design3: bool = false
var _scrim: Control
var _sheet: Control
var _networked: bool = false
## True while this menu holds the scene tree paused (local game).
var _paused_tree: bool = false
var _opened_msec: int = 0
## Network: keyboards switched off while the menu is open.
var _muted: Array[LocalKeyboardInput] = []


func _ready() -> void:
	name = "PauseMenu"
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	Net.disconnected.connect(_on_net_disconnected)


func _exit_tree() -> void:
	# The match may be replaced while the menu is open (the next network round, the host leaving).
	_release()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		if is_open():
			close()
		else:
			open()
		return
	if not is_open() or get_viewport().gui_get_focus_owner() != null:
		return
	# Over the network no button has the focus at first (a roll key must not press one): the first
	# up / down gives it to RESUME.
	if event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_up"):
		get_viewport().set_input_as_handled()
		resume_button.grab_focus()


func _process(_delta: float) -> void:
	if is_open() and _networked:
		_mute_keyboards()  # also characters that spawn while the menu is open


func is_open() -> bool:
	return _root != null and _root.visible


func open() -> void:
	if is_open():
		return
	_build()
	_root.visible = true
	if _design3:
		_play_entrance()
	_opened_msec = Time.get_ticks_msec()
	get_viewport().gui_release_focus()
	if _networked:
		_mute_keyboards()
	else:
		_paused_tree = true
		get_tree().paused = true
		resume_button.grab_focus()


func close() -> void:
	if not is_open():
		return
	_root.visible = false
	get_viewport().gui_release_focus()
	_release()


## Local game: the whole game again, from round 1 (a single match restarts).
func restart_game() -> void:
	if Net.is_networked():
		return
	close()
	var director := get_tree().get_first_node_in_group("series_director") as SeriesDirector
	if MatchSeries.active and director != null:
		director.restart_series()
		return
	MatchState.reset()
	get_tree().reload_current_scene()


## Leave the match (and the network session) and open the main menu.
func go_to_main_menu() -> void:
	close()
	if MatchSeries.active:
		MapCatalog.selected_id = MatchSeries.first_map_id  # the menu shows the map picked there
	Net.leave()
	# A match left in the middle must not go on ticking behind the menu (and end by "time up").
	MatchState.reset()
	Net.go_to_menu()


func exit_game() -> void:
	close()
	Net.leave()  # the other computer hears about it at once
	get_tree().quit()


## Undo what opening did: unpause, give the keyboard back.
func _release() -> void:
	if _paused_tree:
		_paused_tree = false
		get_tree().paused = false
		# The end screens wait in real time for the end animation, which stood still.
		EndCutscene.postpone(Time.get_ticks_msec() - _opened_msec)
	for keyboard: LocalKeyboardInput in _muted:
		if is_instance_valid(keyboard):
			keyboard.enabled = true
	_muted.clear()


func _mute_keyboards() -> void:
	for node: Node in get_tree().get_nodes_in_group("characters"):
		var character := node as Character
		if character == null:
			continue
		var keyboard := character.input as LocalKeyboardInput
		if keyboard != null and keyboard.enabled:
			keyboard.enabled = false
			_muted.append(keyboard)


## Client: the host left, Net opens the menu next. The abandoned match must not go on ticking there.
func _on_net_disconnected(reason: StringName) -> void:
	if reason == Net.END_HOST_LEFT:
		MatchState.reset()


## Built on every opening: local and network show different buttons (a client can leave a session).
func _build() -> void:
	if _root != null:
		remove_child(_root)
		_root.queue_free()
	_networked = Net.is_networked()
	var arm: StringName = ABTest.get_variant(ABConfig.MENU_EXPERIMENT)
	_design2 = arm == &"design2"
	_design3 = arm == &"design3"
	restart_button = null

	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)
	if _design3:
		_build_design3()
		return

	var dim := ColorRect.new()
	dim.color = DIM_COLOR
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)  # also blocks clicks on the buttons under the menu

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var panel := PanelContainer.new()
	var panel_box: StyleBox
	if _design2:
		panel_box = D2Style.box(D2Style.PAPER, 24, D2Style.PINK_INK, 5)
	else:
		panel_box = D1Style.box(D1Style.BG, D1Style.INK, 4.0, D1Style.INK)
	panel_box.content_margin_left = 56.0
	panel_box.content_margin_right = 56.0
	panel_box.content_margin_top = 36.0
	panel_box.content_margin_bottom = 40.0
	panel.add_theme_stylebox_override("panel", panel_box)
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 22)
	panel.add_child(column)

	_add_label(column, "MENU" if _networked else "PAUSED", 56, true)
	if _networked:
		_add_label(column, "The match is still running!", 28, false)

	resume_button = _add_button(column, "RESUME", close)
	if not _networked:
		restart_button = _add_button(column, "RESTART GAME", restart_game)
	main_menu_button = _add_button(column, "MAIN MENU", go_to_main_menu)
	exit_button = _add_button(column, "EXIT GAME", exit_game)

	_add_label(column, "ESC: back to the game", 24, false)


func _add_label(column: VBoxContainer, text: String, font_size: int, title: bool) -> void:
	var label: Label
	if _design2:
		label = D2Style.label(text, D2Style.BLACK if title else D2Style.BOLD, font_size,
				D2Style.PINK_INK if title else D2Style.PLUM, 1)
	else:
		label = D1Style.label(text, &"title" if title else &"bold", font_size, D1Style.INK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(label)


func _add_button(column: VBoxContainer, text: String, action: Callable) -> Button:
	var button: Button
	if _design2:
		button = Button.new()
		button.text = text
		button.custom_minimum_size = BUTTON_SIZE
		D2Style.style_small_button(button, D2Style.INK, D2Style.CREAM, D2Style.PINK, 28)
	else:
		button = D1Style.button(text, BUTTON_SIZE, 30)
	button.pressed.connect(action)
	column.add_child(button)
	return button


# --- Design 3 ("Pink Caper") --------------------------------------------------------------------

func _build_design3() -> void:
	UiTheme.apply(_root)
	_scrim = Panel.new()
	_scrim.theme_type_variation = UiTheme.SCRIM_PANEL
	_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP  # also blocks clicks on whatever is under the menu
	_root.add_child(_scrim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)

	var sheet := PanelContainer.new()
	sheet.theme_type_variation = UiTheme.SHEET_PANEL
	center.add_child(sheet)
	_sheet = sheet

	var column := VBoxContainer.new()
	column.custom_minimum_size.x = BUTTON_SIZE.x  # the default box: 16 between the buttons
	sheet.add_child(column)

	var title := UiTheme.label("MENU" if _networked else "PAUSED", UiTheme.TITLE_LABEL)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	if _networked:
		var note := UiTheme.label("The match is still running!", UiTheme.MUTED_LABEL)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(note)

	resume_button = _add_button3(column, "RESUME", close, UiTheme.PRIMARY_BUTTON)
	if not _networked:
		restart_button = _add_button3(column, "RESTART GAME", restart_game)
	main_menu_button = _add_button3(column, "MAIN MENU", go_to_main_menu)
	exit_button = _add_button3(column, "EXIT GAME", exit_game, UiTheme.DANGER_BUTTON, &"back")

	var hint := HBoxContainer.new()
	hint.theme_type_variation = UiTheme.TIGHT_BOX
	hint.alignment = BoxContainer.ALIGNMENT_CENTER
	hint.add_child(UiTheme.label("ESC", UiTheme.KEY_CAP_LABEL))
	var caption := UiTheme.label("back to the game", UiTheme.CAPTION_LABEL)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.add_child(caption)
	column.add_child(hint)


## A themed button; the gap between two buttons is the column's separation.
func _add_button3(column: VBoxContainer, text: String, action: Callable,
		variation: StringName = &"", sound: StringName = &"confirm") -> Button:
	var button: Button = UiTheme.button(text, variation, sound)
	button.pressed.connect(action)
	column.add_child(button)
	return button


## A short entrance: the scrim fades in, the sheet fades and rises (runs while the tree is paused).
func _play_entrance() -> void:
	if UiMotion.reduced():
		_scrim.modulate.a = 1.0
		return
	_scrim.modulate.a = 0.0
	UiMotion.tween(_scrim).tween_property(_scrim, "modulate:a", 1.0, UiPalette.T_FADE)
	UiMotion.enter(_sheet, 0.0, false)
