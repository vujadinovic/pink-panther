class_name D3LobbyScreen
extends D3Screen
## Design 3 menu: the LOBBY screen, for the host (big IP, "Waiting for your rival…") and for the
## client (connecting, connected, or the failure with help). There is no ready button: the network
## starts the match the moment both computers are connected, and the scene changes by itself.
## Opened with {"mode": &"host"} or {"mode": &"join", "ip": "x.x.x.x"}. Esc = CANCEL.
## Keyboard: the only buttons are in one row at the bottom (CANCEL / TRY AGAIN + EDIT IP / BACK).

const D3Notice := preload("res://scripts/ui/menu/design3/widgets/d3_notice.gd")
const D3Spinner := preload("res://scripts/ui/menu/design3/widgets/d3_spinner.gd")
const D3RosterSlot := preload("res://scripts/ui/menu/design3/widgets/d3_roster_slot.gd")

enum State { HOST_WAITING, RIVAL_IN, CONNECTING, CONNECTED, FAILED, HOST_LEFT }

## How long the COPY button says "COPIED!" (s).
const COPIED_TIME: float = 1.5

var _state: State = State.HOST_WAITING
var _host_mode: bool = true
var _ip: String = ""
var _elapsed: float = 0.0
var _last_status: String = ""

var _tag: Label
var _host_block: Control
var _ip_label: Label
var _copy: Button
var _others: Label
var _port: Label
var _join_block: Control
var _connecting: Label
var _seconds: Label
var _notice: Control
var _help: Control
var _help_lines: Label
var _roster: Control
var _you: PanelContainer
var _rival: PanelContainer
var _info: Control
var _map_chip_label: Label
var _note: Label
var _cancel: Button
var _try_again: Button
var _edit_ip: Button
var _back: Button
var _copy_serial: int = 0
var _shown_rival: String = ""


func build() -> void:
	var margin := make_margin()
	var column := VBoxContainer.new()
	column.theme_type_variation = UiTheme.SECTION_BOX
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(column)

	_tag = UiTheme.label("", UiTheme.TAG_LABEL)
	_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_tag)

	# Host: the address, the biggest thing on the screen.
	var host := VBoxContainer.new()
	host.theme_type_variation = UiTheme.TIGHT_BOX
	column.add_child(host)
	_host_block = host
	var ask := UiTheme.label("Tell your rival to type this:", UiTheme.SUBHEADING_LABEL)
	ask.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	host.add_child(ask)
	var ip_row := HBoxContainer.new()
	ip_row.theme_type_variation = UiTheme.WIDE_ROW
	ip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	host.add_child(ip_row)
	_ip_label = UiTheme.label("", UiTheme.BIG_VALUE_LABEL)
	ip_row.add_child(_ip_label)
	_copy = UiTheme.button("COPY", UiTheme.PRIMARY_BUTTON)  # the host's one job here: pass the IP on
	_copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_copy.custom_minimum_size.x = 200.0
	_copy.pressed.connect(_on_copy_pressed)
	ip_row.add_child(_copy)
	_others = UiTheme.label("", UiTheme.CAPTION_LABEL)
	_others.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	host.add_child(_others)
	_port = UiTheme.label("", UiTheme.CAPTION_LABEL)
	_port.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	host.add_child(_port)

	# Client: connecting.
	var join := HBoxContainer.new()
	join.theme_type_variation = UiTheme.WIDE_ROW
	join.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(join)
	_join_block = join
	join.add_child(D3Spinner.new())
	var join_text := VBoxContainer.new()
	join_text.theme_type_variation = UiTheme.TIGHT_BOX
	join_text.alignment = BoxContainer.ALIGNMENT_CENTER
	join.add_child(join_text)
	_connecting = UiTheme.label("", UiTheme.HEADING_LABEL)
	join_text.add_child(_connecting)
	_seconds = UiTheme.label("", UiTheme.CAPTION_LABEL)
	join_text.add_child(_seconds)

	_notice = D3Notice.new()
	column.add_child(_notice)

	# The failure's help: three things to check.
	var help := PanelContainer.new()
	help.theme_type_variation = UiTheme.INSET_PANEL
	help.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(help)
	_help = help
	var help_column := VBoxContainer.new()
	help_column.theme_type_variation = UiTheme.TIGHT_BOX
	help.add_child(help_column)
	help_column.add_child(UiTheme.label("Still not working?", UiTheme.SUBHEADING_LABEL))
	_help_lines = UiTheme.label("", UiTheme.MUTED_LABEL)
	help_column.add_child(_help_lines)

	# The two players.
	var roster := HBoxContainer.new()
	roster.theme_type_variation = UiTheme.WIDE_ROW
	roster.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(roster)
	_roster = roster
	_you = D3RosterSlot.new()
	roster.add_child(_you)
	_rival = D3RosterSlot.new()
	roster.add_child(_rival)

	var info := VBoxContainer.new()
	info.theme_type_variation = UiTheme.TIGHT_BOX
	column.add_child(info)
	_info = info
	var chip := PanelContainer.new()
	chip.theme_type_variation = UiTheme.CHIP_PANEL
	chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	info.add_child(chip)
	_map_chip_label = UiTheme.label("", UiTheme.CAPTION_LABEL)
	chip.add_child(_map_chip_label)
	_note = UiTheme.label("The match starts the moment they connect. Roles swap every round.", UiTheme.MUTED_LABEL)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_child(_note)

	var buttons := HBoxContainer.new()
	buttons.theme_type_variation = UiTheme.WIDE_ROW
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(buttons)
	_cancel = UiTheme.button("CANCEL", &"", &"back")
	_cancel.custom_minimum_size.x = 320.0
	_cancel.pressed.connect(_cancel_session)
	buttons.add_child(_cancel)
	_edit_ip = UiTheme.button("EDIT IP")
	_edit_ip.custom_minimum_size.x = 280.0
	_edit_ip.pressed.connect(func() -> void: menu.back())
	buttons.add_child(_edit_ip)
	_back = UiTheme.button("BACK", &"", &"back")
	_back.custom_minimum_size.x = 280.0
	_back.pressed.connect(func() -> void: menu.back())
	buttons.add_child(_back)
	_try_again = UiTheme.button("TRY AGAIN", UiTheme.PRIMARY_BUTTON)
	_try_again.custom_minimum_size.x = 400.0
	_try_again.pressed.connect(_on_try_again)
	buttons.add_child(_try_again)

	menu.status_changed.connect(func(text: String) -> void: _last_status = text)
	menu.session_ready.connect(_on_session_ready)
	menu.session_ended.connect(_on_session_ended)
	menu.connection_failed.connect(_on_connection_failed)
	set_process(false)


func on_enter(data: Dictionary) -> void:
	_host_mode = StringName(data.get("mode", &"host")) == &"host"
	_ip = String(data.get("ip", _ip))
	_elapsed = 0.0
	_shown_rival = ""
	_last_status = ""
	_notice.call("clear")
	if _host_mode:
		_enter_host()
	else:
		_state = State.CONNECTING
		_refresh()
	set_process(true)
	UiMotion.stagger([_tag, _host_block, _join_block, _roster, _info])


func on_exit() -> void:
	set_process(false)


func get_first_focus() -> Control:
	return _focus_target()


## Esc while a session is open = CANCEL; after a failure it is a plain BACK.
func handle_back() -> bool:
	if _state == State.FAILED or _state == State.HOST_LEFT:
		return false
	_cancel_session()
	return true


func _process(delta: float) -> void:
	if _state == State.CONNECTING:
		_elapsed += delta
		_seconds.text = "%d s  ·  The host must have the lobby open, on the same Wi-Fi." % int(_elapsed)
	elif _state == State.HOST_WAITING or _state == State.CONNECTED:
		_poll_names()


# --- States ----------------------------------------------------------------------------------------

func _enter_host() -> void:
	_state = State.HOST_WAITING
	var addresses: PackedStringArray = _sorted_addresses(menu.get_lan_addresses())
	if addresses.is_empty():
		_ip_label.text = "NO NETWORK FOUND"
		_others.text = "Connect this computer to Wi-Fi or a cable, then open the lobby again."
		_copy.visible = false
	else:
		_ip_label.text = addresses[0]
		_copy.visible = true
		_copy.text = "COPY"
		_others.text = ""
	_others.visible = _others.text != ""
	# One quiet line: the port, and other addresses only for when the first one does not work.
	_port.text = "Port %d" % menu.get_port()
	if addresses.size() > 1:
		_port.text += "  ·  if that fails: " + ", ".join(addresses.slice(1))
	_map_chip_label.text = "MAP: " + menu.get_map_name().to_upper()
	_refresh()


## Home networks first (192.168.x.x, 10.x.x.x), then the rest (172.x is often a Docker / VM bridge).
func _sorted_addresses(addresses: PackedStringArray) -> PackedStringArray:
	var home := PackedStringArray()
	var rest := PackedStringArray()
	for address: String in addresses:
		if address.begins_with("192.168.") or address.begins_with("10."):
			home.append(address)
		else:
			rest.append(address)
	home.append_array(rest)
	return home


func _on_session_ready() -> void:
	if not _is_current():
		return
	if _host_mode:
		_state = State.RIVAL_IN
	elif _state == State.CONNECTING:
		_state = State.CONNECTED
	else:
		return
	_refresh()
	UiMotion.pop(_rival)


func _on_connection_failed() -> void:
	_fail()


func _on_session_ended(reason: StringName) -> void:
	if not _is_current():
		return
	match reason:
		&"connection_failed":
			_fail()
		&"host_left":
			if not _host_mode:
				_state = State.HOST_LEFT
				_refresh()
				_notice.call("show_error", "The host left the game.")
		&"peer_left":
			if _host_mode:
				_state = State.HOST_WAITING
				_refresh()
				_notice.call("show_hint", "Your rival left. Waiting for a new player…")
		_:
			pass  # &"left": this computer cancelled


func _fail() -> void:
	if not _is_current() or _host_mode or _state == State.FAILED:
		return
	_state = State.FAILED
	_refresh()
	_notice.call("show_error", "Could not reach %s." % _ip)


## Show what belongs to the state, hide the rest, and give the focus to a visible button.
func _refresh() -> void:
	var waiting: bool = _state == State.HOST_WAITING
	var rival_in: bool = _state == State.RIVAL_IN
	var connecting: bool = _state == State.CONNECTING
	var connected: bool = _state == State.CONNECTED
	var failed: bool = _state == State.FAILED
	var host_left: bool = _state == State.HOST_LEFT

	_tag.text = "LOBBY · YOU ARE THE HOST" if _host_mode else "LOBBY"
	_host_block.visible = _host_mode
	_join_block.visible = connecting
	_help.visible = failed
	_roster.visible = waiting or rival_in or connected
	_info.visible = _host_mode and (waiting or rival_in)
	if connecting:
		_connecting.text = "Connecting to %s…" % _ip
		_seconds.text = "0 s"
		_notice.call("clear")
	elif failed:
		_help_lines.text = "1. Both computers on the same Wi-Fi (not a guest network).\n" \
			+ "2. The host must press HOST first, and allow the game in the firewall (UDP %d).\n" % menu.get_port() \
			+ "3. Turn off VPNs."
	elif rival_in:
		_notice.call("show_success", "Rival connected! Starting…")
	elif connected:
		var role: StringName = menu.get_local_role()
		_notice.call("show_success", "Connected! You play as %s. Starting…" % Roles.display_name(role))
	elif waiting:
		_notice.call("clear")
	_fill_roster()

	_cancel.visible = waiting or rival_in or connecting or connected
	_try_again.visible = failed
	_edit_ip.visible = failed
	_back.visible = host_left
	_wire_buttons()
	var target: Control = _focus_target()
	if target != null and is_visible_in_tree():
		target.grab_focus.call_deferred()


func _fill_roster() -> void:
	var my_role: StringName = menu.get_local_role()
	if my_role == &"" and _host_mode:
		my_role = menu.get_selected_role()
	var other: StringName = Roles.other(my_role) if my_role != &"" else &""
	_you.call("set_player", "YOU", _my_name(), my_role)
	var rival_name: String = menu.get_rival_name()
	if _state == State.HOST_WAITING:
		_rival.call("set_waiting", "RIVAL", "Waiting for your rival", other)
	else:
		_rival.call("set_player", "RIVAL", rival_name if rival_name != "" else "RIVAL", other)


## The rival's name arrives a moment after the connection: refresh the slot when it does.
func _poll_names() -> void:
	if _state != State.CONNECTED and _state != State.RIVAL_IN:
		return
	var rival_name: String = menu.get_rival_name()
	if rival_name != "" and rival_name != _shown_rival:
		_shown_rival = rival_name
		_fill_roster()


func _my_name() -> String:
	return PlayerProfile.get_display_name()


func _focus_target() -> Control:
	# The host waits with the focus on COPY (the primary action), not on CANCEL (Esc cancels too).
	if _state == State.HOST_WAITING and _copy.visible:
		return _copy
	for button: Button in [_try_again, _cancel, _back]:
		if button.visible:
			return button
	return null


func _wire_buttons() -> void:
	if _try_again.visible:
		_try_again.focus_neighbor_left = _edit_ip.get_path()
		_edit_ip.focus_neighbor_right = _try_again.get_path()


# --- Actions ---------------------------------------------------------------------------------------

func _is_current() -> bool:
	return menu != null and menu.get_current_screen_id() == D3Menu.LOBBY


func _cancel_session() -> void:
	menu.cancel_session()
	menu.back()


func _on_try_again() -> void:
	_last_status = ""
	if menu.start_join(_ip):
		return
	_notice.call("show_error", _last_status if _last_status != "" else "Could not start the connection.")


func _on_copy_pressed() -> void:
	DisplayServer.clipboard_set(_ip_label.text)
	_copy.text = "COPIED!"
	_copy_serial += 1
	var serial: int = _copy_serial
	get_tree().create_timer(COPIED_TIME).timeout.connect(func() -> void:
		if serial == _copy_serial and is_instance_valid(_copy):
			_copy.text = "COPY")
