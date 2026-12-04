extends Node
## Boot: opens the scene Net chooses (local match, or NET-1's menu later).


func _ready() -> void:
	get_tree().change_scene_to_file.call_deferred(Net.get_start_scene_path())
