class_name D2RoleCard
extends Button
## Menu design 2: a character card on the white board (a toggle button, so mouse, arrow keys and
## Enter all work). A light pink photo with the idle sprite, a tag, the name and the goal. The
## chosen card gets a thick deep-pink frame and a CHOSEN pill; the other one keeps a thin frame and
## stays fully readable.

const CARD_SIZE := Vector2(430.0, 360.0)
const PHOTO := Rect2(16.0, 16.0, 398.0, 216.0)
const SPRITE_SCALE: float = 3.3

var role: StringName = &""

var _visual: Node2D
var _photo: Control
var _stamp: Label
var _photo_texture: GradientTexture2D
var _card_box: StyleBoxFlat
var _chosen_box: StyleBoxFlat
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
	_photo_texture = D2Style.radial(Color("ffe3f0") if panther else Color("fff1e6"),
			Color("ffadd3") if panther else Color("f3cfb8"))
	_photo_texture.fill_to = Vector2(1.25, 0.45)
	_card_box = D2Style.box(Color.WHITE, 18, D2Style.PINK_SOFT, 3)
	_chosen_box = D2Style.box(Color.WHITE, 18, D2Style.PINK_INK, 7)
	_chosen_box.shadow_color = Color(D2Style.PINK_INK, 0.3)
	_chosen_box.shadow_size = 18
	_chosen_box.shadow_offset = Vector2(0.0, 8.0)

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

	var tag_label := D2Style.label(tag, D2Style.BLACK, 18, Color.WHITE, 1)
	var tag_box := D2Style.box(D2Style.PINK_INK if panther else Color("8a5a2e"), 8)
	tag_box.content_margin_left = 12.0
	tag_box.content_margin_right = 12.0
	tag_box.content_margin_top = 3.0
	tag_box.content_margin_bottom = 3.0
	tag_label.add_theme_stylebox_override("normal", tag_box)
	D2Style.place(tag_label, Vector2(28.0, 28.0))
	add_child(tag_label)

	var name_label := D2Style.label(title, D2Style.BLACK, 36, D2Style.PLUM)
	D2Style.place(name_label, Vector2(22.0, 242.0))
	add_child(name_label)
	var goal_label := D2Style.label(goal, D2Style.BOLD, 23, D2Style.PLUM_SOFT)
	goal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	D2Style.place(goal_label, Vector2(22.0, 292.0), Vector2(CARD_SIZE.x - 44.0, 0.0))
	add_child(goal_label)

	_stamp = D2Style.label("CHOSEN", D2Style.BLACK, 22, Color.WHITE, 1)
	var stamp_box := D2Style.box(D2Style.PINK_INK, 20)
	stamp_box.content_margin_left = 18.0
	stamp_box.content_margin_right = 18.0
	stamp_box.content_margin_top = 4.0
	stamp_box.content_margin_bottom = 4.0
	_stamp.add_theme_stylebox_override("normal", stamp_box)
	add_child(_stamp)
	var stamp_size: Vector2 = _stamp.get_combined_minimum_size()
	_stamp.size = stamp_size
	_stamp.position = Vector2(PHOTO.end.x - 12.0 - stamp_size.x, PHOTO.position.y + 12.0)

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
	draw_style_box(_chosen_box if button_pressed else _card_box, card)
	draw_texture_rect(_photo_texture, PHOTO, false)
	if has_focus() and not button_pressed:
		draw_style_box(D2Style.box(Color.TRANSPARENT, 22, D2Style.PLUM, 3), card.grow(6.0))


func _on_toggled(on: bool) -> void:
	_stamp.visible = on
	# Only the sprite is a little quieter on the other card; its text stays at full strength.
	_photo.modulate = Color.WHITE if on else Color(0.85, 0.82, 0.84)
	queue_redraw()
	_animate_scale()


func _on_focus_changed() -> void:
	queue_redraw()
	_animate_scale()


func _animate_scale() -> void:
	var target: float = 1.0
	if button_pressed:
		target = 1.02
	elif not disabled and (is_hovered() or has_focus()):
		target = 1.01
	if _scale_tween != null:
		_scale_tween.kill()
	_scale_tween = create_tween()
	_scale_tween.tween_property(self, "scale", Vector2(target, target), 0.12)
