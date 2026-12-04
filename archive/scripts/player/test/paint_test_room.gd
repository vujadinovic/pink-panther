extends Node2D
## TEST ONLY (area A): a small room to try paint and pickups without the other
## branches. Run it with F6 in the editor, or:
##   godot res://scenes/player/paint_test.tscn
## Keys: F paint (wall / camera), Q throw (mouse or facing), 1 = +1 detection,
## 2 = +3 paint, R = restart.
## Automatic check (exit code 0 = pass):
##   godot --headless --fixed-fps 60 res://scenes/player/paint_test.tscn -- autotest
## The tiles are painted from LAYOUT when the scene starts (the room looks empty
## in the editor).

const SOURCE_ID: int = 0
const LAYOUT: Array[String] = [
	"######################",
	"######################",
	"#....................#",
	"#....................#",
	"#....................#",
	"#....................#",
	"#.......####.........#",
	"#.......####.........#",
	"#....................#",
	"#....................#",
	"#....................#",
	"#....................#",
	"#....................#",
	"######################",
]

var _failures: int = 0
var _blended: int = 0
var _unblended: int = 0
var _noises: Array[Vector2] = []
var _puddles: Array[Vector2] = []

@onready var _floor: TileMapLayer = $Floor
@onready var _walls: WallsLayer = $World/Walls
@onready var _player: Player = $World/Player


func _ready() -> void:
	_paint_tiles()
	if OS.get_cmdline_user_args().has("autotest"):
		_autotest()


func _paint_tiles() -> void:
	for y in LAYOUT.size():
		for x in LAYOUT[y].length():
			var cell := Vector2i(x, y)
			if LAYOUT[y][x] == "#":
				_walls.set_cell(cell, SOURCE_ID, WallsLayer.WALL_TOP)
			else:
				_floor.set_cell(cell, SOURCE_ID, WallsLayer.FLOOR_A)
	_walls.retile()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_1:
		GameState.add_detections(1)
	elif key.physical_keycode == KEY_2:
		GameState.add_paint(3)


# --- Automatic check --------------------------------------------------------

func _autotest() -> void:
	_watchdog()
	Events.player_blended.connect(func() -> void: _blended += 1)
	Events.player_unblended.connect(func() -> void: _unblended += 1)
	Events.noise_made.connect(func(at: Vector2, _radius: float) -> void: _noises.append(at))
	Events.puddle_created.connect(func(at: Vector2) -> void: _puddles.append(at))
	var failed: Array[int] = [0]
	_player.paint_failed.connect(func() -> void: failed[0] += 1)
	await _frames(5)

	# Pickups.
	var paint_start: int = GameState.paint
	var can := $World/PaintCanA as PaintCanPickup
	var amount: int = can.amount
	_player.global_position = can.global_position
	await _frames(3)
	_check(GameState.paint == paint_start + amount and not is_instance_valid(can), "paint can: +paint, used up")
	var heart := $World/ExtraLife as ExtraLifePickup
	_player.global_position = heart.global_position
	await _frames(3)
	_check(is_instance_valid(heart), "extra life stays on the floor with 0 detections")
	GameState.add_detections(1)
	await _frames(3)
	_check(GameState.detections == 0 and not is_instance_valid(heart), "extra life: -1 detection (standing on it)")
	_player.global_position = ($World/GemA as Node2D).global_position
	await _frames(3)
	_check(GameState.gems == 1, "gem: counted")

	# Paint a wall and blend in.
	var wall := $World/WallA as PaintableWall
	var paint_before: int = GameState.paint
	_player.global_position = wall.get_blend_point() + Vector2(40.0, 20.0)
	await _tap("paint")
	_check(wall.is_painted and _player.is_blended() and _player.is_hidden(), "F at a wall: painted, blended, hidden")
	_check(GameState.paint == paint_before - 1 and _blended == 1, "it costs 1 paint, emits player_blended")
	_check(_player.global_position.is_equal_approx(wall.get_blend_point()), "the player sits in front of the wall")
	_check(not _player.is_hittable() and GameState.is_player_hidden, "blended: not hittable, GameState knows")
	await _frames(10)
	_check(_player.is_blended(), "stays blended without input")
	await _hold("move_down", 4)
	_check(not _player.is_blended() and _unblended == 1, "movement leaves the wall (player_unblended)")
	await _tap("paint")
	_check(_player.is_blended() and GameState.paint == paint_before - 1, "a painted wall is reused for free")
	await _hold("move_down", 20)

	# Paint a camera lens.
	var camera := $World/DummyCamera as PaintTestCamera
	paint_before = GameState.paint
	_player.global_position = camera.global_position + Vector2(0.0, 90.0)
	await _tap("paint")
	_check(camera.is_blind() and GameState.paint == paint_before - 1, "F at a camera: blind(), 1 paint")
	await _tap("paint")
	_check(GameState.paint == paint_before - 1, "a blind camera does not take more paint")

	# No paint.
	GameState.use_paint(GameState.paint)
	var wall_b := $World/WallB as PaintableWall
	_player.global_position = wall_b.get_blend_point() + Vector2(0.0, 30.0)
	await _tap("paint")
	_check(not wall_b.is_painted and not _player.is_blended() and failed[0] == 1, "no paint: wall stays, paint_failed")
	await _tap("throw")
	_check(failed[0] == 2 and _noises.is_empty(), "no paint: no throw")

	# Throw: lands at range, noise + puddle.
	GameState.add_paint(3)
	_player.global_position = Vector2(416.0, 620.0)
	_player.facing = Vector2.RIGHT
	await _tap("throw")
	await _until(func() -> bool: return not _noises.is_empty(), 120)
	var expected := Vector2(416.0 + _player.throw_range, 620.0)
	_check(_noises.size() == 1 and _noises[0].distance_to(expected) < 2.0, "Q: lands at range %s (got %s)" % [expected, _noises])
	_check(_puddles.size() == 1 and _find_puddle() != null, "landing makes puddle_created and a puddle")
	var guard := $World/SlipDummy as PaintTestGuard
	_check(guard.heard_noise, "a guard within the noise radius hears it")

	# Throw at a wall: lands in front of it.
	_player.global_position = Vector2(416.0, 320.0)
	_player.facing = Vector2.UP
	await _tap("throw")
	await _until(func() -> bool: return _noises.size() >= 2, 120)
	_check(_noises.size() == 2 and _noises[1].y > 128.0 and _noises[1].y < 320.0, "Q at a wall lands before it (%s)" % [_noises])

	# Slip.
	var puddle: PaintPuddle = _find_puddle()
	guard.global_position = puddle.get_center()
	await _frames(4)
	_check(guard.is_stunned(), "a guard in the puddle slips")
	await _seconds(puddle.lifetime + 0.5)
	_check(_find_puddle() == null, "puddles fade away")

	print("PAINT TEST: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


## Quit with an error if the check hangs (a script error stops the coroutine).
func _watchdog() -> void:
	await _seconds(60.0)
	print("PAINT TEST: TIMEOUT")
	get_tree().quit(2)


func _find_puddle() -> PaintPuddle:
	for child: Node in $World.get_children():
		if child is PaintPuddle and not child.is_queued_for_deletion():
			return child as PaintPuddle
	return null


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok   ", label)
	else:
		_failures += 1
		print("  FAIL ", label)


func _tap(action: String) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)
	await _frames(2)


func _hold(action: String, frames: int) -> void:
	Input.action_press(action)
	await _frames(frames)
	Input.action_release(action)
	await _frames(1)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _seconds(seconds: float) -> void:
	await _frames(roundi(seconds * 60.0))


func _until(condition: Callable, max_frames: int) -> void:
	for i in max_frames:
		if condition.call():
			return
		await get_tree().physics_frame
