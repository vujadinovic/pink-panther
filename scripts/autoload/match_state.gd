extends Node
## Authoritative match state (owner: LEAD): diamond holder, active exit, catch, win / lose, timer,
## effects. One place, clear signals. Local mode: this peer is the authority. Network: NET-2 makes
## the host the authority, forwards requests (request_forwarded) and replicates snapshots.

signal match_registered(match_node: Node)
signal phase_changed(new_phase: int)  ## MatchTypes.Phase
signal diamond_holder_changed(holder_role: StringName)  ## &"" = on the pedestal
signal active_exit_changed(exit_id: int)  ## -1 = none
signal match_ended(winner_role: StringName, reason: StringName)
signal effect_started(target_role: StringName, effect_id: StringName, duration: float, params: Dictionary)
signal effect_ended(target_role: StringName, effect_id: StringName)
## Authority only: a synced field changed (not emitted for the timer ticking). NET-2 sends a snapshot.
signal snapshot_changed
## Non-authority only: a request must go to the authority. NET-2 sends it and the host calls
## handle_forwarded_request(method, args).
signal request_forwarded(method: StringName, args: Array)

const DEFAULT_SETTINGS: Dictionary = {
	"duration": 240.0,
	"countdown": 3.0,
	"carry_speed_multiplier": 0.85,
	"exit_mode": MatchTypes.ExitMode.RANDOM,
	"fixed_exit_id": 0,
	"exit_ids": [0],
	"rng_seed": 0,
}
## Methods a non-authority peer may ask the authority to run.
const FORWARDABLE: Array[StringName] = [&"request_effect", &"request_end"]

var is_authority: bool = true
var phase: int = MatchTypes.Phase.IDLE
var settings: Dictionary = DEFAULT_SETTINGS.duplicate(true)
var time_left: float = 0.0
var countdown_left: float = 0.0
## Seconds since PLAYING started; effect end times use it.
var match_time: float = 0.0
var diamond_holder: StringName = &""
var active_exit_id: int = -1
var winner: StringName = &""
var end_reason: StringName = &""
## role -> { effect_id: { "ends_at": float, "params": Dictionary } }
var effects: Dictionary = {}

var _match: Node = null


func _process(delta: float) -> void:
	if phase == MatchTypes.Phase.COUNTDOWN:
		countdown_left = maxf(countdown_left - delta, 0.0)
		if countdown_left <= 0.0 and is_authority:
			_set_phase(MatchTypes.Phase.PLAYING)
			snapshot_changed.emit()
	elif phase == MatchTypes.Phase.PLAYING:
		match_time += delta
		time_left = maxf(time_left - delta, 0.0)
		_expire_effects()
		if is_authority and time_left <= 0.0:
			_end(Roles.CLOUSEAU, MatchTypes.REASON_TIME_UP)


func register_match(match_node: Node) -> void:
	_match = match_node
	match_registered.emit(match_node)


func get_match() -> Node:
	return _match if is_instance_valid(_match) else null


## Store the settings (missing keys get defaults) and reset the state.
func setup(new_settings: Dictionary) -> void:
	settings = DEFAULT_SETTINGS.duplicate(true)
	settings.merge(new_settings.duplicate(true), true)
	reset()


## State back to defaults (settings stay), phase IDLE.
func reset() -> void:
	var fresh: Dictionary = {
		"phase": MatchTypes.Phase.IDLE,
		"settings": settings,
		"time_left": float(settings["duration"]),
		"countdown_left": 0.0,
		"match_time": 0.0,
		"diamond_holder": &"",
		"active_exit_id": -1,
		"winner": &"",
		"end_reason": &"",
		"effects": {},
	}
	apply_snapshot(fresh)
	if is_authority:
		snapshot_changed.emit()


## Authority: start the countdown (PLAYING at once if the countdown is 0).
func start_countdown() -> void:
	if not is_authority:
		return
	time_left = float(settings["duration"])
	countdown_left = float(settings["countdown"])
	match_time = 0.0
	_set_phase(MatchTypes.Phase.COUNTDOWN if countdown_left > 0.0 else MatchTypes.Phase.PLAYING)
	snapshot_changed.emit()


func is_playing() -> bool:
	return phase == MatchTypes.Phase.PLAYING


func can_move(role: StringName) -> bool:
	return _is_active_phase() and not get_effect_flag(role, MatchTypes.PARAM_ROOTED)


func can_act(role: StringName) -> bool:
	return _is_active_phase() and not get_effect_flag(role, MatchTypes.PARAM_SILENCED)


## Carry penalty (Panther holding the diamond) times every active speed_mult.
func get_speed_multiplier(role: StringName) -> float:
	var product: float = 1.0
	if role == Roles.PANTHER and diamond_holder == Roles.PANTHER:
		product *= float(settings["carry_speed_multiplier"])
	for entry: Dictionary in get_effects(role).values():
		product *= float((entry["params"] as Dictionary).get(MatchTypes.PARAM_SPEED_MULT, 1.0))
	return product


func has_effect(role: StringName, effect_id: StringName) -> bool:
	return get_effects(role).has(effect_id)


func get_effect_time_left(role: StringName, effect_id: StringName) -> float:
	if not has_effect(role, effect_id):
		return 0.0
	return maxf(float((get_effects(role)[effect_id] as Dictionary)["ends_at"]) - match_time, 0.0)


func get_effects(role: StringName) -> Dictionary:
	return effects.get(role, {})


## True if any active effect on the role has params[flag] == true.
func get_effect_flag(role: StringName, flag: StringName) -> bool:
	for entry: Dictionary in get_effects(role).values():
		if bool((entry["params"] as Dictionary).get(flag, false)):
			return true
	return false


## The smallest `vision_tiles` param of the role's active effects, or -1.0 when none limits sight.
func get_vision_limit_tiles(role: StringName) -> float:
	var limit: float = -1.0
	for entry: Dictionary in get_effects(role).values():
		var params: Dictionary = entry["params"]
		if params.has(MatchTypes.PARAM_VISION_TILES):
			var tiles: float = float(params[MatchTypes.PARAM_VISION_TILES])
			limit = tiles if limit < 0.0 else minf(limit, tiles)
	return limit


func is_revealed(role: StringName) -> bool:
	return get_effect_flag(role, MatchTypes.PARAM_REVEALED)


func is_invisible(role: StringName) -> bool:
	return get_effect_flag(role, MatchTypes.PARAM_INVISIBLE)


func is_catchable(role: StringName) -> bool:
	return not get_effect_flag(role, MatchTypes.PARAM_UNCATCHABLE)


## The active exit as far as this role may know it (-1 = none or secret).
func get_active_exit_for(role: StringName) -> int:
	if int(settings["exit_mode"]) == MatchTypes.ExitMode.FIXED:
		return active_exit_id
	if role == Roles.PANTHER or phase == MatchTypes.Phase.ENDED:
		return active_exit_id
	return -1


func report_diamond_touched(role: StringName) -> void:
	if not is_authority or not is_playing() or role != Roles.PANTHER or diamond_holder != &"":
		return
	diamond_holder = role
	active_exit_id = _pick_exit()
	diamond_holder_changed.emit(diamond_holder)
	active_exit_changed.emit(active_exit_id)
	snapshot_changed.emit()


func report_exit_touched(role: StringName, exit_id: int) -> void:
	if not is_authority or not is_playing() or role != Roles.PANTHER:
		return
	if diamond_holder != Roles.PANTHER or exit_id != active_exit_id:
		return
	_end(Roles.PANTHER, MatchTypes.REASON_ESCAPED)


func report_catch() -> void:
	if not is_authority or not is_playing() or not is_catchable(Roles.PANTHER):
		return
	_end(Roles.CLOUSEAU, MatchTypes.REASON_CAUGHT)


## Start (or refresh) an effect on a role. See MatchTypes.PARAM_* for the params.
func request_effect(target_role: StringName, effect_id: StringName, duration: float, params: Dictionary = {}) -> void:
	if not is_authority:
		request_forwarded.emit(&"request_effect", [target_role, effect_id, duration, params])
		return
	if not _is_active_phase() or duration <= 0.0:
		return
	if not effects.has(target_role):
		effects[target_role] = {}
	var copy: Dictionary = params.duplicate(true)
	(effects[target_role] as Dictionary)[effect_id] = {"ends_at": match_time + duration, "params": copy}
	effect_started.emit(target_role, effect_id, duration, copy)
	snapshot_changed.emit()


func request_end(winner_role: StringName, reason: StringName) -> void:
	if not is_authority:
		request_forwarded.emit(&"request_end", [winner_role, reason])
		return
	if phase != MatchTypes.Phase.ENDED:
		_end(winner_role, reason)


## All synced fields. Clouseau's copy never holds the secret exit.
func get_snapshot(for_role: StringName = &"") -> Dictionary:
	var snapshot: Dictionary = {
		"phase": phase,
		"settings": settings.duplicate(true),
		"time_left": time_left,
		"countdown_left": countdown_left,
		"match_time": match_time,
		"diamond_holder": diamond_holder,
		"active_exit_id": active_exit_id,
		"winner": winner,
		"end_reason": end_reason,
		"effects": effects.duplicate(true),
	}
	var secret: bool = int(settings["exit_mode"]) == MatchTypes.ExitMode.RANDOM and phase != MatchTypes.Phase.ENDED
	if for_role == Roles.CLOUSEAU and secret:
		snapshot["active_exit_id"] = -1
		(snapshot["settings"] as Dictionary)["rng_seed"] = 0
	return snapshot


## Take over a snapshot and emit the signals of everything that changed.
func apply_snapshot(snapshot: Dictionary) -> void:
	var old_phase: int = phase
	var old_holder: StringName = diamond_holder
	var old_exit: int = active_exit_id
	var old_effects: Dictionary = effects
	phase = int(snapshot["phase"])
	settings = (snapshot["settings"] as Dictionary).duplicate(true)
	time_left = float(snapshot["time_left"])
	countdown_left = float(snapshot["countdown_left"])
	match_time = float(snapshot["match_time"])
	diamond_holder = StringName(snapshot["diamond_holder"])
	active_exit_id = int(snapshot["active_exit_id"])
	winner = StringName(snapshot["winner"])
	end_reason = StringName(snapshot["end_reason"])
	effects = (snapshot["effects"] as Dictionary).duplicate(true)
	if phase != old_phase:
		phase_changed.emit(phase)
	if diamond_holder != old_holder:
		diamond_holder_changed.emit(diamond_holder)
	if active_exit_id != old_exit:
		active_exit_changed.emit(active_exit_id)
	if phase == MatchTypes.Phase.ENDED and old_phase != MatchTypes.Phase.ENDED:
		match_ended.emit(winner, end_reason)
	_emit_effect_changes(old_effects)


## Authority: run a request a non-authority peer forwarded.
func handle_forwarded_request(method: StringName, args: Array) -> void:
	if not is_authority or not FORWARDABLE.has(method):
		return
	callv(method, args)


func _is_active_phase() -> bool:
	return phase == MatchTypes.Phase.IDLE or phase == MatchTypes.Phase.PLAYING


func _set_phase(new_phase: int) -> void:
	if phase == new_phase:
		return
	phase = new_phase
	phase_changed.emit(phase)


func _end(winner_role: StringName, reason: StringName) -> void:
	winner = winner_role
	end_reason = reason
	_set_phase(MatchTypes.Phase.ENDED)
	match_ended.emit(winner, end_reason)
	snapshot_changed.emit()


func _pick_exit() -> int:
	if int(settings["exit_mode"]) == MatchTypes.ExitMode.FIXED:
		return int(settings["fixed_exit_id"])
	var ids: Array = settings["exit_ids"]
	var rng := RandomNumberGenerator.new()
	if int(settings["rng_seed"]) == 0:
		rng.randomize()
	else:
		rng.seed = int(settings["rng_seed"])
	return int(ids[rng.randi_range(0, ids.size() - 1)])


func _expire_effects() -> void:
	var expired: Array[Array] = []
	for role: StringName in effects:
		var by_id: Dictionary = effects[role]
		for effect_id: StringName in by_id:
			if float((by_id[effect_id] as Dictionary)["ends_at"]) <= match_time:
				expired.append([role, effect_id])
	for pair: Array in expired:
		(effects[pair[0]] as Dictionary).erase(pair[1])
		effect_ended.emit(pair[0], pair[1])
	if is_authority and not expired.is_empty():
		snapshot_changed.emit()


func _emit_effect_changes(old_effects: Dictionary) -> void:
	for role: StringName in old_effects:
		for effect_id: StringName in old_effects[role] as Dictionary:
			if not has_effect(role, effect_id):
				effect_ended.emit(role, effect_id)
	for role: StringName in effects:
		var before: Dictionary = old_effects.get(role, {})
		for effect_id: StringName in effects[role] as Dictionary:
			var entry: Dictionary = (effects[role] as Dictionary)[effect_id]
			if before.has(effect_id) and is_equal_approx(float((before[effect_id] as Dictionary)["ends_at"]), float(entry["ends_at"])):
				continue
			effect_started.emit(role, effect_id, get_effect_time_left(role, effect_id), entry["params"])
