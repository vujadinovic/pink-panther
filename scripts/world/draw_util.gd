class_name DrawUtil
extends RefCounted
## Small static helpers for placeholder shape art. Shared by all areas:
## only add functions, do not change existing ones.


## Points of an ellipse, ready for CanvasItem.draw_colored_polygon().
static func ellipse(center: Vector2, radii: Vector2, segments: int = 16) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in segments:
		var angle: float = TAU * float(i) / float(segments)
		points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	return points
