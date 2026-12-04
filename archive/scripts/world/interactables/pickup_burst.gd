class_name PickupBurst
extends Node2D
## One-shot "you got it" effect (area A): a ring, flying sparkles and a rising
## label. Spawned by a pickup when it is taken; frees itself.

## Effect length (s).
const DURATION: float = 0.6
const FONT_SIZE: int = 32

var color: Color = Color.WHITE
var text: String = ""

var _time: float = 0.0


## Spawn a burst at `where` (a node about to be freed), in the same parent.
static func spawn(where: Node2D, burst_color: Color, label: String) -> void:
	var parent: Node = where.get_parent()
	if parent == null:
		return
	var burst := PickupBurst.new()
	burst.color = burst_color
	burst.text = label
	burst.z_index = 20
	parent.add_child(burst)
	burst.global_position = where.global_position + Vector2(0.0, -40.0)


func _process(delta: float) -> void:
	_time += delta
	if _time >= DURATION:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t: float = _time / DURATION
	var fade: float = 1.0 - t
	draw_arc(Vector2.ZERO, 16.0 + 52.0 * t, 0.0, TAU, 28, Color(color, 0.8 * fade), 6.0 * fade + 1.0)
	draw_circle(Vector2.ZERO, 22.0 * (1.0 - t * t), Color(1.0, 1.0, 1.0, 0.6 * fade))
	for i in 8:
		var ray: Vector2 = Vector2.from_angle(TAU * float(i) / 8.0 + 0.4)
		var size: float = 8.0 * fade
		draw_rect(Rect2(ray * (20.0 + 60.0 * t) - Vector2.ONE * size * 0.5, Vector2.ONE * size), Color(color.lightened(0.4), fade))
	if text != "":
		var font: Font = ThemeDB.fallback_font
		var at := Vector2(-40.0, -40.0 - 50.0 * t)
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, 80.0, FONT_SIZE, 8, Color(0, 0, 0, fade))
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, 80.0, FONT_SIZE, Color(color.lightened(0.5), fade))
