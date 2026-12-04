class_name AlertLight
extends CanvasModulate
## Turns the room lighting red (the HUD is on another CanvasLayer and keeps its
## colors). White until start() is called.

@export var alert_color: Color = Color(1.0, 0.52, 0.55)
## Darker end of the pulse.
@export var pulse_color: Color = Color(0.82, 0.36, 0.42)
## Pulses per second (0 = steady).
@export_range(0.0, 4.0, 0.1) var pulse_rate: float = 0.8
## Time to fade from normal light to red.
@export_range(0.0, 3.0, 0.05, "suffix:s") var fade_time: float = 0.35

var is_alert: bool = false

var _time: float = 0.0


func start() -> void:
	is_alert = true


func _process(delta: float) -> void:
	if not is_alert:
		return
	_time += delta
	var wave: float = 0.5 - 0.5 * cos(_time * TAU * pulse_rate)
	var target: Color = alert_color.lerp(pulse_color, wave)
	var weight: float = 1.0 if fade_time <= 0.0 else clampf(_time / fade_time, 0.0, 1.0)
	color = Color.WHITE.lerp(target, weight)
