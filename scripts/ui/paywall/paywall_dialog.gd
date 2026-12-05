class_name PaywallDialog
extends Control
## The donation dialog over a menu: unlocks a paid map (MapCatalog.PAID_MAPS) through the payment
## server. The same look in both menu designs. Add it to the tree, then call open(map_id).
## States: "loading" (catalog or order on its way) -> "choose" (pick a charity) -> "waiting" (the
## browser is open) -> "paid" / "failed"; "error" when a request could not be done.
## It frees itself when closed (CANCEL / CLOSE / OK / Esc) and keeps keyboard focus off the menu
## behind it while it is open. Talks to the server only through its PaymentClient child.

signal closed(unlocked: bool)

const PANEL_SIZE := Vector2(760.0, 520.0)
const PANEL_BG := Color("1f1026")
const TEXT := Color("fff0f5")
const BUTTON_HEIGHT: float = 60.0

var _client: PaymentClient
var _state: String = "loading"
var _map_id: String = ""
var _product: Dictionary = {}
var _charities: Array = []
var _charity_id: String = ""
## True when the last request was an order (TRY AGAIN in "error" repeats it), false for the catalog.
var _ordering: bool = false

var _title: Label
var _message: Label
var _note: Label
var _charity_box: VBoxContainer
var _donate_button: Button
var _open_button: Button
var _check_button: Button
var _retry_button: Button
var _ok_button: Button
var _cancel_button: Button


func _ready() -> void:
	_build()
	_client = PaymentClient.new()
	add_child(_client)
	_client.catalog_loaded.connect(_on_catalog_loaded)
	_client.purchase_started.connect(_on_purchase_started)
	_client.purchase_finished.connect(_on_purchase_finished)
	_client.request_failed.connect(_on_request_failed)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)


## Show the dialog for a map and start loading the catalog.
func open(map_id: String) -> void:
	_map_id = map_id
	show()
	_load_catalog()


func get_client() -> PaymentClient:
	return _client


func get_state() -> String:
	return _state


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


# --- Flow -----------------------------------------------------------------------

func _load_catalog() -> void:
	_ordering = false
	_set_state("loading", "Loading...")
	_client.fetch_catalog()


func _donate() -> void:
	_ordering = true
	_set_state("loading", "Loading...")
	_client.start_purchase(String(_product.get("product_id", "")), _charity_id)


func _on_catalog_loaded(products: Array, charities: Array) -> void:
	_product = {}
	for entry: Variant in products:
		var product := entry as Dictionary
		if String(product.get("map_id", "")) == _map_id:
			_product = product
	_charities = charities
	if _product.is_empty() or _charities.is_empty():
		_set_state("error", "This map cannot be unlocked right now.")
		return
	_fill_charities()
	_show_choose()


func _show_choose() -> void:
	var map_name: String = MapCatalog.get_map_name(_map_id)
	var amount: String = String(_product.get("amount", ""))
	var currency: String = String(_product.get("currency", "RSD"))
	_donate_button.text = "DONATE %s %s" % [amount.trim_suffix(".00"), currency]
	_set_state("choose", "Donate %s %s to a cause you pick and %s is yours for good." % [amount, currency, map_name])


func _on_purchase_started(_order_id: String, _pay_url: String) -> void:
	_set_state("waiting", "Finish the payment in your browser. Waiting for confirmation...")


func _on_purchase_finished(_order_id: String, _finished_map_id: String, status: String) -> void:
	if status == PaymentClient.STATUS_PAID:
		_set_state("paid", "THANK YOU! %s IS UNLOCKED." % MapCatalog.get_map_name(_map_id).to_upper())
	elif status == PaymentClient.STATUS_FAILED:
		var reason: String = _client.get_last_message()
		_set_state("failed", "The payment did not go through: %s" % (reason if reason != "" else "no reason given"))
	else:
		_set_state("failed", "The payment timed out.")


func _on_request_failed(error_code: String, message: String) -> void:
	match error_code:
		PaymentClient.ERROR_SERVER_UNREACHABLE:
			message = "The payment server is not reachable (%s)." % PaymentStore.get_server_url()
		"gateway_error", "gateway_timeout":
			message = "The payment service did not answer. Try again."
		_:
			if message == "":
				message = "Something went wrong (%s)." % error_code
	_set_state("error", message)


func _on_retry_pressed() -> void:
	if _state == "failed":
		_show_choose()
	elif _ordering:
		_donate()
	else:
		_load_catalog()


func _close() -> void:
	if is_queued_for_deletion():
		return
	_client.cancel_purchase()
	closed.emit(PaymentStore.is_unlocked(_map_id))
	queue_free()


# --- Look -----------------------------------------------------------------------

func _set_state(state: String, message: String) -> void:
	_state = state
	_title.text = "UNLOCK %s" % MapCatalog.get_map_name(_map_id).to_upper()
	_message.text = message
	_note.visible = state == "choose"
	_charity_box.visible = state == "choose"
	_donate_button.visible = state == "choose"
	_open_button.visible = state == "waiting"
	_check_button.visible = state == "waiting"
	_retry_button.visible = state == "failed" or state == "error"
	_ok_button.visible = state == "paid"
	_cancel_button.visible = state != "paid"
	_cancel_button.text = "CLOSE" if state == "failed" or state == "error" else "CANCEL"
	_focus_default.call_deferred()


func _focus_default() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	for button: Button in [_donate_button, _check_button, _retry_button, _ok_button, _cancel_button]:
		if button.is_visible_in_tree():
			button.grab_focus()
			return


## Tab and the arrow keys must not reach the menu's buttons behind the dialog.
func _on_focus_changed(control: Control) -> void:
	if control != null and not is_ancestor_of(control):
		_focus_default.call_deferred()


func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 100  # above menu pieces that raise themselves (design 2's "CHOSEN" stamp)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.02, 0.07, 0.78)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = PANEL_SIZE
	var box: StyleBoxFlat = _flat(PANEL_BG, D1Style.PINK, 5)
	box.set_content_margin_all(36.0)
	box.shadow_color = Color(0, 0, 0, 0.6)
	box.shadow_size = 24
	panel.add_theme_stylebox_override("panel", box)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	panel.add_child(column)

	_title = _label(&"bold", 44, D1Style.PINK)
	column.add_child(_title)
	_message = _label(&"body", 28, TEXT)
	column.add_child(_message)
	_note = _label(&"body", 22, D1Style.PINK_SOFT)
	_note.text = "Test payment: no real money."
	column.add_child(_note)
	_charity_box = VBoxContainer.new()
	_charity_box.add_theme_constant_override("separation", 10)
	column.add_child(_charity_box)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	column.add_child(row)
	_donate_button = _button(row, "DONATE", 300.0, _donate)
	_open_button = _button(row, "OPEN AGAIN", 220.0, func() -> void: _client.reopen_browser())
	_check_button = _button(row, "CHECK NOW", 220.0, func() -> void: _client.check_now())
	_retry_button = _button(row, "TRY AGAIN", 220.0, _on_retry_pressed)
	_ok_button = _button(row, "OK", 220.0, _close)
	_cancel_button = _button(row, "CANCEL", 180.0, _close)


## One radio button per charity; the first one starts selected (or the one picked before).
func _fill_charities() -> void:
	for child: Node in _charity_box.get_children():
		_charity_box.remove_child(child)
		child.queue_free()
	var ids: Array[String] = []
	for entry: Variant in _charities:
		ids.append(String((entry as Dictionary).get("charity_id", "")))
	if _charity_id not in ids:
		_charity_id = ids[0]
	var group := ButtonGroup.new()
	for entry: Variant in _charities:
		var charity := entry as Dictionary
		var id: String = String(charity.get("charity_id", ""))
		var radio := Button.new()
		radio.text = String(charity.get("title", id))
		radio.toggle_mode = true
		radio.button_group = group
		radio.button_pressed = id == _charity_id
		radio.focus_mode = Control.FOCUS_ALL
		radio.custom_minimum_size = Vector2(0.0, 52.0)
		radio.add_theme_font_override("font", D1Style.font(&"body"))
		radio.add_theme_font_size_override("font_size", 24)
		radio.add_theme_stylebox_override("normal", _flat(Color(1, 1, 1, 0.05), Color(D1Style.PINK_SOFT, 0.45), 3))
		radio.add_theme_stylebox_override("hover", _flat(Color(1, 1, 1, 0.14), D1Style.PINK_SOFT, 3))
		radio.add_theme_stylebox_override("pressed", _flat(D1Style.PINK, D1Style.PINK, 3))
		radio.add_theme_stylebox_override("hover_pressed", _flat(D1Style.PINK, TEXT, 3))
		radio.add_theme_stylebox_override("focus", _flat(Color(0, 0, 0, 0), TEXT, 3))
		for key: String in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color",
				"font_hover_pressed_color"]:
			radio.add_theme_color_override(key, TEXT)
		radio.pressed.connect(func() -> void: _charity_id = id)
		_charity_box.add_child(radio)


func _label(kind: StringName, font_size: int, color: Color) -> Label:
	var label: Label = D1Style.label("", kind, font_size, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(PANEL_SIZE.x - 80.0, 0.0)
	return label


func _button(row: Container, text: String, width: float, action: Callable) -> Button:
	var button: Button = D1Style.button(text, Vector2(width, BUTTON_HEIGHT), 26)
	button.pressed.connect(action)
	row.add_child(button)
	return button


static func _flat(bg: Color, border: Color, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(width)
	box.content_margin_left = 16.0
	box.content_margin_right = 16.0
	return box
