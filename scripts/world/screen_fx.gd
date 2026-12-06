class_name ScreenFx
extends CanvasLayer
## Full-screen game-feel effects over the world and the fog, under the HUD (layer 6: above the blackout shade 5,
## under the alarm 9 and the HUD 10). One shader (`assets/shaders/screen_fx.gdshader`) with a few channels:
## blur, wobble, aberration (px), speed_lines, tint, vignette, flash. Each channel is the largest of its
## held values (`set_hold`, by id) and its running pulses (`pulse`). Visual only, local, made by `GameFeel`.
## The rectangle is hidden while every channel is 0, so it costs nothing when idle.

const SHADER: Shader = preload("res://assets/shaders/screen_fx.gdshader")
const CHANNELS: Array[StringName] = [&"blur", &"wobble", &"aberration", &"speed_lines", &"tint", &"vignette", &"flash"]
## Channels that also take a color (shader uniform `<channel>_color`).
const COLOR_CHANNELS: Array[StringName] = [&"tint", &"vignette", &"flash"]
const LAYER: int = 6

var _rect: ColorRect
var _material: ShaderMaterial
var _time: float = 0.0
## channel -> {id -> {"value", "target", "rate"}}
var _holds: Dictionary = {}
## channel -> Array of {"peak", "attack", "hold", "release", "t"}
var _pulses: Dictionary = {}
var _values: Dictionary = {}


func _init() -> void:
	layer = LAYER
	name = "ScreenFx"
	for channel: StringName in CHANNELS:
		_holds[channel] = {}
		_pulses[channel] = []
		_values[channel] = 0.0


func _ready() -> void:
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_rect = ColorRect.new()
	_rect.name = "Fx"
	_rect.material = _material
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.visible = false
	add_child(_rect)


## A short effect: rises to `peak` in `attack` s, stays `hold` s, fades out in `release` s.
## A color (alpha > 0) recolors the channel (tint, vignette, flash).
func pulse(channel: StringName, peak: float, attack: float, hold: float, release: float,
		color: Color = Color(0, 0, 0, 0)) -> void:
	if not _pulses.has(channel) or peak <= 0.0:
		return
	(_pulses[channel] as Array).append({"peak": peak, "attack": attack, "hold": hold, "release": release, "t": 0.0})
	_set_color(channel, color)


## Hold a channel at `value` under an id (0 lets it go), reached in `fade` seconds.
func set_hold(channel: StringName, id: StringName, value: float, fade: float = 0.2,
		color: Color = Color(0, 0, 0, 0)) -> void:
	if not _holds.has(channel):
		return
	var holds: Dictionary = _holds[channel]
	var hold: Dictionary = holds.get(id, {"value": 0.0, "target": -1.0})
	if not is_equal_approx(float(hold["target"]), value):  # same target again: keep the rate, so it really arrives
		hold["target"] = value
		hold["rate"] = absf(value - float(hold["value"])) / maxf(fade, 0.001)
	holds[id] = hold
	_set_color(channel, color)


## The value of a channel this frame.
func get_value(channel: StringName) -> float:
	return float(_values.get(channel, 0.0))


func is_active() -> bool:
	return _rect != null and _rect.visible


## Stop everything at once (a view switch).
func clear() -> void:
	for channel: StringName in CHANNELS:
		(_holds[channel] as Dictionary).clear()
		(_pulses[channel] as Array).clear()
		_values[channel] = 0.0
	if _rect != null:
		_rect.visible = false


func _process(delta: float) -> void:
	_time += delta
	var any: bool = false
	for channel: StringName in CHANNELS:
		var value: float = 0.0
		var holds: Dictionary = _holds[channel]
		for id: StringName in holds.keys():
			var hold: Dictionary = holds[id]
			hold["value"] = move_toward(float(hold["value"]), float(hold["target"]), float(hold["rate"]) * delta)
			if float(hold["target"]) <= 0.0 and float(hold["value"]) <= 0.0:
				holds.erase(id)
			else:
				value = maxf(value, float(hold["value"]))
		var pulses: Array = _pulses[channel]
		for i in range(pulses.size() - 1, -1, -1):
			var p: Dictionary = pulses[i]
			p["t"] = float(p["t"]) + delta
			var level: float = _pulse_level(p)
			if level < 0.0:
				pulses.remove_at(i)
			else:
				value = maxf(value, level)
		_values[channel] = value
		if value > 0.001:
			any = true
	_rect.visible = any
	if not any:
		return
	for channel: StringName in CHANNELS:
		_material.set_shader_parameter(channel, float(_values[channel]))
	_material.set_shader_parameter(&"time_s", _time)


## The level of a pulse at its time, or -1 when it is over.
func _pulse_level(p: Dictionary) -> float:
	var t: float = float(p["t"])
	var peak: float = float(p["peak"])
	var attack: float = float(p["attack"])
	var hold: float = float(p["hold"])
	var release: float = float(p["release"])
	if t < attack:
		return peak * t / attack
	t -= attack
	if t < hold:
		return peak
	t -= hold
	if t < release:
		var k: float = 1.0 - t / release
		return peak * k * k
	return -1.0


func _set_color(channel: StringName, color: Color) -> void:
	if color.a > 0.0 and channel in COLOR_CHANNELS and _material != null:
		_material.set_shader_parameter(StringName(String(channel) + "_color"), color)
