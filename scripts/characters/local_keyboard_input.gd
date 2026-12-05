class_name LocalKeyboardInput
extends CharacterInput
## Keyboard input from the input map (physical keys).

const SLOT_COUNT: int = 3
## Key names that read better as a symbol in the HUD.
const SYMBOLS: Dictionary = {"Comma": ",", "Period": ".", "Slash": "/"}

## Which input actions are read: p1 (WASD), p2 (arrows), any (both; used on a network peer).
@export_enum("p1", "p2", "any") var action_set: String = "p1"
## False ignores the keyboard.
@export var enabled: bool = true


func _physics_process(_delta: float) -> void:
	if not enabled:
		return
	for prefix: String in _prefixes():
		if Input.is_action_just_pressed(prefix + "roll"):
			roll_pressed.emit()
			break
	for prefix: String in _prefixes():
		# Only the p2 / any sets have a boost key (Clouseau's), so check that the action exists.
		var boost_action: String = prefix + "boost"
		if InputMap.has_action(boost_action) and Input.is_action_just_pressed(boost_action):
			boost_pressed.emit()
			break
	for slot in SLOT_COUNT:
		for prefix: String in _prefixes():
			if Input.is_action_just_pressed("%sability_%d" % [prefix, slot + 1]):
				ability_pressed.emit(slot)
				break


func get_move_vector() -> Vector2:
	if not enabled:
		return Vector2.ZERO
	var sum := Vector2.ZERO
	for prefix: String in _prefixes():
		sum += Input.get_vector(prefix + "move_left", prefix + "move_right", prefix + "move_up", prefix + "move_down")
	return sum.limit_length(1.0)


func get_slot_key_label(slot: int) -> String:
	var action: String = "%sability_%d" % [_prefixes()[0], slot + 1]
	if not InputMap.has_action(action):
		return ""
	for event: InputEvent in InputMap.action_get_events(action):
		var key := event as InputEventKey
		if key == null:
			continue
		var code: Key = key.physical_keycode
		# The headless display server has no keyboard layout.
		if DisplayServer.get_name() != "headless":
			var layout_code: Key = DisplayServer.keyboard_get_keycode_from_physical(key.physical_keycode)
			# Some X11 keymaps answer with a keypad key for the comma: keep the physical name then.
			if layout_code != KEY_NONE and not OS.get_keycode_string(layout_code).begins_with("Kp "):
				code = layout_code
		var text: String = OS.get_keycode_string(code)
		return str(SYMBOLS.get(text, text))
	return ""


func _prefixes() -> Array[String]:
	match action_set:
		"p2":
			return ["p2_"]
		"any":
			return ["p1_", "p2_"]
	return ["p1_"]
