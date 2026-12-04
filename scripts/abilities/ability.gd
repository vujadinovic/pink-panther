class_name Ability
extends Node2D
## One ability in a slot. Runs on the peer that controls the character (the owner).
## Override _activate(), and optionally can_activate(), _on_remote_activated(), get_hud_text().
## A Node2D so it can draw effects at the character's feet.
## A subclass that overrides _physics_process must call super (the cooldown ticks there).

signal activated

@export var ability_id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
## Seconds before it can be used again.
@export var cooldown: float = 3.0
## Slot color in the HUD (placeholder icon).
@export var hud_color: Color = Color.WHITE
## Optional HUD icon (64x64).
@export var icon: Texture2D

var character: Character
var slot: int = -1

var _cooldown_left: float = 0.0


func _physics_process(delta: float) -> void:
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)


## Called by AbilitySlots.
func setup(owner_character: Character, slot_index: int) -> void:
	character = owner_character
	slot = slot_index


func is_ready() -> bool:
	return _cooldown_left <= 0.0


func get_cooldown_left() -> float:
	return _cooldown_left


## 1 = just used, 0 = ready.
func get_cooldown_ratio() -> float:
	return clampf(_cooldown_left / cooldown, 0.0, 1.0) if cooldown > 0.0 else 0.0


func try_activate() -> bool:
	if not is_ready() or not can_activate():
		return false
	_cooldown_left = cooldown
	_activate()
	activated.emit()
	return true


## Virtual: extra conditions besides the cooldown.
func can_activate() -> bool:
	return true


## Virtual: the effect (owner peer only).
func _activate() -> void:
	pass


## Virtual: visuals only, on the other peers (NET-2 calls it through AbilitySlots.play_remote).
func _on_remote_activated() -> void:
	pass


## Virtual: extra line under the HUD slot.
func get_hud_text() -> String:
	return ""


## Create a world object (puddle, trap, decoy) and tell the other peers about it.
## If the scene root has setup(data), it is called after it is added.
func spawn_world_object(scene_path: String, world_position: Vector2, data: Dictionary = {}) -> Node2D:
	var slots: AbilitySlots = character.get_abilities()
	var object: Node2D = slots.spawn_world_object_remote(scene_path, world_position, data)
	if object != null:
		slots.world_object_spawned.emit(slot, scene_path, world_position, data)
	return object
