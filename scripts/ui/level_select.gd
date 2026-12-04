extends Control
## Dev level select for the first-level prototypes (owned by area D).
## Run it with F6 in the editor, or:  godot res://scenes/ui/level_select.tscn
## Click a button or press 1-5. Esc in a level comes back here.

const LEVELS: Array[Dictionary] = [
	{"path": "res://scenes/levels/level_1_clock.tscn", "label": "Clockwork: twin cameras and crossfire"},
	{"path": "res://scenes/levels/level_2_shadows.tscn", "label": "Shadows: hide, hop, outrun the beams"},
	{"path": "res://scenes/levels/level_3_flip.tscn", "label": "Flip: calm, then all hell breaks loose"},
	{"path": "res://scenes/levels/level_4_two_routes.tscn", "label": "Two routes: pick your poison, six times"},
	{"path": "res://scenes/levels/level_5_caught.tscn", "label": "Caught: hunted from room two to the end"},
]
## Physical keys, so the number row also works on AZERTY.
const NUMBER_KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5]
const KEYPAD_KEYS: Array[Key] = [KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_4, KEY_KP_5]

@onready var _buttons: VBoxContainer = %Buttons


func _ready() -> void:
	GameState.reset()
	for i in LEVELS.size():
		var button := Button.new()
		button.text = "%d   %s" % [i + 1, LEVELS[i]["label"]]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(load_level.bind(i))
		_buttons.add_child(button)
	(_buttons.get_child(0) as Button).grab_focus()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var index: int = NUMBER_KEYS.find(key.physical_keycode)
	if index < 0:
		index = KEYPAD_KEYS.find(key.physical_keycode)
	if index >= 0:
		get_viewport().set_input_as_handled()
		load_level(index)


func load_level(index: int) -> void:
	GameState.reset()
	get_tree().change_scene_to_file(LEVELS[index]["path"])
