extends Node
## Headless smoke test of the foundation contracts. Owned by area D, but anyone
## should run it before merging to main:
##   godot --headless res://tests/smoke_test.tscn
## Exit code 0 = all checks passed, 1 = something failed (see the FAIL lines).

const MAIN_SCENE := "res://scenes/world/main.tscn"
const TIMEOUT_FRAMES := 60 * 30

var _failures: int = 0
var _spotted: Array[Vector2] = []
var _events: Array[String] = []


func _ready() -> void:
	Events.player_spotted.connect(func(pos: Vector2) -> void: _spotted.append(pos))
	Events.lockdown_started.connect(func() -> void: _events.append("lockdown"))
	Events.door_opened.connect(func(color: StringName) -> void: _events.append("door_" + color))
	Events.game_lost.connect(func(reason: StringName) -> void: _events.append("lost_" + reason))
	_watchdog()
	await _run()
	print("SMOKE TEST: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _run() -> void:
	GameState.reset()
	var main: Node = (load(MAIN_SCENE) as PackedScene).instantiate()
	add_child(main)
	await _frames(5)

	var player := get_tree().get_first_node_in_group("player") as Player
	var laser := main.get_node("Level/World/LaserSweep") as LaserTrap
	var door := main.get_node("Level/World/RedDoor") as Door
	var inspector := main.get_node("Level/World/Inspector") as Inspector
	_check(player != null and laser != null and door != null and inspector != null, "level nodes exist")
	if _failures > 0:
		return

	# Movement.
	var start_x: float = player.global_position.x
	Input.action_press("move_right")
	await _frames(20)
	Input.action_release("move_right")
	_check(player.global_position.x > start_x + 40.0, "player moves right")

	# Dodge roll + i-frames.
	await _frames(10)
	Input.action_press("dodge")
	await _frames(2)
	Input.action_release("dodge")
	_check(player.is_rolling(), "space starts a roll")
	_check(player.is_invulnerable() and not player.is_hittable(), "roll has i-frames")
	await _frames(40)
	_check(not player.is_rolling() and player.is_hittable(), "roll ends, hittable again")

	# Laser hit -> alarm + spotted.
	await _until(func() -> bool: return laser.is_on)
	player.global_position = Vector2(1680.0, 1064.0)
	await _frames(3)
	_check(GameState.alarm_level == 1, "laser hit raises alarm to 1 (got %d)" % GameState.alarm_level)
	_check(_spotted.size() == 1, "hit emits player_spotted")
	_check(inspector.has_lead, "inspector received player_spotted")
	await _frames(20)
	_check(GameState.alarm_level == 1, "grace period: no second hit while still in the beam")

	# Leave the beam, wait for the grace period, get hit again.
	player.global_position = Vector2(1680.0, 1320.0)
	await _frames(int(player.hit_grace_time * 60.0) + 5)
	await _until(func() -> bool: return laser.is_on)
	player.global_position = Vector2(1680.0, 1064.0)
	await _frames(3)
	_check(GameState.alarm_level == 2, "second hit raises alarm to 2 (got %d)" % GameState.alarm_level)
	_check(GameState.detections == 2 and not GameState.is_game_over, "2 detections: still playing")

	# Inspector speed tiers: 0, 1, 2 detections.
	var speed_2: float = inspector.current_speed()

	# Extra life: walk over the pickup -> one detection less.
	var life := main.get_node("Level/World/ExtraLife") as ExtraLifePickup
	player.global_position = Vector2(1680.0, 1320.0)
	await _frames(int(player.hit_grace_time * 60.0) + 5)
	player.global_position = life.global_position
	await _frames(3)
	_check(GameState.detections == 1, "extra life pickup removes a detection (got %d)" % GameState.detections)
	_check(not is_instance_valid(life) or life.is_queued_for_deletion(), "the pickup is used up")
	var speed_1: float = inspector.current_speed()
	Events.extra_life_collected.emit()
	var speed_0: float = inspector.current_speed()
	Events.extra_life_collected.emit()
	_check(GameState.detections == 0, "detections never go below 0 (got %d)" % GameState.detections)
	_check(speed_0 < speed_1 and speed_1 < speed_2, "inspector is faster at each detection tier (%.0f, %.0f, %.0f)" % [speed_0, speed_1, speed_2])

	# Door: locked without key, opens with it.
	player.global_position = Vector2(1728.0, 888.0)
	await _frames(3)
	player.interact()
	_check(not door.is_open, "door stays closed without key")
	Events.key_collected.emit(&"red")
	_check(GameState.has_key(&"red"), "key_collected stored in GameState")
	player.interact()
	_check(door.is_open and _events.has("door_red"), "door opens with key, emits door_opened")

	# Inspector catch -> game over.
	player.global_position = inspector.global_position
	await _frames(3)
	_check(GameState.is_game_over and _events.has("lost_caught"), "inspector touch -> game_lost(caught)")

	# Three detections lose the run.
	GameState.reset()
	GameState.raise_alarm(2)
	_check(not GameState.is_game_over, "2 detections do not end the run")
	GameState.raise_alarm(5)
	_check(GameState.detections == GameState.max_detections and GameState.is_lockdown, "detections clamp at max, lockdown")
	_check(_events.has("lockdown"), "lockdown_started emitted")
	_check(GameState.is_game_over and _events.has("lost_detected"), "3 detections -> game_lost(detected)")
	Events.extra_life_collected.emit()
	_check(GameState.detections == GameState.max_detections, "an extra life after the loss changes nothing")
	GameState.reset()


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok   ", label)
	else:
		_failures += 1
		print("  FAIL ", label)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _until(condition: Callable, max_frames: int = 600) -> void:
	for i in max_frames:
		if condition.call():
			return
		await get_tree().physics_frame


func _watchdog() -> void:
	await _frames(TIMEOUT_FRAMES)
	print("SMOKE TEST: TIMEOUT")
	get_tree().quit(2)
