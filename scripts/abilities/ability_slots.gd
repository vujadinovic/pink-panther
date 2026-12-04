class_name AbilitySlots
extends Node2D
## The 3 ability slots of a character (child "Abilities" of the character).

## Owner peer: an ability started. NET-2 sends it to the other peers, which call play_remote(slot).
signal ability_activated(slot: int, ability_id: StringName)
## Owner peer: a press failed (cooldown, can_activate false, empty slot). For HUD flash / SFX.
signal ability_failed(slot: int)
## Owner peer: an ability made a world object. NET-2 sends it; other peers call spawn_world_object_remote().
@warning_ignore("unused_signal")
signal world_object_spawned(slot: int, scene_path: String, world_position: Vector2, data: Dictionary)

const SLOT_COUNT: int = 3

@export var loadout: AbilityLoadout

var _abilities: Array[Ability] = [null, null, null]


func _ready() -> void:
	if loadout == null:
		return
	for i in mini(loadout.slots.size(), SLOT_COUNT):
		var scene: PackedScene = loadout.slots[i]
		if scene == null:
			continue
		var ability := scene.instantiate() as Ability
		if ability == null:
			push_error("AbilitySlots: the root of %s is not an Ability" % scene.resource_path)
			continue
		ability.setup(get_character(), i)
		add_child(ability)
		_abilities[i] = ability


func get_character() -> Character:
	return get_parent() as Character


## The ability in a slot, or null.
func get_ability(slot: int) -> Ability:
	return _abilities[slot] if slot >= 0 and slot < SLOT_COUNT else null


## Called by Character.execute_ability.
func try_activate(slot: int) -> bool:
	var ability: Ability = get_ability(slot)
	if ability == null or not ability.try_activate():
		ability_failed.emit(slot)
		return false
	ability_activated.emit(slot, ability.ability_id)
	return true


## Other peers: show the visuals of an ability the owner used.
func play_remote(slot: int) -> void:
	var ability: Ability = get_ability(slot)
	if ability != null:
		ability._on_remote_activated()


## Put a world object under the map's AbilityObjects node. Emits nothing.
func spawn_world_object_remote(scene_path: String, world_position: Vector2, data: Dictionary) -> Node2D:
	var match_node := MatchState.get_match() as Match
	var scene := load(scene_path) as PackedScene
	if match_node == null or scene == null:
		push_warning("AbilitySlots: cannot spawn %s (no match or no scene)" % scene_path)
		return null
	var object := scene.instantiate() as Node2D
	object.position = world_position
	match_node.get_map().get_ability_objects_root().add_child(object)
	if object.has_method("setup"):
		object.call("setup", data)
	return object


func get_cooldown_left(slot: int) -> float:
	var ability: Ability = get_ability(slot)
	return ability.get_cooldown_left() if ability != null else 0.0


func get_cooldown_ratio(slot: int) -> float:
	var ability: Ability = get_ability(slot)
	return ability.get_cooldown_ratio() if ability != null else 0.0
