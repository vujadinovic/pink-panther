@tool
class_name PlayerVisual
extends Node2D
## Placeholder art for the thief: a pink blob with ears and a tail.
## Origin = feet, so scaling this node squashes the blob onto the ground.

@export var body_color: Color = Color("ff6fb5"):
	set(value):
		body_color = value
		queue_redraw()
@export var outline_color: Color = Color("7a2453"):
	set(value):
		outline_color = value
		queue_redraw()
@export var body_size: Vector2 = Vector2(12.0, 11.0):
	set(value):
		body_size = value
		queue_redraw()

## Direction the eyes look at (set by the player every frame).
var look_dir: Vector2 = Vector2.DOWN:
	set(value):
		if look_dir != value:
			look_dir = value
			queue_redraw()
## Walking wobble, roughly -0.1 .. 0.1.
var wobble: float = 0.0:
	set(value):
		if wobble != value:
			wobble = value
			queue_redraw()
## Lighter body while roll i-frames are active (handy for tuning).
var invulnerable: bool = false:
	set(value):
		if invulnerable != value:
			invulnerable = value
			queue_redraw()

var _flash: float = 0.0


## Flash white (hit feedback).
func flash(duration: float = 0.12) -> void:
	var tween: Tween = create_tween()
	tween.tween_method(_set_flash, 1.0, 0.0, duration)


func _set_flash(value: float) -> void:
	_flash = value
	queue_redraw()


func _draw() -> void:
	var size: Vector2 = Vector2(body_size.x * (1.0 - wobble * 0.5), body_size.y * (1.0 + wobble))
	var radii: Vector2 = size * 0.5
	var center: Vector2 = Vector2(0.0, -radii.y)

	var body: Color = body_color.lerp(Color.WHITE, 0.3) if invulnerable else body_color
	var outline: Color = outline_color
	if _flash > 0.0:
		body = body.lerp(Color.WHITE, _flash)
		outline = outline.lerp(Color.WHITE, _flash)

	# Tail, on the side opposite to where we look.
	var tail_side: float = -signf(look_dir.x) if absf(look_dir.x) > 0.1 else 1.0
	var tail := PackedVector2Array([
		center + Vector2(tail_side * (radii.x - 1.0), 2.0),
		center + Vector2(tail_side * (radii.x + 3.0), 1.0),
		center + Vector2(tail_side * (radii.x + 4.0), -3.0),
		center + Vector2(tail_side * (radii.x + 2.0), -6.0),
	])
	draw_polyline(tail, outline, 1.0)

	# Ears.
	for side: float in [-1.0, 1.0]:
		var ear: Vector2 = center + Vector2(side * radii.x * 0.55, -radii.y + 0.5)
		draw_colored_polygon(DrawUtil.ellipse(ear, Vector2(2.0, 2.5), 8), outline)

	# Body with a 1 px outline.
	draw_colored_polygon(DrawUtil.ellipse(center, radii + Vector2.ONE), outline)
	draw_colored_polygon(DrawUtil.ellipse(center, radii), body)

	# Eyes (hidden when walking away from the camera).
	if look_dir.y > -0.6:
		var shift: Vector2 = Vector2(roundf(look_dir.x * 2.0), roundf(maxf(look_dir.y, 0.0)))
		for side: float in [-1.0, 1.0]:
			var eye: Vector2 = center + Vector2(side * 2.5 - 1.0, -2.0) + shift
			draw_rect(Rect2(eye, Vector2(2.0, 3.0)), Color.WHITE)
			var pupil: Vector2 = eye + Vector2(0.5 + look_dir.x * 0.5, 1.0 + look_dir.y * 0.5)
			draw_rect(Rect2(pupil.round(), Vector2(1.0, 2.0)), Color("1b1020"))
