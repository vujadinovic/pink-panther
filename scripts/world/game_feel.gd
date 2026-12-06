class_name GameFeel
extends Node
## Game feel ("juice"): camera shake, zoom punches, screen blur / tint / vignette, speed lines and dust puffs on the
## big moments of a match. Added by `Match` to every match. Like `SfxPlayer` it only LISTENS (MatchState signals,
## the characters' synced `anim`, objects appearing under AbilityObjects, the owner's `ability_activated`), so no
## ability script knows about it. Everything is visual and local; nothing is sent over the network.
##
## Screen effects belong to ONE screen: each reaction checks whose view is shown (`LocalView.view_role`), e.g. the
## Speed Up zoom is only on Clouseau's screen, the Painted Door blur only on the Panther's. A view switch (Tab)
## clears what is running. Turn it down or off from the command line: `godot -- juice=0.5`, `godot -- nojuice`.
## Ideas and sources: docs/juice.md.

const PINK := Color("ff5fb4")
const DANGER_RED := Color(0.42, 0.0, 0.08)
const ALARM_RED := Color(1.0, 0.15, 0.2)
const SLIP_PINK := Color(1.0, 0.35, 0.7)

## Panther's screen darkens at the edges when Clouseau is this close and in sight (tiles).
@export var danger_tiles: float = 4.5
## Strongest danger vignette (0..1), when Clouseau is right next to him.
@export var danger_vignette: float = 0.6
## Heartbeat vignette pulses every second in the last seconds of a round (s).
@export var heartbeat_seconds: float = 30.0
## Wider view while Clouseau's Speed Up runs (zoom multiplier, < 1 = wider).
@export var speed_up_zoom: float = 0.88
## How far the view leads in the roll direction (px).
@export var roll_kick_px: float = 18.0

## 1 = normal, 0 = off (also: `-- nojuice`, `-- juice=0.5`). Read when a match starts.
static var intensity: float = 1.0

var fx: ScreenFx
var _camera: GameCamera
var _objects_root: Node = null
var _anims: Dictionary = {}
var _cut_lassos: Dictionary = {}
var _recent: Dictionary = {}
var _speed_left: float = 0.0
var _painting_door: PaintedDoor = null
var _painting_age: float = 0.0
var _last_heartbeat: int = -1


func _ready() -> void:
	name = "GameFeel"
	intensity = _read_intensity()
	fx = ScreenFx.new()
	add_child(fx)
	var match_node := get_parent() as Match
	if match_node != null:
		_camera = match_node.get_node_or_null("ViewCamera") as GameCamera
		if match_node.get_map() != null:
			_objects_root = match_node.get_map().get_ability_objects_root()
	if _objects_root != null:
		_objects_root.child_entered_tree.connect(_on_object_added)
	MatchState.effect_started.connect(_on_effect_started)
	MatchState.effect_ended.connect(_on_effect_ended)
	MatchState.diamond_holder_changed.connect(_on_diamond_holder_changed)
	MatchState.phase_changed.connect(_on_phase_changed)
	MatchState.match_ended.connect(_on_match_ended)
	LocalView.view_role_changed.connect(_on_view_role_changed)


func _process(delta: float) -> void:
	_poll_characters()
	_poll_lassos()
	_update_speed_up(delta)
	_update_painting(delta)
	_update_danger()
	_update_heartbeat()


static func _read_intensity() -> float:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "nojuice":
			return 0.0
		if arg.begins_with("juice="):
			return clampf(float(arg.trim_prefix("juice=")), 0.0, 2.0)
	return 1.0


# --- Helpers (all scaled by intensity) ----------------------------------------------------------------------

func _is_view(role: StringName) -> bool:
	return LocalView.view_role == role


## True at most once per `gap` seconds for a key (effects that refresh every frame: cameras, lasers).
func _fresh(key: String, gap: float) -> bool:
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - float(_recent.get(key, -1000.0)) < gap:
		return false
	_recent[key] = now
	return true


func _trauma(amount: float) -> void:
	if _camera != null and intensity > 0.0:
		_camera.add_trauma(amount * intensity)


func _punch(amount: float, length: float = 0.35) -> void:
	if _camera != null and intensity > 0.0:
		_camera.punch_zoom(amount * intensity, length)


func _kick(push: Vector2) -> void:
	if _camera != null and intensity > 0.0:
		_camera.kick(push * intensity)


func _pulse(channel: StringName, peak: float, attack: float, hold: float, release: float,
		color: Color = Color(0, 0, 0, 0)) -> void:
	if intensity > 0.0:
		fx.pulse(channel, peak * minf(intensity, 1.0), attack, hold, release, color)


func _hold(channel: StringName, id: StringName, value: float, fade: float, color: Color = Color(0, 0, 0, 0)) -> void:
	fx.set_hold(channel, id, value * minf(intensity, 1.0), fade, color)


# --- Match events --------------------------------------------------------------------------------------------

func _on_phase_changed(new_phase: int) -> void:
	if new_phase == MatchTypes.Phase.PLAYING:
		_punch(0.06, 0.4)  # "GO!"


func _on_diamond_holder_changed(holder_role: StringName) -> void:
	if holder_role == &"":
		return
	# Both screens: the alarm goes off.
	_trauma(0.4)
	_punch(0.1, 0.5)
	_pulse(&"aberration", 6.0, 0.02, 0.1, 0.5)
	_pulse(&"flash", 0.3, 0.0, 0.03, 0.25, Color.WHITE)


func _on_match_ended(_winner: StringName, reason: StringName) -> void:
	_stop_speed_up(0.3)
	_hold(&"vignette", &"danger", 0.0, 0.3)
	if reason == MatchTypes.REASON_CAUGHT:
		_pulse(&"flash", 0.35, 0.0, 0.04, 0.3, Color.WHITE)


func _on_view_role_changed(_role: StringName) -> void:
	fx.clear()  # the camera clears its own part
	_speed_left = 0.0
	_painting_door = null


func _on_effect_started(role: StringName, effect_id: StringName, duration: float, _params: Dictionary) -> void:
	match effect_id:
		ScissorsAbility.CUT_EFFECT:
			if _is_view(role):
				_trauma(0.08)
				_punch(0.02, 0.2)
		PaintSpillAbility.SLIP_EFFECT:
			if _is_view(Roles.CLOUSEAU):
				# He slips in pink paint: the view rocks, goes pink at the edges and a little blurry.
				if _camera != null and intensity > 0.0:
					_camera.sway(4.5 * intensity, duration, 1.4)
				_trauma(0.3)
				_pulse(&"tint", 0.3, 0.05, duration * 0.4, duration * 0.6, SLIP_PINK)
				_pulse(&"vignette", 0.65, 0.05, duration * 0.4, duration * 0.6, SLIP_PINK)
				_pulse(&"blur", 0.25, 0.05, duration * 0.3, duration * 0.5)
			elif _is_view(Roles.PANTHER):
				_punch(0.05, 0.3)  # gotcha
		LassoProjectile.EFFECT_ID:
			if _is_view(Roles.PANTHER):
				_trauma(0.45)
				_punch(0.06, 0.3)
				_pulse(&"aberration", 7.0, 0.02, 0.1, 0.45)
				_pulse(&"vignette", 0.55, 0.04, 0.3, 0.6, ALARM_RED)
			elif _is_view(Roles.CLOUSEAU):
				_trauma(0.25)
				_punch(0.07, 0.35)
		NetProjectile.EFFECT_ID:
			_trauma(0.4)
			_pulse(&"aberration", 5.0, 0.02, 0.1, 0.4)
		BlackoutAbility.EFFECT_ID:
			if role == Roles.PANTHER:  # put on both players: react once
				_trauma(0.3)
				_pulse(&"aberration", 4.0, 0.02, 0.15, 0.4)
		&"laser_reveal":
			if _is_view(Roles.PANTHER) and role == Roles.PANTHER and _fresh("laser", 0.8):
				_trauma(0.3)
				_pulse(&"flash", 0.35, 0.0, 0.03, 0.3, ALARM_RED)
				_pulse(&"aberration", 4.0, 0.02, 0.1, 0.35)
		&"camera_reveal":
			if _is_view(Roles.PANTHER) and role == Roles.PANTHER and _fresh("camera", 2.5):
				_trauma(0.1)
				_pulse(&"vignette", 0.7, 0.08, 0.5, 0.7, ALARM_RED)


func _on_effect_ended(role: StringName, effect_id: StringName) -> void:
	if effect_id == BlackoutAbility.EFFECT_ID and role == Roles.PANTHER and MatchState.is_playing():
		_pulse(&"flash", 0.25, 0.0, 0.03, 0.3, Color.WHITE)  # the lights come back


# --- Objects made by abilities -------------------------------------------------------------------------------

func _on_object_added(node: Node) -> void:
	if node is PaintPuddle:
		if _is_view(Roles.PANTHER):
			var panther: Character = Character.find(get_tree(), Roles.PANTHER)
			_trauma(0.12)
			if panther != null:
				_kick(-panther.facing * 10.0)  # recoil of the throw
	elif node is LassoProjectile:
		if _is_view(Roles.CLOUSEAU):
			var clouseau: Character = Character.find(get_tree(), Roles.CLOUSEAU)
			_trauma(0.06)
			if clouseau != null:
				_kick(clouseau.facing * 14.0)  # the view follows the throw
	elif node is PaintedDoor:
		_on_door_added.call_deferred(node)  # its data (painting or exit) is set right after it enters


func _on_door_added(door: PaintedDoor) -> void:
	if not is_instance_valid(door):
		return
	if door.get("_kind") == &"entrance":
		if _is_view(Roles.PANTHER):
			# He paints a door: the world melts into pink while he paints (0.3 s).
			_painting_door = door
			_painting_age = 0.0
			_hold(&"blur", &"door", 0.55, 0.3)
			_hold(&"wobble", &"door", 0.8, 0.3)
			_hold(&"tint", &"door", 0.35, 0.3, PINK)
		return
	# He comes out of the exit door: a hard cut with a pink blur that clears.
	if _is_view(Roles.PANTHER):
		_release_painting(0.01)
		if _camera != null:
			_camera.snap_to_target()
		_pulse(&"blur", 1.0, 0.0, 0.08, 0.55)
		_pulse(&"wobble", 1.0, 0.0, 0.1, 0.6)
		_pulse(&"tint", 0.5, 0.0, 0.05, 0.5, PINK)
		_pulse(&"flash", 0.45, 0.0, 0.02, 0.35, PINK)
		_punch(0.15, 0.6)
		_trauma(0.2)
	elif _is_view(Roles.CLOUSEAU):
		_trauma(0.15)  # something happened behind him


func _update_painting(delta: float) -> void:
	if _painting_door == null:
		return
	_painting_age += delta
	# Rooted while painting (cancelled), or no exit spot: the blur goes away.
	if not is_instance_valid(_painting_door) or _painting_door.is_cancelled() or _painting_age > 0.6:
		_release_painting(0.25)


func _release_painting(fade: float) -> void:
	_painting_door = null
	for channel: StringName in [&"blur", &"wobble", &"tint"]:
		_hold(channel, &"door", 0.0, fade)


## A Lasso that the Scissors cut: both screens get a sharp flash.
func _poll_lassos() -> void:
	if _objects_root == null or not is_instance_valid(_objects_root):
		return
	for child: Node in _objects_root.get_children():
		var lasso := child as LassoProjectile
		if lasso != null and lasso.stage == LassoProjectile.Stage.CUT and not _cut_lassos.has(lasso.get_instance_id()):
			_cut_lassos[lasso.get_instance_id()] = true
			_trauma(0.3)
			_punch(0.05, 0.3)
			_pulse(&"flash", 0.35, 0.0, 0.03, 0.2, Color.WHITE)


# --- Characters ------------------------------------------------------------------------------------------------

func _poll_characters() -> void:
	for node: Node in get_tree().get_nodes_in_group("characters"):
		var character := node as Character
		if character == null:
			continue
		if not character.has_meta(&"juice_bound"):
			character.set_meta(&"juice_bound", true)
			var slots: AbilitySlots = character.get_abilities()
			if slots != null:
				slots.ability_activated.connect(_on_ability_activated.bind(character))
		var id: int = character.get_instance_id()
		var anim: StringName = character.anim
		if anim == _anims.get(id, &""):
			continue
		_anims[id] = anim
		if anim == &"roll" or anim == &"slide":
			_on_roll(character)


func _on_roll(character: Character) -> void:
	# The fog lets ~10% through: a puff the viewer cannot see would give the roller's spot away.
	var viewer: Character = LocalView.get_view_character()
	if viewer == character or (viewer != null and Vision.can_see(viewer, character)):
		DustPuff.spawn(character, -character.facing)
	if _is_view(character.role) and character == LocalView.get_view_character():
		_kick(character.facing * roll_kick_px)
		_trauma(0.04)


func _on_ability_activated(slot: int, ability_id: StringName, character: Character) -> void:
	if ability_id != &"speed_up" or not is_instance_valid(character) or not _is_view(character.role):
		return
	var ability: Ability = character.get_abilities().get_ability(slot)
	_speed_left = float(ability.get("duration")) if ability != null and ability.get("duration") != null else 2.1
	# Speed Up: a punch in, then a wider view with speed lines while it runs.
	_punch(0.07, 0.25)
	_trauma(0.12)
	if _camera != null and intensity > 0.0:
		_camera.set_zoom_hold(&"speed_up", lerpf(1.0, speed_up_zoom, minf(intensity, 1.0)), 0.3)
	_hold(&"speed_lines", &"speed_up", 0.85, 0.15)
	_hold(&"aberration", &"speed_up", 1.5, 0.15)


func _update_speed_up(delta: float) -> void:
	if _speed_left <= 0.0:
		return
	_speed_left -= delta
	if _speed_left <= 0.0:
		_stop_speed_up(0.45)


func _stop_speed_up(fade: float) -> void:
	_speed_left = 0.0
	if _camera != null:
		_camera.clear_zoom_hold(&"speed_up", fade)
	_hold(&"speed_lines", &"speed_up", 0.0, fade)
	_hold(&"aberration", &"speed_up", 0.0, fade)


# --- Tension ---------------------------------------------------------------------------------------------------

## The Panther's screen closes in (dark red edges, beating) while Clouseau is near and in sight.
func _update_danger() -> void:
	var level: float = 0.0
	if MatchState.is_playing() and _is_view(Roles.PANTHER):
		var panther: Character = Character.find(get_tree(), Roles.PANTHER)
		var clouseau: Character = Character.find(get_tree(), Roles.CLOUSEAU)
		if panther != null and clouseau != null:
			var reach: float = danger_tiles * 64.0
			var dist: float = panther.global_position.distance_to(clouseau.global_position)
			if dist < reach and Vision.can_see(panther, clouseau):
				var near: float = 1.0 - dist / reach
				var beat: float = 0.85 + 0.15 * sin(Time.get_ticks_msec() / 1000.0 * TAU * (1.2 + near))
				level = danger_vignette * near * beat
	if level > 0.0 or fx.get_value(&"vignette") > 0.0:
		_hold(&"vignette", &"danger", level, 0.15, DANGER_RED if level > 0.0 else Color(0, 0, 0, 0))


## Last seconds of the round: a red heartbeat at the screen edges, once a second, stronger toward the end.
func _update_heartbeat() -> void:
	if not MatchState.is_playing() or MatchState.time_left > heartbeat_seconds:
		_last_heartbeat = -1
		return
	var second: int = ceili(MatchState.time_left)
	if second == _last_heartbeat:
		return
	_last_heartbeat = second
	var urgency: float = 1.0 - MatchState.time_left / heartbeat_seconds
	_pulse(&"vignette", 0.2 + 0.3 * urgency, 0.06, 0.04, 0.45, ALARM_RED)
