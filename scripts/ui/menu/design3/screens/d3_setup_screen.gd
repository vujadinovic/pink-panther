class_name D3SetupScreen
extends D3Screen
## Design 3 menu: the SETUP screen. Pick the character and the map, then START (local) or OPEN LOBBY
## (host). Opened with {"mode": &"local"} or {"mode": &"host"}. Two role cards (D3RoleCard) on the left,
## the map picker (D3MapPicker) on the right, BACK and the primary button at the bottom. Keyboard:
## the primary button has the focus; Left / Right move between the cards; Up / Down reach the map
## arrows (Left / Right there step the map); Esc = BACK.

const D3RoleCard := preload("res://scripts/ui/menu/design3/widgets/d3_role_card.gd")
const D3MapPicker := preload("res://scripts/ui/menu/design3/widgets/d3_map_picker.gd")
const D3Notice := preload("res://scripts/ui/menu/design3/widgets/d3_notice.gd")

const GOALS: Dictionary = {
	Roles.PANTHER: "Steal the diamond and escape.",
	Roles.CLOUSEAU: "Catch the thief before time runs out.",
}
const NAMES: Dictionary = {
	Roles.PANTHER: "PINK PANTHER",
	Roles.CLOUSEAU: "THE INSPECTOR",
}

var _mode: StringName = &"local"
var _title: Label
var _caption: Label
var _cards: Dictionary = {}
var _picker: PanelContainer
var _notice: Control
var _back: Button
var _start: Button
var _last_status: String = ""


func build() -> void:
	var margin := make_margin()
	var column := VBoxContainer.new()
	column.theme_type_variation = UiTheme.SECTION_BOX
	margin.add_child(column)

	var header := VBoxContainer.new()
	header.theme_type_variation = UiTheme.TIGHT_BOX
	column.add_child(header)
	_title = UiTheme.label("", UiTheme.TITLE_LABEL)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_child(_title)
	_caption = UiTheme.label("", UiTheme.MUTED_LABEL)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_child(_caption)
	header.add_child(_centered(UiTheme.label("Roles swap every round.", UiTheme.CAPTION_LABEL)))

	var body := HBoxContainer.new()
	body.theme_type_variation = UiTheme.WIDE_ROW
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)

	var left := VBoxContainer.new()
	left.theme_type_variation = UiTheme.TIGHT_BOX
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.1
	body.add_child(left)
	left.add_child(UiTheme.label("CHARACTER", UiTheme.TAG_LABEL))
	var cards := HBoxContainer.new()
	cards.theme_type_variation = UiTheme.WIDE_ROW
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(cards)
	for role: StringName in Roles.ALL:
		var card: Button = D3RoleCard.new()
		card.call("setup", role, NAMES[role], GOALS[role])
		card.pressed.connect(_on_card_pressed.bind(role))
		cards.add_child(card)
		_cards[role] = card

	var right := VBoxContainer.new()
	right.theme_type_variation = UiTheme.TIGHT_BOX
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	right.add_child(UiTheme.label("MAP", UiTheme.TAG_LABEL))
	_picker = D3MapPicker.new()
	_picker.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_picker.call("setup", menu)
	right.add_child(_picker)

	_notice = D3Notice.new()
	column.add_child(_notice)

	var bottom := HBoxContainer.new()
	bottom.theme_type_variation = UiTheme.WIDE_ROW
	column.add_child(bottom)
	_back = UiTheme.button("BACK", UiTheme.GHOST_BUTTON, &"back")
	_back.custom_minimum_size.x = 240.0
	_back.pressed.connect(func() -> void: menu.back())
	bottom.add_child(_back)
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(spacer)
	_start = UiTheme.button("START", UiTheme.PRIMARY_BUTTON)
	_start.custom_minimum_size.x = 480.0
	_start.pressed.connect(_on_start_pressed)
	bottom.add_child(_start)

	_wire_focus()
	menu.role_changed.connect(func(_role: StringName) -> void: _sync_roles())
	menu.status_changed.connect(func(text: String) -> void: _last_status = text)


func on_enter(data: Dictionary) -> void:
	_mode = StringName(data.get("mode", _mode))
	var local: bool = _mode == &"local"
	_title.text = "LOCAL GAME" if local else "HOST A LAN GAME"
	_caption.text = "Two players, one keyboard. Player 1 (WASD) starts as:" if local \
		else "You start as the character you pick. Your rival gets the other one."
	_start.text = "START" if local else "OPEN LOBBY"
	_notice.call("clear")
	_sync_roles()
	_picker.call("refresh")
	UiMotion.stagger([_title, _caption, _cards[Roles.PANTHER], _cards[Roles.CLOUSEAU], _picker])


func get_first_focus() -> Control:
	return _start


# --- Internals -----------------------------------------------------------------------------------

func _centered(label: Label) -> Label:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _on_card_pressed(role: StringName) -> void:
	menu.set_selected_role(role)
	_sync_roles()  # also puts a toggled-off card back on when the selected card was clicked again


## The selected card is pressed; the chips say who plays what.
func _sync_roles() -> void:
	var local: bool = _mode == &"local"
	var chosen: StringName = menu.get_selected_role()
	for role: StringName in Roles.ALL:
		var card: Button = _cards[role]
		var selected: bool = role == chosen
		card.call("set_selected", selected)
		if local:
			card.call("set_chip", "P1 · WASD" if selected else "P2 · ARROWS")
		else:
			card.call("set_chip", "YOU" if selected else "YOUR RIVAL")


func _on_start_pressed() -> void:
	if _mode == &"local":
		menu.start_local()
		return
	_notice.call("clear")
	if menu.start_host() or menu.is_paywall_open():
		return
	var text: String = _last_status if _last_status != "" else "Could not open the lobby."
	_notice.call("show_error", text)


## Keyboard neighbors, explicit so the two columns and the bottom row behave the same everywhere.
func _wire_focus() -> void:
	var panther: Button = _cards[Roles.PANTHER]
	var clouseau: Button = _cards[Roles.CLOUSEAU]
	var prev: Button = _picker.get("prev_button")
	var next: Button = _picker.get("next_button")
	var donate: Button = _picker.get("donate_button")
	panther.focus_neighbor_right = clouseau.get_path()
	clouseau.focus_neighbor_left = panther.get_path()
	clouseau.focus_neighbor_right = prev.get_path()
	prev.focus_neighbor_top = clouseau.get_path()
	next.focus_neighbor_top = clouseau.get_path()
	prev.focus_neighbor_right = next.get_path()
	next.focus_neighbor_left = prev.get_path()
	for card: Button in [panther, clouseau]:
		card.focus_neighbor_bottom = _start.get_path()
	donate.focus_neighbor_bottom = _start.get_path()
	donate.focus_neighbor_top = prev.get_path()
	_update_map_neighbors()
	menu.map_changed.connect(_update_map_neighbors)
	_start.focus_neighbor_top = panther.get_path()
	_start.focus_neighbor_left = _back.get_path()
	_back.focus_neighbor_right = _start.get_path()
	_back.focus_neighbor_top = panther.get_path()


## The DONATE button only exists for a locked map: the arrows go down to it, or to START.
func _update_map_neighbors() -> void:
	var below: Control = _picker.get("donate_button") if menu.is_map_locked() else _start
	for arrow: Button in [_picker.get("prev_button"), _picker.get("next_button")]:
		arrow.focus_neighbor_bottom = below.get_path()
