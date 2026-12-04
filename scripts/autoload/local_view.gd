extends Node
## Whose camera, fog and HUD this computer shows (owner: LEAD). Not synced: every peer has its own.

signal view_role_changed(role: StringName)

var view_role: StringName = Roles.PANTHER
## Local mode: Tab switches the view. NET-2 sets false on a network peer.
var allow_switch: bool = true


func _unhandled_input(event: InputEvent) -> void:
	if allow_switch and event.is_action_pressed("switch_view"):
		toggle_view()


func set_view_role(role: StringName) -> void:
	if view_role == role:
		return
	view_role = role
	view_role_changed.emit(role)


func toggle_view() -> void:
	set_view_role(Roles.other(view_role))


func get_view_character() -> Character:
	return Character.find(get_tree(), view_role)


func get_opponent_role() -> StringName:
	return Roles.other(view_role)
