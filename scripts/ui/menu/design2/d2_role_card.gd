class_name D2RoleCard
extends Button
## Menu design 2: a character photo clipped into the case file (a toggle button, so mouse, arrow
## keys and Enter all work). Paper frame, a dark "mugshot" photo with the idle sprite, a tag, the
## name and the goal. The chosen card gets a pink frame and a CHOSEN stamp; the other one is dimmed.

const CARD_SIZE := Vector2(430.0, 350.0)
const PHOTO := Rect2(18.0, 18.0, 394.0, 220.0)
const SPRITE_SCALE: float = 3.3

var role: StringName = &""

var _visual: Node2D
var _photo: Control
var _stamp: Label
var _photo_texture: GradientTexture2D
var _paper_box: StyleBoxFlat
var _glow_box: StyleBoxFlat
var _scale_tween: Tween


## tag: small label on the photo ("THE THIEF"); title: the big name; goal: one line under it.
func setup(card_role: StringName, tag: String, title: String, goal: String) -> void:
	role = card_role
	toggle_mode = true
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = CARD_SIZE
	size = CARD_SIZE
	pivot_offset = CARD_SIZE * 0.5
	for key: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(key, StyleBoxEmpty.new())

	var panther: bool = role == Roles.PANTHER
	_photo_texture = D2Style.radial(Color("5a2148") if panther else Color("4a3e2c"),
			Color("2a0f22") if panther else Color("1d1810"))
	_photo_texture.fill_to = Vector2(1.25, 0.45)
	_paper_box = D2Style.box(Color("fffaf0"), 2)
	_paper_box.shadow_color = Color(0.24, 0.16, 0.08, 0.35)
	_paper_box.shadow_size = 14
	_paper_box.shadow_offset = Vector2(0.0, 10.0)
	_glow_box = D2Style.box(Color.TRANSPARENT, 4, D2Style.PINK, 6)
	_glow_box.set_expand_margin_all(12.0)
	_glow_box.shadow_color = Color(D2Style.PINK_INK, 0.45)
	_glow_box.shadow_size = 26
	_glow_box.shadow_offset = Vector2(0.0, 8.0)

	# The photo clips the big sprite.
	_photo = Control.new()
	_photo.clip_contents = true
	_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	D2Style.place(_photo, PHOTO.position, PHOTO.size)
	add_child(_photo)
	if panther:
		_visual = PantherVisual.new()
	else:
		_visual = ClouseauVisual.new()
	_visual.set("sprite_scale", SPRITE_SCALE)
	_visual.position = Vector2(PHOTO.size.x * 0.5, PHOTO.size.y - 6.0)
	_photo.add_child(_visual)

	var tag_label := D2Style.label(tag, D2Style.MONO_BOLD, 17, Color.WHITE, 3)
	var tag_box := D2Style.box(D2Style.PINK_INK if panther else Color("6e5a3c"), 0)
	tag_box.content_margin_left = 10.0
	tag_box.content_margin_right = 10.0
	tag_box.content_margin_top = 2.0
	tag_box.content_margin_bottom = 2.0
	tag_label.add_theme_stylebox_override("normal", tag_box)
	D2Style.place(tag_label, Vector2(28.0, 28.0))
	add_child(tag_label)

	var name_label := D2Style.label(title, D2Style.BLACK, 34,
			D2Style.PINK_INK if panther else Color("8f7650"), 1)
	D2Style.place(name_label, Vector2(18.0, 250.0))
	add_child(name_label)
	var goal_label := D2Style.label(goal, D2Style.SERIF_ITALIC, 21, Color("5a4a40"))
	D2Style.place(goal_label, Vector2(19.0, 298.0))
	add_child(goal_label)

	_stamp = D2Style.label("CHOSEN", D2Style.BLACK, 26, D2Style.PINK_INK, 3)
	var stamp_box := D2Style.box(Color(1.0, 0.98, 0.94, 0.88), 8, D2Style.PINK_INK, 6)
	stamp_box.content_margin_left = 18.0
	stamp_box.content_margin_right = 18.0
	stamp_box.content_margin_top = 4.0
	stamp_box.content_margin_bottom = 4.0
	_stamp.add_theme_stylebox_override("normal", stamp_box)
	add_child(_stamp)
	var stamp_size: Vector2 = _stamp.get_combined_minimum_size()
	_stamp.size = stamp_size
	_stamp.pivot_offset = stamp_size * 0.5
	_stamp.position = Vector2(CARD_SIZE.x - 6.0 - stamp_size.x, 328.0)
	_stamp.rotation_degrees = -8.0
	_stamp.z_index = 2  # over the other card

	toggled.connect(_on_toggled)
	mouse_entered.connect(_animate_scale)
	mouse_exited.connect(_animate_scale)
	focus_entered.connect(_on_focus_changed)
	focus_exited.connect(_on_focus_changed)
	_on_toggled(button_pressed)


func _process(_delta: float) -> void:
	if _visual == null:
		return
	# The chosen character faces you; the other one looks away a little.
	var away := Vector2(1.0, 1.0) if role == Roles.PANTHER else Vector2(-1.0, 1.0)
	_visual.set("look_dir", Vector2.DOWN if button_pressed else away)


func _draw() -> void:
	var card := Rect2(Vector2.ZERO, CARD_SIZE)
	if button_pressed:
		draw_style_box(_glow_box, card)
	draw_style_box(_paper_box, card)
	draw_texture_rect(_photo_texture, PHOTO, false)
	# Mugshot height lines.
	var y: float = PHOTO.position.y + 34.0
	while y < PHOTO.end.y:
		draw_rect(Rect2(PHOTO.position.x, y, PHOTO.size.x, 2.0), Color(1, 1, 1, 0.07))
		y += 36.0
	if has_focus() and not button_pressed:
		draw_rect(card.grow(6.0), Color(D2Style.INK, 0.7), false, 3.0)


func _on_toggled(on: bool) -> void:
	_stamp.visible = on
	modulate = Color.WHITE if on else Color(0.86, 0.84, 0.8)
	_photo.modulate = Color.WHITE if on else Color(0.62, 0.6, 0.58)
	queue_redraw()
	_animate_scale()


func _on_focus_changed() -> void:
	queue_redraw()
	_animate_scale()


func _animate_scale() -> void:
	var target: float = 1.0
	if button_pressed:
		target = 1.03
	elif not disabled and (is_hovered() or has_focus()):
		target = 1.015
	if _scale_tween != null:
		_scale_tween.kill()
	_scale_tween = create_tween()
	_scale_tween.tween_property(self, "scale", Vector2(target, target), 0.12)
