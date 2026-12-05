extends SceneTree
## Writes the project settings of the multiplayer game: autoloads, main scene, name,
## physics layer names and the input map. Idempotent.
## Run:  godot --headless --script res://tools/setup_project.gd

const REMOVED_ACTIONS: Array[String] = [
	"move_left", "move_right", "move_up", "move_down", "dodge", "interact", "paint", "throw",
]
const ACTIONS: Dictionary = {
	"p1_move_left": [KEY_A],
	"p1_move_right": [KEY_D],
	"p1_move_up": [KEY_W],
	"p1_move_down": [KEY_S],
	"p1_roll": [KEY_SPACE],
	"p1_ability_1": [KEY_I],
	"p1_ability_2": [KEY_O],
	"p1_ability_3": [KEY_P],
	"p2_move_left": [KEY_LEFT],
	"p2_move_right": [KEY_RIGHT],
	"p2_move_up": [KEY_UP],
	"p2_move_down": [KEY_DOWN],
	# p2 is only for testing two players on one keyboard; over the network both use the p1 keys.
	# Clouseau's roll: Right Shift (a [key, location] pair) or Numpad Enter. Over the network he uses Space.
	"p2_roll": [[KEY_SHIFT, KEY_LOCATION_RIGHT], KEY_KP_ENTER],
	# Clouseau's speed boost (Enter while developing). Only the p2 / any sets read it.
	"p2_boost": [KEY_ENTER, KEY_KP_0],
	"p2_ability_1": [KEY_COMMA, KEY_KP_1],
	"p2_ability_2": [KEY_PERIOD, KEY_KP_2],
	"p2_ability_3": [KEY_SLASH, KEY_KP_3],
	"switch_view": [KEY_TAB],
	"restart": [KEY_R],
}
const LAYERS: Array[String] = ["world", "panther", "clouseau", "triggers", "ability_objects"]
const AUTOLOADS: Array[Array] = [
	["MatchState", "*res://scripts/autoload/match_state.gd"],
	["LocalView", "*res://scripts/autoload/local_view.gd"],
	["Net", "*res://scripts/autoload/net.gd"],
	["NetSync", "*res://scripts/autoload/net_sync.gd"],
]


func _initialize() -> void:
	for old: String in ["Events", "GameState"]:
		ProjectSettings.set_setting("autoload/" + old, null)
	for entry: Array in AUTOLOADS:
		ProjectSettings.set_setting("autoload/%s" % entry[0], entry[1])

	ProjectSettings.set_setting("application/run/main_scene", "res://scenes/main.tscn")
	ProjectSettings.set_setting("application/config/name", "Pink Heist MP")
	ProjectSettings.set_setting("application/config/description", "1v1 LAN heist: Pink Panther vs Inspector Clouseau.")

	for i in 10:
		var value: Variant = LAYERS[i] if i < LAYERS.size() else null
		ProjectSettings.set_setting("layer_names/2d_physics/layer_%d" % (i + 1), value)

	for action: String in REMOVED_ACTIONS:
		ProjectSettings.set_setting("input/" + action, null)
	for action: String in ACTIONS:
		var events: Array = []
		for key: Variant in ACTIONS[action]:
			var event := InputEventKey.new()
			# A plain key, or [key, location] for a key that has a left and a right one.
			if key is Array:
				event.physical_keycode = key[0]
				event.location = key[1]
			else:
				event.physical_keycode = key
			event.device = -1
			events.append(event)
		ProjectSettings.set_setting("input/" + action, {"deadzone": 0.2, "events": events})

	var err: Error = ProjectSettings.save()
	if err != OK:
		printerr("setup_project: save failed: ", error_string(err))
		quit(1)
		return
	print("setup_project: OK")
	quit(0)
