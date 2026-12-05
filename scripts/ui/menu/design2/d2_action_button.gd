class_name D2ActionButton
extends Button
## Menu design 2: one of the three big play buttons (Single Player, Host PvP, Join PvP). A title,
## a small typewriter line under it and a line icon on the left. primary = pink, else ink.

enum Icon { MONITOR, WIFI, ENTER }

const ICON_SIZE: float = 48.0

var _icon: Icon = Icon.MONITOR
var _icon_color := Color.WHITE
var _title: Label
var _sub: Label
var _tween: Tween


func setup(title: String, sub: String, icon_kind: Icon, primary: bool, icon_color: Color) -> void:
	_icon = icon_kind
	_icon_color = icon_color
	focus_mode = Control.FOCUS_ALL
	var bg: Color = D2Style.PINK if primary else D2Style.INK
	var lip: Color = Color("a3125c") if primary else Color("0a060b")
	var normal := _box(bg, lip, Color(D2Style.PINK_INK, 0.5) if primary else Color(0, 0, 0, 0.3))
	var hover := _box(bg.lightened(0.1), lip, normal.shadow_color)
	var pressed_box := _box(bg.darkened(0.12), lip, normal.shadow_color)
	pressed_box.border_width_bottom = 2
	var disabled_box := _box(Color("3a3046"), Color("2a2236"), Color(0, 0, 0, 0.2))
	var focus := D2Style.box(Color.TRANSPARENT, 14, Color("fff8f0"), 4)
	focus.set_expand_margin_all(6.0)
	add_theme_stylebox_override("normal", normal)
	add_theme_stylebox_override("hover", hover)
	add_theme_stylebox_override("pressed", pressed_box)
	add_theme_stylebox_override("hover_pressed", pressed_box)
	add_theme_stylebox_override("disabled", disabled_box)
	add_theme_stylebox_override("focus", focus)

	var fg: Color = Color.WHITE if primary else D2Style.CREAM
	_title = D2Style.label(title, D2Style.BLACK, 26, fg, 1)
	add_child(_title)
	_sub = D2Style.label(sub, D2Style.MONO, 17, Color(fg, 0.9 if primary else 0.7))
	add_child(_sub)
	mouse_entered.connect(_bump.bind(1.04))
	mouse_exited.connect(_bump.bind(1.0))
	focus_entered.connect(_bump.bind(1.04))
	focus_exited.connect(_bump.bind(1.0))
	_layout()


func _ready() -> void:
	_layout()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _title != null:
		_layout()


func _layout() -> void:
	pivot_offset = size * 0.5
	var top: float = (size.y - 60.0) * 0.5 - 2.0
	_title.position = Vector2(82.0, top)
	_sub.position = Vector2(83.0, top + 38.0)


func _process(_delta: float) -> void:
	if _title == null:
		return
	var alpha: float = 0.4 if disabled else 1.0
	if _title.modulate.a != alpha:
		_title.modulate.a = alpha
		_sub.modulate.a = alpha
		queue_redraw()


func _draw() -> void:
	var color: Color = _icon_color if not disabled else Color(D2Style.CREAM, 0.3)
	var origin := Vector2(20.0, (size.y - ICON_SIZE) * 0.5 - 2.0)
	var k: float = ICON_SIZE / 24.0
	var w: float = 2.2 * k
	match _icon:
		Icon.MONITOR:
			_rounded_rect(origin + Vector2(3.0, 4.0) * k, Vector2(18.0, 12.0) * k, 1.5 * k, color, w)
			draw_line(origin + Vector2(8.0, 20.0) * k, origin + Vector2(16.0, 20.0) * k, color, w, true)
			draw_line(origin + Vector2(12.0, 16.0) * k, origin + Vector2(12.0, 20.0) * k, color, w, true)
		Icon.WIFI:
			var center: Vector2 = origin + Vector2(12.0, 19.5) * k
			for r: float in [5.0, 9.5, 14.0]:
				draw_arc(center + Vector2(0.0, 2.0 * k), r * k, deg_to_rad(-135.0), deg_to_rad(-45.0), 16, color, w, true)
			draw_circle(center, 1.4 * k, color)
		Icon.ENTER:
			draw_polyline(PackedVector2Array([origin + Vector2(14.0, 4.0) * k, origin + Vector2(19.0, 4.0) * k,
					origin + Vector2(19.0, 20.0) * k, origin + Vector2(14.0, 20.0) * k]), color, w, true)
			draw_line(origin + Vector2(3.0, 12.0) * k, origin + Vector2(14.0, 12.0) * k, color, w, true)
			draw_polyline(PackedVector2Array([origin + Vector2(10.0, 8.0) * k, origin + Vector2(14.0, 12.0) * k,
					origin + Vector2(10.0, 16.0) * k]), color, w, true)


func _rounded_rect(at: Vector2, rect_size: Vector2, radius: float, color: Color, width: float) -> void:
	var box := D2Style.box(Color.TRANSPARENT, int(radius), color, int(round(width)))
	draw_style_box(box, Rect2(at, rect_size))


func _box(bg: Color, lip: Color, shadow: Color) -> StyleBoxFlat:
	var result := D2Style.box(bg, 10)
	result.border_color = lip
	result.border_width_bottom = 7
	result.shadow_color = shadow
	result.shadow_size = 16
	result.shadow_offset = Vector2(0.0, 10.0)
	return result


func _bump(target: float) -> void:
	if disabled and target > 1.0:
		return
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector2(target, target), 0.1)
