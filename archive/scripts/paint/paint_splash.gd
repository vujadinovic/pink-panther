class_name PaintSplash
extends Node2D
## One-shot pink paint splash (area A): blobs that fly out and drop, a few
## drips. Used for painting a wall or a lens and for a landing paint ball.
## Frees itself. Spawn with PaintSplash.spawn().

const PINK := Color("ff6fb5")

## Effect length (s).
var duration: float = 0.45
## How far the blobs fly (px).
var spread: float = 56.0
var color: Color = PINK

var _time: float = 0.0
var _blobs: Array[Vector3] = []


## Spawn a splash at a global position, as a child of `parent`.
static func spawn(parent: Node, at: Vector2, size: float = 56.0, splash_color: Color = PINK) -> PaintSplash:
	var splash := PaintSplash.new()
	splash.spread = size
	splash.color = splash_color
	splash.z_index = 15
	parent.add_child(splash)
	splash.global_position = at
	return splash


func _ready() -> void:
	# x, y = direction * speed factor, z = blob radius.
	for i in 10:
		var angle: float = TAU * float(i) / 10.0 + randf_range(-0.3, 0.3)
		var reach: float = randf_range(0.5, 1.0)
		_blobs.append(Vector3(cos(angle) * reach, sin(angle) * reach * 0.7, randf_range(4.0, 9.0)))


func _process(delta: float) -> void:
	_time += delta
	if _time >= duration:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t: float = _time / duration
	var out: float = 1.0 - pow(1.0 - t, 3.0)
	var fade: float = 1.0 - t * t
	draw_circle(Vector2.ZERO, spread * 0.35 * (1.0 - t), Color(color.lightened(0.3), 0.7 * fade))
	for blob: Vector3 in _blobs:
		# Flies out, then falls a little (gravity on the 3/4 view).
		var pos := Vector2(blob.x, blob.y) * spread * out + Vector2(0.0, 18.0 * t * t)
		draw_circle(pos, blob.z * (1.0 - 0.4 * t), Color(color, fade))
		draw_circle(pos + Vector2(-1.5, -1.5), blob.z * 0.35, Color(1.0, 1.0, 1.0, 0.5 * fade))
