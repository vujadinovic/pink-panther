class_name MenuBackdrop
extends Control
## Main menu background: a night-blue room with two pink spotlights and, along the bottom, a
## strip of floor where the Pink Panther runs past with Clouseau chasing him. The Panther leaves
## pink paw prints that fade away. Loops forever, every pass in the other direction.

const DARK := Color("1b1020")
const PINK := Color("ff4fa8")
## Top of the floor strip (px from the top of the 1080 px screen).
const FLOOR_TOP: float = 985.0
const TILE: float = 64.0
## Running speeds (px/s): the real game speeds.
const PANTHER_SPEED: float = 380.0
## How far behind the Panther Clouseau runs (px).
const CHASE_GAP: float = 300.0
## Pause between passes (s).
const PASS_PAUSE: float = 1.5
## A paw print every this many px, and how long it takes to fade (s).
const PRINT_STEP: float = 64.0
const PRINT_LIFETIME: float = 3.5

var _panther: Node2D
var _clouseau: Node2D
var _dir: float = 1.0
var _run_x: float = 0.0
var _pause: float = 0.0
var _since_print: float = 0.0
var _left_foot: bool = false
## Each print: { "pos": Vector2, "age": float, "dir": float }
var _prints: Array[Dictionary] = []
var _clock: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panther = PantherVisual.new()
	_clouseau = ClouseauVisual.new()
	for visual: Node2D in [_panther, _clouseau]:
		visual.set("sprite_scale", 1.4)
		visual.set("move_speed", PANTHER_SPEED)
		add_child(visual)
	_start_pass(1.0)


func _process(delta: float) -> void:
	_clock += delta
	for p: Dictionary in _prints:
		p["age"] = float(p["age"]) + delta
	_prints = _prints.filter(func(p: Dictionary) -> bool: return float(p["age"]) < PRINT_LIFETIME)
	if _pause > 0.0:
		_pause -= delta
		if _pause <= 0.0:
			_start_pass(-_dir)
	else:
		_run_x += PANTHER_SPEED * delta
		_since_print += PANTHER_SPEED * delta
		if _since_print >= PRINT_STEP:
			_since_print = 0.0
			_left_foot = not _left_foot
			_prints.append({"pos": _panther.position + Vector2(0.0, -6.0 if _left_foot else 8.0), "age": 0.0, "dir": _dir})
		_place_runners()
		if _run_x > size.x + CHASE_GAP + 400.0:
			_pause = PASS_PAUSE
	queue_redraw()


func _start_pass(dir: float) -> void:
	_dir = dir
	_run_x = -200.0
	for visual: Node2D in [_panther, _clouseau]:
		visual.set("look_dir", Vector2(dir, 0.0))
	_place_runners()


func _place_runners() -> void:
	var y: float = FLOOR_TOP + 62.0
	var panther_x: float = _run_x
	var clouseau_x: float = _run_x - CHASE_GAP
	if _dir < 0.0:
		panther_x = size.x - panther_x
		clouseau_x = size.x - clouseau_x
	_panther.position = Vector2(panther_x, y)
	_clouseau.position = Vector2(clouseau_x, y)


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	# Night gradient, lighter in the middle.
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([Color("120d22"), Color("120d22"), Color("1d1430"), Color("1d1430")]))
	# Two sweeping pink spotlights from the top corners.
	_draw_spotlight(Vector2(w * 0.08, -40.0), 0.42 + sin(_clock * 0.5) * 0.08)
	_draw_spotlight(Vector2(w * 0.92, -40.0), PI - 0.42 - sin(_clock * 0.5 + 1.3) * 0.08)
	# Floor strip: the game's dark checker tiles under a brick wall edge.
	var rows: int = ceili((h - FLOOR_TOP) / TILE)
	for row in rows:
		for col in ceili(w / TILE):
			var c: Color = Color("2a2540") if (row + col) % 2 == 0 else Color("25213a")
			draw_rect(Rect2(col * TILE, FLOOR_TOP + row * TILE, TILE, TILE), c)
	draw_rect(Rect2(0.0, FLOOR_TOP - 14.0, w, 14.0), Color("5b4a8a"))
	draw_rect(Rect2(0.0, FLOOR_TOP - 22.0, w, 8.0), Color("2c2142"))
	for p: Dictionary in _prints:
		var alpha: float = 1.0 - float(p["age"]) / PRINT_LIFETIME
		_draw_paw(p["pos"] as Vector2, float(p["dir"]), alpha)


func _draw_spotlight(origin: Vector2, angle: float) -> void:
	var length: float = 1500.0
	var spread: float = 0.13
	var a: Vector2 = origin + Vector2.from_angle(angle - spread) * length
	var b: Vector2 = origin + Vector2.from_angle(angle + spread) * length
	# draw_primitive: no triangulation, so a long thin triangle always draws.
	draw_primitive(PackedVector2Array([origin, a, b]),
		PackedColorArray([Color(PINK, 0.16), Color(PINK, 0.0), Color(PINK, 0.0)]), PackedVector2Array())


## A small pink paw: one pad and three toes, pointing in the running direction.
func _draw_paw(pos: Vector2, dir: float, alpha: float) -> void:
	var color := Color(PINK, 0.55 * alpha)
	draw_set_transform(pos, 0.0, Vector2(1.0, 0.6))
	draw_circle(Vector2.ZERO, 7.0, color)
	for i in 3:
		var toe: Vector2 = Vector2(dir * 10.0, 0.0).rotated(deg_to_rad(-40.0 + 40.0 * i))
		draw_circle(toe, 3.2, color)
	draw_set_transform(Vector2.ZERO)
