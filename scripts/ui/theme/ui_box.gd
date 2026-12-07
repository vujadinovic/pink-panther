@tool
class_name UiBox
extends StyleBox
## The "Pink Caper" box: rounded, outlined, with a HARD (unblurred) offset shadow, the look of a
## 60s printed poster. StyleBoxFlat shadows are always blurred, so the shadow is a second flat box.
## `push` moves the box itself (a pressed button sinks onto its shadow). Saved inside the Theme
## (tools/build_ui_theme.gd), so the properties are exported.

@export var bg_color := Color.WHITE:
	set(value):
		bg_color = value
		_dirty()
@export var border_color := Color.BLACK:
	set(value):
		border_color = value
		_dirty()
@export var border_width: int = 4:
	set(value):
		border_width = value
		_dirty()
@export var corner_radius: int = 14:
	set(value):
		corner_radius = value
		_dirty()
@export var shadow_color := Color(0, 0, 0, 0):
	set(value):
		shadow_color = value
		_dirty()
@export var shadow_offset := Vector2(0.0, 6.0):
	set(value):
		shadow_offset = value
		_dirty()
@export var push := Vector2.ZERO:
	set(value):
		push = value
		_dirty()
## Grow the drawn box past the control (px; a focus ring sits outside the button).
@export var grow: float = 0.0:
	set(value):
		grow = value
		_dirty()
@export var draw_center: bool = true:
	set(value):
		draw_center = value
		_dirty()

var _face: StyleBoxFlat
var _shade: StyleBoxFlat


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if _face == null:
		_rebuild()
	var r := Rect2(rect.position + push, rect.size).grow(grow)
	if shadow_color.a > 0.0 and shadow_offset != Vector2.ZERO:
		_shade.draw(to_canvas_item, Rect2(r.position + shadow_offset, r.size))
	_face.draw(to_canvas_item, r)


func _get_draw_rect(rect: Rect2) -> Rect2:
	var r := Rect2(rect.position + push, rect.size).grow(grow)
	return r.merge(Rect2(r.position + shadow_offset, r.size)) if shadow_color.a > 0.0 else r


func _dirty() -> void:
	_face = null
	emit_changed()


func _rebuild() -> void:
	var radius: int = corner_radius
	_face = StyleBoxFlat.new()
	_face.bg_color = bg_color
	_face.draw_center = draw_center and bg_color.a > 0.0
	_face.border_color = border_color
	_face.set_border_width_all(border_width if border_color.a > 0.0 else 0)
	_face.set_corner_radius_all(radius)
	_face.anti_aliasing = true
	_shade = StyleBoxFlat.new()
	_shade.bg_color = shadow_color
	_shade.set_corner_radius_all(radius)
	_shade.anti_aliasing = true
