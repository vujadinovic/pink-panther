extends PanelContainer
## Design 3 widget: one player's slot in the lobby: the character's sprite (or a dashed empty circle),
## a tag ("YOU" / "RIVAL"), the name and the character. An empty slot shows "Waiting for your rival"
## with animated dots (static "…" with reduce motion). No class_name: preload this script.

const SPRITE_SCALE: float = 2.0
const STAGE_SIZE: float = 144.0
const DOT_PERIOD: float = 0.45

var _stage: Control
var _visual: Node2D
var _tag: Label
var _name: Label
var _role: Label
var _waiting_text: String = ""
var _time: float = 0.0


func _init() -> void:
	theme_type_variation = UiTheme.CARD_PANEL
	custom_minimum_size = Vector2(620.0, 0.0)
	var row := HBoxContainer.new()
	add_child(row)
	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.custom_minimum_size = Vector2(STAGE_SIZE, STAGE_SIZE)
	_stage.draw.connect(_draw_stage)
	_stage.resized.connect(_place_sprite)
	row.add_child(_stage)
	var column := VBoxContainer.new()
	column.theme_type_variation = UiTheme.TIGHT_BOX
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(column)
	_tag = UiTheme.label("", UiTheme.TAG_LABEL)
	column.add_child(_tag)
	_name = UiTheme.label("", UiTheme.HEADING_LABEL)
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_name)
	_role = UiTheme.label("", UiTheme.MUTED_LABEL)
	_role.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_role)
	set_process(false)


## A player is here. role = the character he plays (&"" = not known yet).
func set_player(tag: String, player_name: String, role: StringName) -> void:
	_waiting_text = ""
	set_process(false)
	_tag.text = tag
	_name.theme_type_variation = UiTheme.HEADING_LABEL
	_name.text = player_name
	_role.text = Roles.display_name(role) if role != &"" else "Character comes from the host"
	_set_sprite(role)
	if role != &"":
		_name.add_theme_color_override("font_color", UiPalette.role_text_color(role))
	else:
		_name.remove_theme_color_override("font_color")


## Nobody here yet. will_play = the character that player will get (&"" = unknown).
func set_waiting(tag: String, text: String, will_play: StringName) -> void:
	_waiting_text = text
	_time = 0.0
	_tag.text = tag
	_name.remove_theme_color_override("font_color")
	_name.theme_type_variation = UiTheme.MUTED_LABEL
	_role.text = ("Will play " + Roles.display_name(will_play)) if will_play != &"" else ""
	_set_sprite(&"")
	_update_dots()
	set_process(not UiMotion.reduced())


func _process(delta: float) -> void:
	_time += delta
	_update_dots()


func _update_dots() -> void:
	if _waiting_text == "":
		return
	if UiMotion.reduced():
		_name.text = _waiting_text + "…"
		return
	_name.text = _waiting_text + ".".repeat(1 + int(_time / DOT_PERIOD) % 3)


func _set_sprite(role: StringName) -> void:
	if _visual != null:
		_visual.queue_free()
		_visual = null
	if role == Roles.PANTHER:
		_visual = PantherVisual.new()
	elif role == Roles.CLOUSEAU:
		_visual = ClouseauVisual.new()
	if _visual != null:
		_visual.set("sprite_scale", SPRITE_SCALE)
		_visual.set("look_dir", Vector2.DOWN)
		_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_stage.add_child(_visual)
		_place_sprite()
	_stage.queue_redraw()


func _place_sprite() -> void:
	if _visual != null:
		_visual.position = Vector2(_stage.size.x * 0.5, _stage.size.y - float(UiPalette.XS))


## The empty slot: a dashed circle.
func _draw_stage() -> void:
	if _visual != null:
		return
	var center: Vector2 = _stage.size * 0.5
	var radius: float = STAGE_SIZE * 0.5 - float(UiPalette.S)
	var count: int = 12
	for i in count:
		var from: float = TAU * float(i) / float(count)
		_stage.draw_arc(center, radius, from, from + TAU / float(count) * 0.55, 6, UiPalette.INK_SOFT, 4.0, true)
