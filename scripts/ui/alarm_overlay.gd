class_name AlarmOverlay
extends CanvasLayer
## The burglar alarm: when the Panther takes the diamond the screen goes red for 5 seconds, for both players. A pulsing
## red wash, a red vignette, two siren lamps in the bottom corners throwing sweeping beams and a blinking "ALARM!".
## Visual only: every peer starts it from MatchState.diamond_holder_changed (the snapshot makes it fire on both
## computers). Made by MatchHud; it sits under the HUD (layer 9) and ignores the mouse.

const DURATION: float = 5.0
const FADE_IN: float = 0.25
const FADE_OUT: float = 0.8
## Speed of the siren: pulses per second.
const PULSE_HZ: float = 1.6
const RED: Color = UiPalette.DANGER
const RED_DARK: Color = UiPalette.DANGER_DEEP
const OUTLINE: Color = UiPalette.INK
## Size of the "! ALARM !" (Titan One).
const TEXT_SIZE: int = UiPalette.SIZE_TITLE

var _time_left: float = 0.0
var _clock: float = 0.0
var _canvas: Control
var _vignette: GradientTexture2D


func _ready() -> void:
	layer = 9
	_canvas = Control.new()
	_canvas.name = "Alarm"
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_alarm)
	add_child(_canvas)
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.45, 1.0])
	gradient.colors = PackedColorArray([Color(RED, 0.0), Color(RED, 0.85)])
	_vignette = GradientTexture2D.new()
	_vignette.gradient = gradient
	_vignette.fill = GradientTexture2D.FILL_RADIAL
	_vignette.fill_from = Vector2(0.5, 0.5)
	_vignette.fill_to = Vector2(1.0, 0.5)
	_vignette.width = 256
	_vignette.height = 144
	MatchState.diamond_holder_changed.connect(_on_holder_changed)
	MatchState.phase_changed.connect(_on_phase_changed)
	visible = false


func _process(delta: float) -> void:
	if _time_left <= 0.0:
		return
	_time_left -= delta
	_clock += delta
	if _time_left <= 0.0:
		visible = false
		return
	_canvas.queue_redraw()


## True while the alarm is on.
func is_ringing() -> bool:
	return _time_left > 0.0


## Seconds of alarm left.
func get_time_left() -> float:
	return maxf(_time_left, 0.0)


func start() -> void:
	_time_left = DURATION
	_clock = 0.0
	visible = true
	_canvas.queue_redraw()


func stop() -> void:
	_time_left = 0.0
	visible = false


func _on_holder_changed(holder: StringName) -> void:
	if holder != &"" and MatchState.phase == MatchTypes.Phase.PLAYING:
		start()


func _on_phase_changed(new_phase: int) -> void:
	if new_phase != MatchTypes.Phase.PLAYING:
		stop()


## 0..1, how strong the alarm is now (fades in and out at its ends).
func _strength() -> float:
	var elapsed: float = DURATION - _time_left
	return clampf(minf(elapsed / FADE_IN, _time_left / FADE_OUT), 0.0, 1.0)


func _draw_alarm() -> void:
	var size: Vector2 = _canvas.size
	var strength: float = _strength()
	# A siren is a saw: it swells and drops quickly.
	var wave: float = fmod(_clock * PULSE_HZ, 1.0)
	var pulse: float = 1.0 - wave * wave
	# Red wash over everything, strongest at the start of every pulse.
	_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(RED, (0.04 + 0.11 * pulse) * strength))
	# The edges of the screen glow.
	_canvas.draw_texture_rect(_vignette, Rect2(Vector2.ZERO, size), false, Color(UiPalette.PAPER, (0.35 + 0.45 * pulse) * strength))
	# Two siren lamps in the bottom corners, each throwing a sweeping beam across the screen.
	_draw_siren(Vector2(64.0, size.y - 64.0), 1.0, strength)
	_draw_siren(Vector2(size.x - 64.0, size.y - 64.0), -1.0, strength)
	_draw_text(size, strength, pulse)


## A siren lamp on a base: a rotating soft beam, a thick-outlined red dome with a shine, flashing rays.
func _draw_siren(at: Vector2, side: float, strength: float) -> void:
	var angle: float = _clock * 5.0 * side
	# The beam: three wedges, the thin one brightest, so the edge is soft.
	for k in 2:
		var dir: float = angle + PI * float(k)
		for wedge: Vector2 in [Vector2(0.26, 0.035), Vector2(0.17, 0.05), Vector2(0.09, 0.07)]:
			var spread: float = wedge.x
			var alpha: float = wedge.y
			var points := PackedVector2Array([
				at,
				at + Vector2.from_angle(dir - spread) * 1100.0,
				at + Vector2.from_angle(dir + spread) * 1100.0,
			])
			_canvas.draw_colored_polygon(points, Color(RED.lerp(UiPalette.PAPER, 0.3), alpha * strength))
	# Short rays that flash round the dome.
	var flash: float = 0.5 + 0.5 * sin(angle * 3.0)
	for i in 8:
		var a: float = TAU * float(i) / 8.0 + angle * 0.2
		var from: Vector2 = at + Vector2.from_angle(a) * 30.0
		var to: Vector2 = at + Vector2.from_angle(a) * (40.0 + 8.0 * flash)
		_canvas.draw_line(from, to, Color(OUTLINE, strength), 6.0)
		_canvas.draw_line(from, to, Color(RED.lerp(UiPalette.PAPER, 0.5), strength * (0.6 + 0.4 * flash)), 3.0)
	# The base (a dark trapezoid) and the dome.
	var base := PackedVector2Array([at + Vector2(-28.0, 24.0), at + Vector2(28.0, 24.0), at + Vector2(22.0, 10.0), at + Vector2(-22.0, 10.0)])
	_canvas.draw_colored_polygon(base, Color(OUTLINE, strength))
	_canvas.draw_rect(Rect2(at + Vector2(-19.0, 13.0), Vector2(38.0, 8.0)), Color(RED_DARK, strength))
	_canvas.draw_circle(at, 25.0, Color(OUTLINE, strength))
	_canvas.draw_circle(at, 20.0, Color(RED_DARK.lerp(RED, 0.5 + 0.5 * flash), strength))
	_canvas.draw_circle(at + Vector2(-3.0, -3.0), 13.0, Color(RED.lerp(UiPalette.PAPER, 0.2 * flash), strength))
	_canvas.draw_circle(at + Vector2(-8.0, -9.0), 5.0, Color(UiPalette.PAPER, 0.75 * strength))


## "! ALARM !" under the timer: Titan One with an INK outline, blinking with the siren.
func _draw_text(size: Vector2, strength: float, pulse: float) -> void:
	var text: String = "! ALARM !"
	var font: Font = UiPalette.font(&"display")
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x
	var origin := Vector2((size.x - width) * 0.5, 156.0)
	var alpha: float = strength * (0.55 + 0.45 * pulse)
	_canvas.draw_string_outline(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE, 14, Color(OUTLINE, alpha))
	_canvas.draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE, Color(RED.lerp(UiPalette.PAPER, 0.2), alpha))
