class_name GameCamera
extends Camera2D
## Follows a target with smoothing, stays inside the level, can shake.
## (Smoothing itself = Camera2D position_smoothing_* properties.)
## Game feel ("juice", driven by `GameFeel`): trauma shake (`add_trauma`), zoom punches (`punch_zoom`), held zoom
## levels (`set_zoom_hold`), a directional kick (`kick`) and a rocking tilt (`sway`). They are all visual and local.

## Node to follow (usually a character).
@export var target: Node2D
## Follow the character LocalView shows (replaces `target`).
@export var follow_local_view: bool = true
## If set, the camera limits are fitted to this layer's used tiles.
@export var bounds_layer: TileMapLayer
## How fast the shake fades (px/s).
@export var shake_decay: float = 56.0

## Largest trauma shake offset (px) at trauma 1 (the shake grows with trauma squared).
@export var trauma_max_offset: float = 26.0
## Largest trauma shake roll (degrees) at trauma 1.
@export var trauma_max_roll: float = 1.6
## How fast trauma fades (per second; trauma runs from 0 to 1).
@export var trauma_decay: float = 1.6
## How fast a kick springs back (higher = snappier).
@export var kick_return: float = 11.0

var _shake: float = 0.0
var _trauma: float = 0.0
var _noise := FastNoiseLite.new()
var _noise_time: float = 0.0
var _punch_amount: float = 0.0
var _punch_time: float = 0.0
var _punch_length: float = 0.0
## id -> {"target": mult, "value": mult, "rate": per second}
var _zoom_holds: Dictionary = {}
var _kick := Vector2.ZERO
var _sway_degrees: float = 0.0
var _sway_time: float = 0.0
var _sway_length: float = 0.0
var _sway_freq: float = 1.5


func _ready() -> void:
	ignore_rotation = false  # the trauma roll and the paint-slip sway tilt the view
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_noise.frequency = 1.0
	_noise.seed = randi()
	if bounds_layer != null:
		_fit_limits(bounds_layer)
	if target != null:
		global_position = target.global_position
		reset_smoothing()
	if follow_local_view:
		LocalView.view_role_changed.connect(_on_view_role_changed)


func _process(delta: float) -> void:
	if follow_local_view and not is_instance_valid(target):
		# Characters spawn after the camera is ready: pick the target up and jump to it.
		target = LocalView.get_view_character()
		if target != null:
			global_position = target.global_position
			reset_smoothing()
	if is_instance_valid(target):
		global_position = target.global_position
	var shake_offset := Vector2.ZERO
	if _shake > 0.0:
		_shake = maxf(_shake - shake_decay * delta, 0.0)
		shake_offset = Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake))
	_process_juice(delta)
	var power: float = _trauma * _trauma
	var trauma_offset := Vector2.ZERO
	var roll: float = 0.0
	if power > 0.0:
		_noise_time += delta * 30.0
		trauma_offset = Vector2(_noise.get_noise_2d(_noise_time, 0.0), _noise.get_noise_2d(0.0, _noise_time)) \
				* trauma_max_offset * power
		roll = deg_to_rad(trauma_max_roll) * power * _noise.get_noise_2d(_noise_time, 100.0)
	offset = (shake_offset + trauma_offset + _kick).round()
	rotation = roll + _sway_angle()
	zoom = Vector2.ONE * get_zoom_factor()


## Add screen shake (px). Anyone can call this through a reference to the camera.
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


## Add trauma (0..1, adds up to 1). The shake is trauma squared, so small hits stay small.
func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func get_trauma() -> float:
	return _trauma


## A quick zoom in (`amount` 0.1 = 10% closer, negative = out) that eases back over `length` seconds.
func punch_zoom(amount: float, length: float = 0.35) -> void:
	if absf(amount) < absf(_current_punch()):
		return
	_punch_amount = amount
	_punch_time = 0.0
	_punch_length = maxf(length, 0.01)


## Hold a zoom level (`mult` 1.0 = normal, 0.9 = 10% wider) under an id, reached in `fade` seconds. Holds multiply.
func set_zoom_hold(id: StringName, mult: float, fade: float = 0.2) -> void:
	var hold: Dictionary = _zoom_holds.get(id, {"value": 1.0, "target": -1.0})
	if is_equal_approx(float(hold["target"]), mult):
		return  # same target again: keep the rate, so it really arrives
	hold["target"] = mult
	hold["rate"] = absf(mult - float(hold["value"])) / maxf(fade, 0.001)
	_zoom_holds[id] = hold


## Let a held zoom go back to normal in `fade` seconds.
func clear_zoom_hold(id: StringName, fade: float = 0.3) -> void:
	if _zoom_holds.has(id):
		set_zoom_hold(id, 1.0, fade)


## Push the view by `push` px; it springs back.
func kick(push: Vector2) -> void:
	_kick += push


## Rock the view left and right (`degrees` at the start), fading over `length` seconds.
func sway(degrees: float, length: float, frequency: float = 1.5) -> void:
	_sway_degrees = degrees
	_sway_time = 0.0
	_sway_length = maxf(length, 0.01)
	_sway_freq = frequency


## Zoom multiplier of all juice (1.0 = normal).
func get_zoom_factor() -> float:
	var factor: float = 1.0 + _current_punch()
	for id: StringName in _zoom_holds:
		factor *= float(_zoom_holds[id]["value"])
	return factor


## Jump to the target with no smoothing pan (a teleport: the Painted Door).
func snap_to_target() -> void:
	if is_instance_valid(target):
		global_position = target.global_position
		reset_smoothing()


## Stop every juice effect at once (a view switch).
func clear_juice() -> void:
	_trauma = 0.0
	_punch_amount = 0.0
	_zoom_holds.clear()
	_kick = Vector2.ZERO
	_sway_length = 0.0


func _process_juice(delta: float) -> void:
	_trauma = maxf(_trauma - trauma_decay * delta, 0.0)
	if _punch_amount != 0.0:
		_punch_time += delta
		if _punch_time >= _punch_length:
			_punch_amount = 0.0
	for id: StringName in _zoom_holds.keys():
		var hold: Dictionary = _zoom_holds[id]
		hold["value"] = move_toward(float(hold["value"]), float(hold["target"]), float(hold["rate"]) * delta)
		if is_equal_approx(float(hold["target"]), 1.0) and is_equal_approx(float(hold["value"]), 1.0):
			_zoom_holds.erase(id)
	_kick = _kick.lerp(Vector2.ZERO, 1.0 - exp(-kick_return * delta))
	if _kick.length() < 0.25:
		_kick = Vector2.ZERO
	if _sway_length > 0.0:
		_sway_time += delta
		if _sway_time >= _sway_length:
			_sway_length = 0.0


## The punch right now: a fast rise (first 15%), then an ease back to zero.
func _current_punch() -> float:
	if _punch_amount == 0.0:
		return 0.0
	var t: float = _punch_time / _punch_length
	if t < 0.15:
		return _punch_amount * ease(t / 0.15, 0.5)
	var back: float = 1.0 - (t - 0.15) / 0.85
	return _punch_amount * back * back


func _sway_angle() -> float:
	if _sway_length <= 0.0:
		return 0.0
	var fade: float = 1.0 - _sway_time / _sway_length
	return deg_to_rad(_sway_degrees) * fade * sin(TAU * _sway_freq * _sway_time)


func _on_view_role_changed(_role: StringName) -> void:
	# No jump: position smoothing pans over to the other character.
	target = LocalView.get_view_character()
	clear_juice()  # a zoom or tilt of the other player's screen must not carry over


func _fit_limits(layer: TileMapLayer) -> void:
	var used: Rect2i = layer.get_used_rect()
	if used.size == Vector2i.ZERO or layer.tile_set == null:
		return
	var tile_size: Vector2 = Vector2(layer.tile_set.tile_size)
	var top_left: Vector2 = layer.to_global(Vector2(used.position) * tile_size)
	var bottom_right: Vector2 = layer.to_global(Vector2(used.end) * tile_size)
	limit_left = int(top_left.x)
	limit_top = int(top_left.y)
	limit_right = int(bottom_right.x)
	limit_bottom = int(bottom_right.y)
