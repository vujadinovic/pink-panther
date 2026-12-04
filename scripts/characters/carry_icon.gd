extends Node2D
## Small diamond over the Panther's head while he carries it. A child of the Panther,
## so the fog hides it together with him.

const GEM_COLOR := Color("7fe8ff")
const OUTLINE_COLOR := Color("1b1020")


func _ready() -> void:
	MatchState.diamond_holder_changed.connect(_update.unbind(1))
	_update()


func _update() -> void:
	visible = MatchState.diamond_holder == Roles.PANTHER


func _draw() -> void:
	# 20 x 18 px.
	var points := PackedVector2Array([
		Vector2(-6.0, -9.0), Vector2(6.0, -9.0), Vector2(10.0, -3.0), Vector2(0.0, 9.0), Vector2(-10.0, -3.0),
	])
	draw_colored_polygon(points, GEM_COLOR)
	var outline: PackedVector2Array = points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, OUTLINE_COLOR, 2.0)
