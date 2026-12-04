class_name PaintTestCamera
extends Node2D
## TEST ONLY (area A): a stand-in for a security camera, so the paint mechanics
## can be tried without area B's branch. In group "cameras", with blind(seconds)
## and is_blind() like the real one. It sees nothing and hurts nobody.

var _blind_left: float = 0.0
var _clock: float = 0.0


func _ready() -> void:
	add_to_group("cameras")


func blind(seconds: float) -> void:
	_blind_left = maxf(_blind_left, seconds)
	Events.camera_blinded.emit(self)


func is_blind() -> bool:
	return _blind_left > 0.0


func _process(delta: float) -> void:
	_clock += delta
	_blind_left = maxf(_blind_left - delta, 0.0)
	queue_redraw()


func _draw() -> void:
	# A short pillar with a camera head that swings; pink lens when painted.
	draw_colored_polygon(DrawUtil.ellipse(Vector2(0.0, 6.0), Vector2(40.0, 18.0), 20), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(-24.0, -64.0, 48.0, 64.0), Color("4a4560"))
	draw_rect(Rect2(-24.0, -64.0, 10.0, 64.0), Color("5e5878"))
	draw_colored_polygon(DrawUtil.ellipse(Vector2(0.0, -64.0), Vector2(24.0, 10.0), 16), Color("6c6485"))
	var look: Vector2 = Vector2.from_angle(sin(_clock * 0.8) * 0.9 + PI * 0.5) * 30.0
	var head := Vector2(0.0, -72.0)
	draw_line(head, head + look, Color("221c33"), 22.0)
	draw_line(head, head + look, Color("d7dbe6"), 16.0)
	var lens: Color = Color("ff6fb5") if is_blind() else Color(1.0, 0.86, 0.25)
	draw_circle(head + look, 8.0, Color("221c33"))
	draw_circle(head + look, 6.0, lens)
	var font: Font = ThemeDB.fallback_font
	var label: String = "BLIND %.0f" % ceilf(_blind_left) if is_blind() else "CAMERA (dummy)"
	draw_string_outline(font, Vector2(-160.0, -110.0), label, HORIZONTAL_ALIGNMENT_CENTER, 320.0, 24, 6, Color.BLACK)
	draw_string(font, Vector2(-160.0, -110.0), label, HORIZONTAL_ALIGNMENT_CENTER, 320.0, 24, Color.WHITE)
