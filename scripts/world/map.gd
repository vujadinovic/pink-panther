class_name Map
extends Node2D
## Root of the generated map (scenes/world/map.tscn, built by tools/build_map.gd).

## Tile size in px (1 tile = 64 px).
const TILE: int = 64


func get_spawn_position(spawn_role: StringName) -> Vector2:
	var marker_name: String = "PantherSpawn" if spawn_role == Roles.PANTHER else "ClouseauSpawn"
	return (get_node("Spawns/" + marker_name) as Marker2D).global_position


func get_exits() -> Array[ExitZone]:
	var exits: Array[ExitZone] = []
	for child: Node in get_node("FloorDecals/Exits").get_children():
		var exit := child as ExitZone
		if exit != null:
			exits.append(exit)
	return exits


## The exit with this id, or null.
func get_exit(exit_id: int) -> ExitZone:
	for exit: ExitZone in get_exits():
		if exit.exit_id == exit_id:
			return exit
	return null


func get_exit_ids() -> Array[int]:
	var ids: Array[int] = []
	for exit: ExitZone in get_exits():
		ids.append(exit.exit_id)
	ids.sort()
	return ids


func get_diamond() -> Diamond:
	return get_node("World/Diamond") as Diamond


func get_characters_root() -> Node2D:
	return get_node("World/Characters") as Node2D


func get_ability_objects_root() -> Node2D:
	return get_node("World/AbilityObjects") as Node2D


func get_walls() -> WallsLayer:
	return get_node("World/Walls") as WallsLayer


func get_doors() -> Array[Door]:
	var doors: Array[Door] = []
	for child: Node in get_node("World/Doors").get_children():
		var door := child as Door
		if door != null:
			doors.append(door)
	return doors
