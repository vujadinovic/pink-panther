class_name MapCatalog
extends RefCounted
## The maps a match can be played on, and which one is chosen. The main menu sets `selected_id`
## (on the host; the host sends it to the client). Match swaps its Map node for the chosen one.
## To add a map: build its scene (tools/build_map.gd with `-- layout=... out=...`) and add a line to MAPS.

const MAPS: Array[Dictionary] = [
	{"id": &"museum", "name": "Museum labyrinth (arenas, lasers, cameras)", "scene": "res://scenes/world/map.tscn"},
	{"id": &"classic", "name": "Classic corridor (the first map)", "scene": "res://scenes/world/map_classic.tscn"},
]

## The chosen map. The first one is the default.
static var selected_id: StringName = &"museum"


static func get_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for entry: Dictionary in MAPS:
		ids.append(entry["id"])
	return ids


static func get_display_name(map_id: StringName) -> String:
	for entry: Dictionary in MAPS:
		if entry["id"] == map_id:
			return entry["name"]
	return String(map_id)


## Choose a map. Unknown ids are ignored (returns false).
static func select(map_id: StringName) -> bool:
	if not get_ids().has(map_id):
		return false
	selected_id = map_id
	return true


## The scene file of the chosen map.
static func get_selected_scene_path() -> String:
	for entry: Dictionary in MAPS:
		if entry["id"] == selected_id:
			return entry["scene"]
	return MAPS[0]["scene"]
