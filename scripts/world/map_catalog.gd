class_name MapCatalog
extends RefCounted
## The list of playable maps and the one chosen in the main menu.
##
## Maps: the standard map (scenes/world/map.tscn, built from tools/map_layout.txt) plus every
## scene in scenes/world/maps/ (each one a Map, for example built with
## `godot --headless --script res://tools/build_map.gd -- layout=res://tools/maps/<id>.txt out=res://scenes/world/maps/<id>.tscn`).
## A new map shows up in the menu by itself: no list to edit, so map branches do not conflict.
## The id is the file name without ".tscn"; the menu shows it as a title ("museum_night" ->
## "Museum Night").
##
## Match swaps its Map child for the selected map when its scene is instanced, before anything
## enters the tree, so the camera, the fog and the spawns all use the chosen map. In a network game
## the host sends its map id to the client with the "load match" message (Net).
##
## Paid maps (PAID_MAPS, the "gallery" map): locked until this computer's PaymentStore says the
## donation that unlocks them went through (docs/payten/plan/). The pickers still show them (with a
## padlock) but the menus do not start a match on them and the series rotation (MatchSeries) skips
## them. Loading is not blocked: a network client plays the map the host sends, so only the host
## needs to own it (and tests load it directly).

## DEMO BRANCH (demo-game): the game starts on "arena" and only DEMO_MAPS are listed (menu picker
## and series rotation), the two smallest maps, so a recorded demo has more action.
const DEFAULT_ID: String = "arena"
const DEFAULT_PATH: String = "res://scenes/world/maps/arena.tscn"
const STANDARD_ID: String = "standard"
const STANDARD_PATH: String = "res://scenes/world/map.tscn"
const MAPS_DIR: String = "res://scenes/world/maps/"
## Only these maps are listed (empty = every map).
const DEMO_MAPS: Array[String] = ["arena", "crossroads"]

## Maps for sale: map id -> product id on the payment server.
const PAID_MAPS: Dictionary = {"gallery": "map_gallery"}

## The map the next match uses (stays across scene changes).
static var selected_id: String = DEFAULT_ID


## Every map: [{ "id": String, "name": String, "path": String }], the standard one first,
## then the folder's maps sorted by id.
static func list_maps() -> Array[Dictionary]:
	var maps: Array[Dictionary] = [{"id": STANDARD_ID, "name": "Standard", "path": STANDARD_PATH}]
	var ids: Array[String] = []
	for file: String in ResourceLoader.list_directory(MAPS_DIR):
		# Exported games may list "x.tscn.remap"; the resource is still loaded as "x.tscn".
		var clean: String = file.trim_suffix(".remap")
		if clean.ends_with(".tscn") and clean.get_basename() != STANDARD_ID:
			ids.append(clean.get_basename())
	ids.sort()
	for id: String in ids:
		maps.append({"id": id, "name": id.capitalize(), "path": MAPS_DIR + id + ".tscn"})
	if DEMO_MAPS.is_empty():
		return maps
	var demo: Array[Dictionary] = []
	for entry: Dictionary in maps:
		if DEMO_MAPS.has(String(entry["id"])):
			demo.append(entry)
	return demo


## True for a paid map this computer has not unlocked.
static func is_locked(id: String) -> bool:
	return PAID_MAPS.has(id) and not PaymentStore.is_unlocked(id)


## The payment server's product that unlocks a map ("" if the map is not for sale).
static func get_product_id(id: String) -> String:
	return String(PAID_MAPS.get(id, ""))


## list_maps() without the locked ones, in the same order.
static func list_playable_maps() -> Array[Dictionary]:
	var maps: Array[Dictionary] = []
	for entry: Dictionary in list_maps():
		if not is_locked(String(entry["id"])):
			maps.append(entry)
	return maps


## The scene path of a map id; the standard map if the id is unknown.
static func get_map_path(id: String) -> String:
	for entry: Dictionary in list_maps():
		if entry["id"] == id:
			return entry["path"]
	return DEFAULT_PATH


static func has_map(id: String) -> bool:
	for entry: Dictionary in list_maps():
		if entry["id"] == id:
			return true
	return false


static func get_map_name(id: String) -> String:
	for entry: Dictionary in list_maps():
		if entry["id"] == id:
			return entry["name"]
	return get_map_name(DEFAULT_ID) if has_map(DEFAULT_ID) else "Arena"


## Called by Match right after its scene is instanced (not in the tree yet): replace the "Map"
## child with the selected map. Nothing happens for the standard map.
static func apply_selected(match_node: Node) -> void:
	var path: String = get_map_path(selected_id)
	var old: Node = match_node.get_node_or_null("Map")
	if old == null or old.scene_file_path == path:
		return
	var scene := load(path) as PackedScene
	if scene == null:
		push_warning("MapCatalog: cannot load %s, keeping the standard map" % path)
		return
	var index: int = old.get_index()
	match_node.remove_child(old)
	old.free()
	var map: Node = scene.instantiate()
	map.name = "Map"
	match_node.add_child(map)
	match_node.move_child(map, index)
	map.owner = match_node
