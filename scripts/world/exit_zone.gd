@tool
class_name ExitZone
extends Area2D
## One exit candidate: a mat lying flat on the floor. Origin = BOTTOM-LEFT corner.
## What it looks like depends on the exit mode and on who is watching (LocalView).

## Tile size in px (1 tile = 64 px).
const TILE: int = 64
const UNKNOWN_COLOR := Color("8a8a96")
const EXIT_COLOR := Color("3fbf6a")

## Id of this exit (0..N-1). Exit 0 is the one in the Panther spawn room.
@export var exit_id: int = 0
## Size in tiles (width, height).
@export var size_tiles: Vector2i = Vector2i(2, 2):
	set(value):
		size_tiles = value
		_update_shape()
		queue_redraw()

var _clock: float = 0.0
var _pulsing: bool = false

@onready var _shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	_shape.shape = RectangleShape2D.new()
	_update_shape()
	if Engine.is_editor_hint():
		return
	LocalView.view_role_changed.connect(_on_state_changed.unbind(1))
	MatchState.active_exit_changed.connect(_on_state_changed.unbind(1))
	MatchState.phase_changed.connect(_on_state_changed.unbind(1))
	MatchState.diamond_holder_changed.connect(_on_state_changed.unbind(1))


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or not MatchState.is_playing():
		return
	for body: Node2D in get_overlapping_bodies():
		if body.is_in_group(Roles.PANTHER):
			MatchState.report_exit_touched(Roles.PANTHER, exit_id)
			return


func _process(delta: float) -> void:
	if _pulsing:
		_clock += delta
		queue_redraw()


## The mat rect in local coordinates.
func get_rect() -> Rect2:
	var size: Vector2 = Vector2(size_tiles * TILE)
	return Rect2(Vector2(0.0, -size.y), size)


func _update_shape() -> void:
	if not is_node_ready():
		return
	var rectangle := _shape.shape as RectangleShape2D
	if rectangle == null:
		return
	rectangle.size = get_rect().size
	_shape.position = get_rect().get_center()


func _on_state_changed() -> void:
	_pulsing = false
	queue_redraw()


func _draw() -> void:
	var rect: Rect2 = get_rect().grow(-4.0)
	if Engine.is_editor_hint():
		_draw_unknown(rect)
		return
	if int(MatchState.settings["exit_mode"]) == MatchTypes.ExitMode.FIXED:
		if exit_id != int(MatchState.settings["fixed_exit_id"]):
			return
		_pulsing = MatchState.diamond_holder != &""
		_draw_exit(rect, _pulsing, false)
	elif MatchState.get_active_exit_for(LocalView.view_role) == exit_id:
		_pulsing = true
		_draw_exit(rect, true, true)
	else:
		_draw_unknown(rect)


## Green "EXIT" mat; `active` makes it bright and pulsing.
func _draw_exit(rect: Rect2, active: bool, arrow: bool) -> void:
	var pulse: float = 0.5 + 0.5 * sin(_clock * 6.0) if active else 0.0
	var color: Color = EXIT_COLOR.lightened(0.35 * pulse)
	draw_rect(rect, Color(color, 0.45 + 0.35 * pulse if active else 0.3))
	draw_rect(rect, color, false, 4.0)
	_draw_text(rect, "EXIT", 34, Color.WHITE)
	if arrow:
		var tip := Vector2(rect.get_center().x, rect.position.y + 10.0)
		draw_colored_polygon(PackedVector2Array([
			tip, tip + Vector2(16.0, 20.0), tip + Vector2(-16.0, 20.0),
		]), Color.WHITE)


## Neutral grey hatch with a "?": the viewer cannot tell whether this exit is real.
func _draw_unknown(rect: Rect2) -> void:
	draw_rect(rect, Color(UNKNOWN_COLOR, 0.22))
	var step: float = 24.0
	var offset: float = step
	while offset < rect.size.x + rect.size.y:
		var from := Vector2(minf(offset, rect.size.x), maxf(offset - rect.size.x, 0.0))
		var to := Vector2(maxf(offset - rect.size.y, 0.0), minf(offset, rect.size.y))
		draw_line(rect.position + from, rect.position + to, Color(UNKNOWN_COLOR, 0.5), 4.0)
		offset += step
	draw_rect(rect, UNKNOWN_COLOR, false, 3.0)
	_draw_text(rect, "?", 48, Color.WHITE)


func _draw_text(rect: Rect2, text: String, font_size: int, color: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	var origin := Vector2(rect.position.x, rect.get_center().y + font_size * 0.35)
	draw_string_outline(font, origin, text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, 8, Color("1b1020"))
	draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, color)
