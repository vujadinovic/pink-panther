extends Node
## Boot: opens the scene Net chooses (local match, or NET-1's menu later).


func _ready() -> void:
	ABTest.ensure_started()  # A/B test ids, arms and event log (scripts/ab/)
	get_tree().change_scene_to_file.call_deferred(Net.get_start_scene_path())
