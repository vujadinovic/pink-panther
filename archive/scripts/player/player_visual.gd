@tool
class_name PlayerVisual
extends Node2D
## Placeholder art for the thief: a pink panther-ish blob with ears, a muzzle,
## a tail and little feet. Flat colors with an outline, one shade and one highlight.
## Origin = feet, so scaling this node squashes the blob onto the ground.

## Outline thickness (px).
const OUTLINE: float = 3.0

@export var body_color: Color = Color("ff6fb5"):
	set(value):
		body_color = value
		queue_redraw()
@export var outline_color: Color = Color("7a2453"):
	set(value):
		outline_color = value
		queue_redraw()
## Body width and height (px). 48 x 44 = three quarters of a tile.
@export var body_size: Vector2 = Vector2(48.0, 44.0):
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
	var shade: Color = body.darkened(0.22)
	var light: Color = body.lightened(0.35)
	var muzzle: Color = body.lightened(0.45)
	var facing_away: bool = look_dir.y < -0.6

	# Tail, on the side opposite to where we look: a thick outlined curve.
	var tail_side: float = -signf(look_dir.x) if absf(look_dir.x) > 0.1 else 1.0
	var tail := PackedVector2Array([
		center + Vector2(tail_side * (radii.x - 4.0), 8.0),
		center + Vector2(tail_side * (radii.x + 10.0), 6.0),
		center + Vector2(tail_side * (radii.x + 16.0), -6.0),
		center + Vector2(tail_side * (radii.x + 14.0), -18.0),
		center + Vector2(tail_side * (radii.x + 8.0), -24.0),
	])
	draw_polyline(tail, outline, 4.0 + OUTLINE * 2.0)
	draw_polyline(tail, shade, 4.0)
	draw_circle(tail[tail.size() - 1], 4.0, outline)

	# Ears: outline, body color, pink inside.
	for side: float in [-1.0, 1.0]:
		var ear: Vector2 = center + Vector2(side * radii.x * 0.55, -radii.y + 2.0)
		draw_colored_polygon(DrawUtil.ellipse(ear, Vector2(8.0, 10.0) + Vector2.ONE * OUTLINE, 12), outline)
		draw_colored_polygon(DrawUtil.ellipse(ear, Vector2(8.0, 10.0), 12), body)
		if not facing_away:
			draw_colored_polygon(DrawUtil.ellipse(ear + Vector2(0.0, 1.0), Vector2(4.0, 6.0), 10), muzzle)

	# Feet, peeking out under the body.
	for side: float in [-1.0, 1.0]:
		var foot := Vector2(side * radii.x * 0.45, -3.0)
		draw_colored_polygon(DrawUtil.ellipse(foot, Vector2(8.0, 4.0) + Vector2.ONE * OUTLINE, 10), outline)
		draw_colored_polygon(DrawUtil.ellipse(foot, Vector2(8.0, 4.0), 10), shade)

	# Body: outline, shaded base, then the lit upper part, then a highlight.
	draw_colored_polygon(DrawUtil.ellipse(center, radii + Vector2.ONE * OUTLINE, 24), outline)
	draw_colored_polygon(DrawUtil.ellipse(center, radii, 24), shade)
	draw_colored_polygon(DrawUtil.ellipse(center - Vector2(0.0, radii.y * 0.12), radii * Vector2(0.94, 0.86), 24), body)
	draw_colored_polygon(DrawUtil.ellipse(center + Vector2(-radii.x * 0.42, -radii.y * 0.5), Vector2(6.0, 3.5), 10), light)
	draw_rect(Rect2(center + Vector2(-radii.x * 0.42 - 6.0, -radii.y * 0.5 - 1.0), Vector2(3.0, 2.0)), Color.WHITE)

	if facing_away:
		# A darker stripe down the back instead of a face.
		draw_line(center + Vector2(0.0, -radii.y * 0.7), center + Vector2(0.0, radii.y * 0.4), shade, 3.0)
		return

	# Face: everything shifts a little towards where we look.
	var shift: Vector2 = Vector2(roundf(look_dir.x * 2.0), roundf(maxf(look_dir.y, 0.0))) * 4.0
	# Muzzle and nose.
	var snout: Vector2 = center + Vector2(0.0, 5.0) + shift
	draw_colored_polygon(DrawUtil.ellipse(snout, Vector2(10.0, 6.0), 14), muzzle)
	draw_colored_polygon(PackedVector2Array([
		snout + Vector2(-3.0, -4.0), snout + Vector2(3.0, -4.0), snout + Vector2(0.0, -1.0),
	]), outline)
	# Eyes: white, a pupil that looks where we go, and a glint.
	for side: float in [-1.0, 1.0]:
		var eye: Vector2 = center + Vector2(side * 9.0, -7.0) + shift
		draw_colored_polygon(DrawUtil.ellipse(eye, Vector2(5.0, 6.5), 12), outline)
		draw_colored_polygon(DrawUtil.ellipse(eye, Vector2(4.0, 5.5), 12), Color.WHITE)
		var pupil: Vector2 = eye + Vector2(look_dir.x * 1.5, 1.0 + look_dir.y * 1.5)
		draw_colored_polygon(DrawUtil.ellipse(pupil.round(), Vector2(2.5, 3.5), 10), Color("1b1020"))
		draw_rect(Rect2(pupil.round() + Vector2(-1.0, -3.0), Vector2(2.0, 2.0)), Color.WHITE)
