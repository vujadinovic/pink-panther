@tool
class_name DiamondPickup
extends Node2D
## The diamond on its pedestal (owned by area A).
##
## Press E next to it: emits Events.diamond_stolen (GameState sets has_diamond),
## the diamond vanishes in a flash and the empty pedestal stays.
## Origin = base of the pedestal. The pedestal is solid (world layer).

## Seconds the flash / sparkle effect lasts after the theft.
@export_range(0.1, 2.0, 0.05, "suffix:s") var flash_duration: float = 0.6
@export var diamond_color: Color = Color("8ff4ff"):
	set(value):
		diamond_color = value
		queue_redraw()
@export var pedestal_color: Color = Color("b8a36a"):
	set(value):
		pedestal_color = value
		queue_redraw()

var is_taken: bool = false

var _player_near: bool = false
var _clock: float = 0.0
## Time since the theft; the effect is drawn while it is below flash_duration.
var _flash_time: float = 0.0

@onready var _interact_zone: Area2D = $InteractZone
@onready var _prompt_area: Area2D = $PromptArea
@onready var _overlay: Node2D = $Overlay


func _ready() -> void:
	_overlay.draw.connect(_draw_overlay)
	if Engine.is_editor_hint():
		return
	_prompt_area.body_entered.connect(_on_prompt_area_changed.bind(true))
	_prompt_area.body_exited.connect(_on_prompt_area_changed.bind(false))


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_clock += delta
	if is_taken:
		if _flash_time >= flash_duration:
			return
		_flash_time += delta
	queue_redraw()
	_overlay.queue_redraw()


## Called by the player (E) through the InteractZone child.
func interact(_player: Node) -> void:
	if is_taken or GameState.is_game_over:
		return
	is_taken = true
	_flash_time = 0.0
	_interact_zone.set_deferred("monitorable", false)
	Events.diamond_stolen.emit()


## True while the "E" prompt is on screen.
func is_prompt_visible() -> bool:
	return _player_near and not is_taken and not GameState.is_game_over


func _on_prompt_area_changed(body: Node2D, entered: bool) -> void:
	if body.is_in_group("player"):
		_player_near = entered


func _draw() -> void:
	var outline: Color = pedestal_color.darkened(0.7)
	# Pedestal: shadow, outline, front with a lit left edge, base, top plate.
	draw_colored_polygon(DrawUtil.ellipse(Vector2(0.0, 0.0), Vector2(36.0, 14.0), 18), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(-30.0, -50.0, 60.0, 50.0), outline)
	draw_rect(Rect2(-24.0, -36.0, 48.0, 36.0), pedestal_color.darkened(0.25))
	draw_rect(Rect2(-24.0, -36.0, 12.0, 36.0), pedestal_color.darkened(0.1))
	draw_rect(Rect2(16.0, -36.0, 8.0, 36.0), pedestal_color.darkened(0.4))
	draw_rect(Rect2(-12.0, -28.0, 24.0, 18.0), pedestal_color.darkened(0.35))
	draw_rect(Rect2(-28.0, -8.0, 56.0, 8.0), pedestal_color.darkened(0.45))
	draw_rect(Rect2(-28.0, -48.0, 56.0, 12.0), pedestal_color)
	draw_rect(Rect2(-28.0, -48.0, 56.0, 4.0), pedestal_color.lightened(0.35))
	# Red velvet cushion.
	draw_rect(Rect2(-16.0, -52.0, 32.0, 8.0), Color("8e2440"))
	draw_rect(Rect2(-16.0, -52.0, 32.0, 2.0), Color("c2456a"))


## Diamond, prompt and flash: drawn on the Overlay child (high z_index).
func _draw_overlay() -> void:
	if not is_taken:
		var bob: float = roundf(sin(_clock * 3.0) * 6.0)
		var c := Vector2(0.0, -72.0 + bob)
		var gem := PackedVector2Array([
			c + Vector2(-20.0, -4.0), c + Vector2(-10.0, -16.0), c + Vector2(10.0, -16.0),
			c + Vector2(20.0, -4.0), c + Vector2(0.0, 20.0),
		])
		var dark: Color = diamond_color.darkened(0.3)
		_overlay.draw_colored_polygon(DrawUtil.ellipse(c, Vector2(36.0, 36.0), 24), Color(diamond_color, 0.16))
		var rim := PackedVector2Array(gem)
		rim.append(gem[0])
		_overlay.draw_polyline(rim, diamond_color.darkened(0.6), 5.0)
		_overlay.draw_colored_polygon(gem, diamond_color)
		# Facets: a darker right side and a lighter crown.
		_overlay.draw_colored_polygon(PackedVector2Array([
			c + Vector2(4.0, -4.0), c + Vector2(20.0, -4.0), c + Vector2(0.0, 20.0),
		]), dark)
		_overlay.draw_colored_polygon(PackedVector2Array([
			c + Vector2(-10.0, -16.0), c + Vector2(10.0, -16.0), c + Vector2(6.0, -4.0), c + Vector2(-6.0, -4.0),
		]), diamond_color.lightened(0.35))
		_overlay.draw_line(c + Vector2(-20.0, -4.0), c + Vector2(20.0, -4.0), dark, 2.0)
		_overlay.draw_line(c + Vector2(-6.0, -4.0), c + Vector2(0.0, 20.0), dark, 2.0)
		_overlay.draw_rect(Rect2(c + Vector2(-8.0, -12.0), Vector2(6.0, 6.0)), Color.WHITE)
		if is_prompt_visible():
			_draw_prompt(Vector2(0.0, -136.0))
	elif _flash_time < flash_duration:
		var t: float = _flash_time / flash_duration
		var c := Vector2(0.0, -72.0)
		var fade: float = 1.0 - t
		_overlay.draw_colored_polygon(DrawUtil.ellipse(c, Vector2.ONE * (24.0 + 104.0 * t), 28),
			Color(1.0, 1.0, 1.0, 0.7 * fade * fade))
		for i in 8:
			var ray: Vector2 = Vector2.from_angle(TAU * float(i) / 8.0 + 0.3)
			var start: Vector2 = c + ray * (24.0 + 88.0 * t)
			_overlay.draw_line(start, start + ray * 28.0 * fade, Color(diamond_color, fade), 4.0)
			_overlay.draw_rect(Rect2(c + ray.rotated(0.4) * (16.0 + 136.0 * t), Vector2(8.0, 8.0)),
				Color(1.0, 1.0, 1.0, fade))


## A key cap with a pixel "E".
func _draw_prompt(center: Vector2) -> void:
	_overlay.draw_rect(Rect2(center + Vector2(-24.0, -24.0), Vector2(48.0, 48.0)), Color("1b1020"))
	_overlay.draw_rect(Rect2(center + Vector2(-20.0, -20.0), Vector2(40.0, 40.0)), Color("f4f1e8"))
	_overlay.draw_rect(Rect2(center + Vector2(-20.0, 14.0), Vector2(40.0, 6.0)), Color("c9c3b4"))
	var ink := Color("1b1020")
	_overlay.draw_rect(Rect2(center + Vector2(-8.0, -12.0), Vector2(4.0, 24.0)), ink)
	_overlay.draw_rect(Rect2(center + Vector2(-8.0, -12.0), Vector2(18.0, 4.0)), ink)
	_overlay.draw_rect(Rect2(center + Vector2(-8.0, -2.0), Vector2(14.0, 4.0)), ink)
	_overlay.draw_rect(Rect2(center + Vector2(-8.0, 8.0), Vector2(18.0, 4.0)), ink)
