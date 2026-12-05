class_name Character
extends CharacterBody2D
## Base of Panther and Clouseau. Origin = feet.
## Moves only on the peer that controls it; other peers just draw the synced fields.

## Emitted after set_input() replaced the input component.
signal input_changed(new_input: CharacterInput)

const TILE: float = 64.0
const SLOT_COUNT: int = 3
## Below this speed (px/s) the facing direction is kept.
const FACING_MIN_SPEED: float = 24.0

## Role of this character: &"panther" or &"clouseau" (see Roles).
@export var role: StringName = &""
@export_group("Movement")
## Top speed (px/s). Panther 342 = 5.3 tiles/s; Clouseau 324 (both 10% slower since 2026-12-05).
@export var max_speed: float = 380.0
## Acceleration toward the input direction (px/s²).
@export var acceleration: float = 5600.0
## Deceleration with no input (px/s²).
@export var friction: float = 6400.0
@export_group("Roll")
## Both characters roll the same way (decided 2026-12-05). False: request_roll() does nothing.
@export var roll_enabled: bool = true
## Speed at the start of a roll (px/s). 1080 = 17 tiles/s.
@export var roll_start_speed: float = 1080.0
## Speed at the end of a roll (px/s). 400 = 6.25 tiles/s.
@export var roll_end_speed: float = 400.0
## Seconds a roll takes. With the speeds above it covers about 4.6 tiles.
@export var roll_duration: float = 0.4
## Seconds after a roll before the next one. Without it, spamming the key would beat running.
@export var roll_cooldown: float = 1.0
## Chance that a roll shows the slide animation instead (only for art that has one).
@export_range(0.0, 1.0) var roll_slide_chance: float = 0.0
## Speed multiplier right after a roll (0.95 = 5% slower): the roll costs a moment, so it does not pay to spam it.
@export var roll_recovery_multiplier: float = 0.95
## Seconds the slowdown after a roll lasts.
@export var roll_recovery_duration: float = 0.15
@export_group("Boost")
## True for a character with a speed boost (Clouseau, key `]`). A base action like the roll, not an ability slot.
@export var boost_enabled: bool = false
## Speed multiplier while the boost lasts (1.15 = +15%). It stacks with slows from abilities (they multiply).
@export var boost_multiplier: float = 1.15
## Seconds the boost lasts.
@export var boost_duration: float = 2.0
## Seconds before the next boost, counted from the start of the boost (the boost time included).
@export var boost_cooldown: float = 3.0
@export_group("Vision")
## Sight radius in tiles (fog of war and seeing the opponent). 8 tiles = 512 px.
@export var vision_radius_tiles: float = 8.0

## Last non-zero move direction (normalized). Synced over the network later.
var facing: Vector2 = Vector2.DOWN
## Current speed in px/s. Drives the walk animation. Synced over the network later.
var move_speed: float = 0.0
## Special animation (&"" = normal, &"roll", &"slide", ...). Synced over the network later.
var anim: StringName = &""
## Progress of `anim`, 0..1 (-1 = none). Synced over the network later.
var anim_phase: float = -1.0
## Network peer that controls this character (1 = host / local). Set before add_child.
var peer_id: int = 1
## Optional: if valid, request_ability(slot) calls ability_router.call(self, slot) instead of
## execute_ability(slot). NET-2 can route ability requests through the host with it.
var ability_router: Callable = Callable()
## The current input component (child named "Controls" by default).
var input: CharacterInput

var _move_input: Vector2 = Vector2.ZERO
var _forced: bool = false
var _forced_from: Vector2 = Vector2.ZERO
var _forced_to: Vector2 = Vector2.ZERO
var _forced_time: float = 0.0
var _forced_duration: float = 0.0
var _action_time: float = 0.0
var _action_duration: float = 0.0
## Seconds until the next roll (the running roll included).
var _roll_wait: float = 0.0
## True while the running forced move is a roll (it ends with the recovery slowdown).
var _roll_active: bool = false
## Seconds until the next boost.
var _boost_wait: float = 0.0
var _facing_lock: Vector2 = Vector2.ZERO
var _facing_lock_left: float = 0.0
var _move_override: Vector2 = Vector2.ZERO
var _move_override_left: float = 0.0
## id -> { "mult": float, "left": float }
var _speed_modifiers: Dictionary = {}

@onready var _visual: Node2D = $Visual


func _enter_tree() -> void:
	set_multiplayer_authority(peer_id)


func _ready() -> void:
	add_to_group("characters")
	if role != &"":
		add_to_group(role)
	input = get_node_or_null("Controls") as CharacterInput
	_connect_input()


func _physics_process(delta: float) -> void:
	if not is_locally_controlled():
		_move_input = Vector2.ZERO
		_apply_visual()
		return
	var dir: Vector2 = input.get_move_vector() if input != null else Vector2.ZERO
	_move_input = dir
	_roll_wait = maxf(_roll_wait - delta, 0.0)
	_boost_wait = maxf(_boost_wait - delta, 0.0)
	_facing_lock_left = maxf(_facing_lock_left - delta, 0.0)
	_move_override_left = maxf(_move_override_left - delta, 0.0)
	if _move_override_left > 0.0:
		dir = _move_override
		_move_input = dir
	_tick_speed_modifiers(delta)
	if not MatchState.can_move(role):
		_end_forced_move()
		dir = Vector2.ZERO
	if _forced:
		_forced_time += delta
		var t: float = clampf(_forced_time / _forced_duration, 0.0, 1.0)
		velocity = _forced_from.lerp(_forced_to, t)
		if anim != &"":
			anim_phase = t
		move_and_slide()
		var forced_dir: Vector2 = _forced_from if _forced_from != Vector2.ZERO else _forced_to
		if forced_dir != Vector2.ZERO:
			facing = forced_dir.normalized()
		move_speed = velocity.length()
		if t >= 1.0:
			_end_forced_move()
	else:
		var target: Vector2 = dir * max_speed * MatchState.get_speed_multiplier(role) * _local_speed_multiplier()
		var rate: float = acceleration if dir != Vector2.ZERO else friction
		velocity = velocity.move_toward(target, rate * delta)
		move_and_slide()
		if _facing_lock_left > 0.0:
			facing = _facing_lock
		elif velocity.length() > FACING_MIN_SPEED:
			facing = velocity.normalized()
		move_speed = velocity.length()
		_tick_action_anim(delta)
	_apply_visual()


func is_locally_controlled() -> bool:
	return is_multiplayer_authority()


## Replace the input component. The old "Controls" child is freed.
func set_input(new_input: CharacterInput) -> void:
	var old: Node = get_node_or_null("Controls")
	if old != null and old != new_input:
		_disconnect_input()
		remove_child(old)
		old.queue_free()
	new_input.name = "Controls"
	if new_input.get_parent() == null:
		add_child(new_input)
	input = new_input
	_connect_input()
	input_changed.emit(new_input)


## The move vector read this frame (zero for remote characters).
func get_move_input() -> Vector2:
	return _move_input


## Roll toward the move input (or `facing`). Every character has it; it is not an ability slot.
## False while it is not this peer's character, it cannot move, another forced move runs or the
## cooldown is not over.
func request_roll() -> bool:
	if not roll_enabled or not is_locally_controlled() or not MatchState.can_move(role):
		return false
	if is_move_overridden():
		return false
	if _forced or _roll_wait > 0.0:
		return false
	var dir: Vector2 = _move_input.normalized()
	if dir == Vector2.ZERO:
		dir = facing
	var anim_name: StringName = &"slide" if randf() < roll_slide_chance else &"roll"
	_roll_wait = roll_duration + roll_cooldown
	start_forced_move(dir * roll_start_speed, dir * roll_end_speed, roll_duration, anim_name)
	_roll_active = true
	return true


## Seconds until request_roll() can work again (0 = ready).
func get_roll_cooldown_left() -> float:
	return _roll_wait


## True during the slowdown right after a roll (`roll_recovery_multiplier`).
func is_recovering_from_roll() -> bool:
	return _speed_modifiers.has(&"roll_recovery")


## Speed boost (Clouseau): `boost_multiplier` for `boost_duration` seconds, then `boost_cooldown` from its start.
## Only for characters with `boost_enabled`. False while it is not this peer's character, it cannot move
## (rooted, countdown, match over) or the cooldown is not over. Silence does not block it. It is a local
## self-buff: only the owner simulates the movement, the synced position carries it to the other peer.
func request_boost() -> bool:
	if not boost_enabled or not is_locally_controlled() or not MatchState.can_move(role):
		return false
	if _boost_wait > 0.0:
		return false
	_boost_wait = boost_cooldown
	add_speed_modifier(&"boost", boost_multiplier, boost_duration)
	return true


## Seconds until request_boost() can work again (0 = ready).
func get_boost_cooldown_left() -> float:
	return _boost_wait


## True while the boost lasts.
func is_boosting() -> bool:
	return _speed_modifiers.has(&"boost")


## THE single entry point for using an ability (slot 0..2).
func request_ability(slot: int) -> bool:
	if slot < 0 or slot >= SLOT_COUNT or not is_locally_controlled():
		return false
	if ability_router.is_valid():
		return ability_router.call(self, slot)
	return execute_ability(slot)


## Runs the ability on this peer (the owner). Used by request_ability and routers.
func execute_ability(slot: int) -> bool:
	if not MatchState.can_act(role) or get_abilities() == null:
		return false
	return get_abilities().try_activate(slot)


func get_abilities() -> AbilitySlots:
	return get_node_or_null("Abilities") as AbilitySlots


## Sight radius in px.
func get_vision_radius() -> float:
	return vision_radius_tiles * TILE


## Sight radius in px right now: get_vision_radius(), replaced by a `vision_tiles` effect
## (Clouseau's blackout: smaller for the Panther, larger for Clouseau). The fog and Vision.can_see
## use this; ranges of abilities use the base one.
func get_sight_radius() -> float:
	var limit: float = MatchState.get_vision_limit_tiles(role)
	return limit * TILE if limit >= 0.0 else get_vision_radius()


## True while an effect makes the sight smaller than normal (the fog is darker then).
func is_sight_limited() -> bool:
	return get_sight_radius() < get_vision_radius()


## Move with a velocity that goes from `from_velocity` to `to_velocity` over `duration` seconds,
## ignoring input. `anim_name` (for example &"roll") plays over the same time.
func start_forced_move(from_velocity: Vector2, to_velocity: Vector2, duration: float, anim_name: StringName = &"") -> void:
	if duration <= 0.0:
		return
	_action_duration = 0.0
	_roll_active = false
	_forced = true
	_forced_from = from_velocity
	_forced_to = to_velocity
	_forced_time = 0.0
	_forced_duration = duration
	velocity = from_velocity
	anim = anim_name
	anim_phase = 0.0 if anim_name != &"" else -1.0


func is_forced_moving() -> bool:
	return _forced


## Local self-buff or self-debuff (owner only). The same id replaces the old one.
func add_speed_modifier(id: StringName, multiplier: float, duration: float) -> void:
	_speed_modifiers[id] = {"mult": multiplier, "left": duration}


## Owner only: keep looking along `direction` for `duration` seconds, whatever the movement does
## (an aimed throw). Call it again every frame to hold the look.
func set_facing_lock(direction: Vector2, duration: float) -> void:
	if direction == Vector2.ZERO or duration <= 0.0:
		_facing_lock_left = 0.0
		return
	_facing_lock = direction.normalized()
	_facing_lock_left = duration
	facing = _facing_lock


## Owner only: walk along `direction` (length 0..1, zero = stand still) instead of the player's input for
## `duration` seconds (a charm). Speed effects still apply; roll is blocked. Call it every frame to hold it.
func set_move_override(direction: Vector2, duration: float = 0.1) -> void:
	_move_override = direction.limit_length(1.0)
	_move_override_left = duration


func clear_move_override() -> void:
	_move_override_left = 0.0


func is_move_overridden() -> bool:
	return _move_override_left > 0.0


## Play an animation without forced movement.
func play_action_anim(anim_name: StringName, duration: float) -> void:
	if duration <= 0.0 or _forced:
		return
	anim = anim_name
	anim_phase = 0.0
	_action_time = 0.0
	_action_duration = duration


func get_visual() -> Node2D:
	return _visual


## The first character with this role, or null.
static func find(tree: SceneTree, find_role: StringName) -> Character:
	return tree.get_first_node_in_group(find_role) as Character


func _apply_visual() -> void:
	_visual.set("look_dir", facing)
	_visual.set("move_speed", move_speed)
	_visual.set("anim", anim)
	_visual.set("anim_phase", anim_phase)


func _connect_input() -> void:
	if input != null and not input.ability_pressed.is_connected(_on_ability_pressed):
		input.ability_pressed.connect(_on_ability_pressed)
		input.roll_pressed.connect(_on_roll_pressed)
		input.boost_pressed.connect(_on_boost_pressed)


func _disconnect_input() -> void:
	if input != null and input.ability_pressed.is_connected(_on_ability_pressed):
		input.ability_pressed.disconnect(_on_ability_pressed)
		input.roll_pressed.disconnect(_on_roll_pressed)
		input.boost_pressed.disconnect(_on_boost_pressed)


func _on_ability_pressed(slot: int) -> void:
	request_ability(slot)


## The roll key of a character without a roll but with a boost gives the boost. Both characters
## roll now (Clouseau's boost is on its own key), so this fallback is only for such a character.
func _on_roll_pressed() -> void:
	if not roll_enabled and boost_enabled:
		request_boost()
	else:
		request_roll()


func _on_boost_pressed() -> void:
	request_boost()


func _end_forced_move() -> void:
	if not _forced:
		return
	_forced = false
	anim = &""
	anim_phase = -1.0
	if _roll_active:
		_roll_active = false
		add_speed_modifier(&"roll_recovery", roll_recovery_multiplier, roll_recovery_duration)


func _tick_action_anim(delta: float) -> void:
	if _action_duration <= 0.0:
		return
	_action_time += delta
	if _action_time >= _action_duration:
		_action_duration = 0.0
		anim = &""
		anim_phase = -1.0
	else:
		anim_phase = _action_time / _action_duration


func _tick_speed_modifiers(delta: float) -> void:
	for id: StringName in _speed_modifiers.keys():
		var entry: Dictionary = _speed_modifiers[id]
		entry["left"] = float(entry["left"]) - delta
		if float(entry["left"]) <= 0.0:
			_speed_modifiers.erase(id)


func _local_speed_multiplier() -> float:
	var product: float = 1.0
	for entry: Dictionary in _speed_modifiers.values():
		product *= float(entry["mult"])
	return product
