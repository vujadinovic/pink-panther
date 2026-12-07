class_name D3HomeScreen
extends D3Screen
## Design 3 menu: the HOME screen (docs/design/ui-concept.md, direction B). The logo and the tagline on
## top, three big buttons in the middle (PLAY ON THIS PC is the one pink button), the Panther and
## the Inspector standing on small plinths on either side, and a quiet bottom row: the player's
## name (opens Settings), SETTINGS and QUIT.
## on_enter(data): data["notice"] shows a line above the buttons ("The host left.").

## Sprite scale of the two characters (the source frames are 64 px) and the size of their spot.
const SPRITE_SCALE: float = 4.5
const STAGE_SIZE := Vector2(360.0, 420.0)
const BUTTON_WIDTH: float = 560.0
## Where the feet stand in the spot (0 = top, 1 = bottom) and the plinth's size (px, 1920x1080 canvas).
const FEET_LEVEL: float = 0.82
const PLINTH_RADIUS := Vector2(140.0, 36.0)
const PLINTH_HEIGHT: float = 30.0


## A character's spot: a flat plinth with a hard shadow, drawn under the sprite.
class _Stage extends Control:
	var top_color: Color = UiPalette.PAPER
	var side_color: Color = UiPalette.PINK_SOFT
	var visual: Node2D

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = STAGE_SIZE
		resized.connect(_on_resized)

	func _feet() -> Vector2:
		return Vector2(size.x * 0.5, size.y * FEET_LEVEL)

	func _on_resized() -> void:
		if visual != null:
			visual.position = _feet()
		queue_redraw()

	func _ellipse(center: Vector2) -> PackedVector2Array:
		var points := PackedVector2Array()
		for i in 48:
			var a: float = TAU * float(i) / 48.0
			points.append(center + Vector2(cos(a) * PLINTH_RADIUS.x, sin(a) * PLINTH_RADIUS.y))
		return points

	func _draw() -> void:
		# The feet stand a little above the top face's center so the plinth reads as under him.
		var top_center: Vector2 = _feet() - Vector2(0.0, PLINTH_RADIUS.y * 0.25)
		var base_center: Vector2 = top_center + Vector2(0.0, PLINTH_HEIGHT)
		var width: float = float(UiPalette.OUTLINE)
		# The hard drop shadow (INK, no blur), then the side, then the top face.
		draw_colored_polygon(_ellipse(base_center + Vector2(14.0, 12.0)), Color(UiPalette.INK, 0.30))
		draw_colored_polygon(_ellipse(base_center), side_color)
		draw_rect(Rect2(base_center.x - PLINTH_RADIUS.x, top_center.y, PLINTH_RADIUS.x * 2.0, PLINTH_HEIGHT), side_color)
		draw_colored_polygon(_ellipse(top_center), top_color)
		# The outline: the lower half of the base, the two sides, the whole top face.
		var base_ring: PackedVector2Array = _ellipse(base_center)
		var lower := PackedVector2Array()
		for i in 25:
			lower.append(base_ring[i % 48])
		draw_polyline(lower, UiPalette.INK, width, true)
		draw_line(top_center + Vector2(-PLINTH_RADIUS.x, 0.0), base_center + Vector2(-PLINTH_RADIUS.x, 0.0), UiPalette.INK, width)
		draw_line(top_center + Vector2(PLINTH_RADIUS.x, 0.0), base_center + Vector2(PLINTH_RADIUS.x, 0.0), UiPalette.INK, width)
		var ring: PackedVector2Array = _ellipse(top_center)
		ring.append(ring[0])
		draw_polyline(ring, UiPalette.INK, width, true)


var _logo: Label
var _tagline: Label
var _notice_panel: PanelContainer
var _notice_label: Label
var _play: Button
var _host: Button
var _join: Button
var _name_button: Button
var _settings_button: Button
var _quit_button: Button
var _left_column: Control
var _right_column: Control
var _bottom_row: Control
var _visuals: Array[Node2D] = []
var _intro_played: bool = false


func build() -> void:
	var margin := make_margin()
	var root := VBoxContainer.new()
	root.theme_type_variation = UiTheme.SECTION_BOX
	margin.add_child(root)

	# The middle: a character | logo, tagline, notice, buttons | a character.
	var middle := HBoxContainer.new()
	middle.theme_type_variation = UiTheme.WIDE_ROW
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(middle)

	_left_column = _make_character(&"panther", "THE THIEF", UiPalette.PINK_DEEP)
	middle.add_child(_left_column)

	var center := VBoxContainer.new()
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_child(center)

	_logo = UiTheme.label("PINK HEIST", UiTheme.LOGO_LABEL)
	_logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(_logo)
	_tagline = UiTheme.label("One thief. One inspector. One diamond.", UiTheme.SUBHEADING_LABEL)
	_tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(_tagline)

	_notice_panel = PanelContainer.new()
	_notice_panel.theme_type_variation = UiTheme.INSET_PANEL
	_notice_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_notice_panel.visible = false
	center.add_child(_notice_panel)
	_notice_label = UiTheme.label("", UiTheme.MUTED_LABEL)
	_notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice_label.custom_minimum_size.x = BUTTON_WIDTH
	_notice_panel.add_child(_notice_label)

	var buttons := VBoxContainer.new()
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	center.add_child(buttons)
	_play = _big_button("PLAY ON THIS PC", UiTheme.PRIMARY_BUTTON)
	_play.pressed.connect(func() -> void: menu.go_to(D3Menu.SETUP, {"mode": &"local"}))
	buttons.add_child(_play)
	_host = _big_button("HOST A LAN GAME")
	_host.pressed.connect(func() -> void: menu.go_to(D3Menu.SETUP, {"mode": &"host"}))
	buttons.add_child(_host)
	_join = _big_button("JOIN A LAN GAME")
	_join.pressed.connect(func() -> void: menu.open_join())
	buttons.add_child(_join)

	_right_column = _make_character(&"clouseau", "THE INSPECTOR", UiPalette.TRENCH_DEEP)
	middle.add_child(_right_column)

	# The bottom row: YOU: NAME ........ SETTINGS  QUIT.
	var bottom := HBoxContainer.new()
	_bottom_row = bottom
	root.add_child(bottom)
	_name_button = UiTheme.button("", UiTheme.GHOST_BUTTON)
	_name_button.pressed.connect(func() -> void: menu.go_to(D3Menu.SETTINGS))
	bottom.add_child(_name_button)
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(spacer)
	_settings_button = UiTheme.button("SETTINGS", UiTheme.GHOST_BUTTON)
	_settings_button.pressed.connect(func() -> void: menu.go_to(D3Menu.SETTINGS))
	bottom.add_child(_settings_button)
	_quit_button = UiTheme.button("QUIT", UiTheme.GHOST_BUTTON, &"back")
	_quit_button.pressed.connect(func() -> void: menu.quit_game())
	bottom.add_child(_quit_button)

	_set_focus_chain()
	_refresh_name()


func on_enter(data: Dictionary) -> void:
	_refresh_name()
	var notice: String = String(data.get("notice", ""))
	_notice_panel.visible = notice != ""
	_notice_label.text = notice
	_start_idle()
	if not _intro_played:
		_intro_played = true
		_play_intro()


func on_exit() -> void:
	_stop_idle()


func get_first_focus() -> Control:
	return _play


## Esc on HOME does nothing (there is no screen before it).
func handle_back() -> bool:
	return true


# --- Pieces ----------------------------------------------------------------------------------

func _big_button(text: String, variation: StringName = &"") -> Button:
	var b := UiTheme.button(text, variation)
	b.custom_minimum_size.x = BUTTON_WIDTH
	return b


## One character on a plinth with its name tag under it.
func _make_character(role: StringName, tag: String, tag_color: Color) -> Control:
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var stage := _Stage.new()
	stage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stage.side_color = UiPalette.PINK_SOFT if role == &"panther" else UiPalette.TRENCH_LIGHT
	var visual: Node2D
	if role == &"panther":
		visual = PantherVisual.new()
	else:
		visual = ClouseauVisual.new()
	visual.set("sprite_scale", SPRITE_SCALE)
	# They look down and towards the buttons in the middle.
	visual.set("look_dir", Vector2(1.0, 1.0).normalized() if role == &"panther" else Vector2(-1.0, 1.0).normalized())
	# The menu root is smooth (LINEAR); pixel art needs NEAREST.
	visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage.visual = visual
	stage.add_child(visual)
	column.add_child(stage)
	_visuals.append(visual)
	var label := UiTheme.label(tag, UiTheme.TAG_LABEL)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", tag_color)
	column.add_child(label)
	return column


func _refresh_name() -> void:
	_name_button.text = "YOU: " + PlayerProfile.get_display_name()


## Up / down walk the three big buttons, then the bottom row, and wrap around.
func _set_focus_chain() -> void:
	_link(_play, _host, &"vertical")
	_link(_host, _join, &"vertical")
	_link(_join, _settings_button, &"vertical")
	_name_button.focus_neighbor_top = _name_button.get_path_to(_join)
	_quit_button.focus_neighbor_top = _quit_button.get_path_to(_join)
	_play.focus_neighbor_top = _play.get_path_to(_settings_button)
	_name_button.focus_neighbor_bottom = _name_button.get_path_to(_play)
	_settings_button.focus_neighbor_bottom = _settings_button.get_path_to(_play)
	_quit_button.focus_neighbor_bottom = _quit_button.get_path_to(_play)
	_link(_name_button, _settings_button, &"horizontal")
	_link(_settings_button, _quit_button, &"horizontal")
	_name_button.focus_neighbor_left = _name_button.get_path_to(_quit_button)
	_quit_button.focus_neighbor_right = _quit_button.get_path_to(_name_button)
	# The big buttons do not move sideways.
	for b: Button in [_play, _host, _join]:
		b.focus_neighbor_left = b.get_path_to(b)
		b.focus_neighbor_right = b.get_path_to(b)


func _link(first: Control, second: Control, axis: StringName) -> void:
	if axis == &"vertical":
		first.focus_neighbor_bottom = first.get_path_to(second)
		second.focus_neighbor_top = second.get_path_to(first)
	else:
		first.focus_neighbor_right = first.get_path_to(second)
		second.focus_neighbor_left = second.get_path_to(first)


# --- Motion ----------------------------------------------------------------------------------

## The first time only: the logo pops in, the rest follows one after another.
func _play_intro() -> void:
	UiMotion.stagger([_logo, _tagline, _left_column, _right_column, _play, _host, _join, _bottom_row])
	UiMotion.enter(_logo, 0.0, true)
	if not UiMotion.reduced():
		get_tree().create_timer(UiPalette.T_PANEL).timeout.connect(func() -> void:
			if is_instance_valid(_logo) and is_visible_in_tree():
				UiMotion.pop(_logo, 1.05))


## A slow breath for both characters (their own idle frames play as well). None with reduce motion.
func _start_idle() -> void:
	var period: float = 3.2
	for visual: Node2D in _visuals:
		visual.set("idle_fps", 0.0 if UiMotion.reduced() else 2.5)
		UiMotion.breathe(visual, 0.015, period)
		period += 0.7


func _stop_idle() -> void:
	for visual: Node2D in _visuals:
		UiMotion.tween(visual, &"idle").kill()
		visual.scale = Vector2.ONE
