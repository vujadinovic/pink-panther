extends Node
## Network session (owner: NET-1). Foundation stub: local mode only, no networking.
# TODO(NET-1): menu, ENet host / join, roles, session signals (docs/MULTIPLAYER_PLAN.md 6.1).


## True while a LAN session (host or client) is running.
func is_networked() -> bool:
	return false


## The scene main.gd opens at startup. NET-1 returns its menu scene here.
func get_start_scene_path() -> String:
	return "res://scenes/characters/anim_preview.tscn"


## The role this computer plays in a network session; &"" in local mode (both roles on one PC).
func get_local_role() -> StringName:
	return &""
