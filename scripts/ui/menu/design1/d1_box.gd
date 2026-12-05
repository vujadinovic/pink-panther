class_name D1Box
extends StyleBox
## Menu design 1: a square box with a border and a hard offset shadow (StyleBoxFlat shadows are
## always blurred). push moves the box itself (a pressed button sinks onto its shadow).

var bg := Color.WHITE
var border := Color.BLACK
var border_width: float = 4.0
var shadow := Color(0, 0, 0, 0)
var shadow_offset: Vector2 = D1Style.SHADOW
var push := Vector2.ZERO


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	var r := Rect2(rect.position + push, rect.size)
	if shadow.a > 0.0:
		RenderingServer.canvas_item_add_rect(to_canvas_item, Rect2(r.position + shadow_offset, r.size), shadow)
	if bg.a > 0.0:
		RenderingServer.canvas_item_add_rect(to_canvas_item, r, bg)
	if border_width > 0.0 and border.a > 0.0:
		var w: float = border_width
		RenderingServer.canvas_item_add_rect(to_canvas_item, Rect2(r.position, Vector2(r.size.x, w)), border)
		RenderingServer.canvas_item_add_rect(to_canvas_item, Rect2(r.position.x, r.end.y - w, r.size.x, w), border)
		RenderingServer.canvas_item_add_rect(to_canvas_item, Rect2(r.position.x, r.position.y + w, w, r.size.y - 2.0 * w), border)
		RenderingServer.canvas_item_add_rect(to_canvas_item, Rect2(r.end.x - w, r.position.y + w, w, r.size.y - 2.0 * w), border)
