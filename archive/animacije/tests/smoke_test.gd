extends Node
## Headless smoke test of the game contracts. Owned by area D, but anyone
## should run it before merging to main:
##   godot --headless res://tests/smoke_test.tscn
## Exit code 0 = all checks passed, 1 = something failed (see the FAIL lines).
## It plays the real main scene (the jewelry store) and teleports the player around: hits, pickups,
## the door and key, the camera spotting him, the inspector chasing him (A* path), the diamond, the exit.

const MAIN_SCENE := "res://scenes/world/main.tscn"
const TIMEOUT_FRAMES := 60 * 60
const TILE := 16.0

var _failures: int = 0
var _spotted: Array[Vector2] = []
var _events: Array[String] = []
var _loot: Array[String] = []


func _ready() -> void:
	Events.player_spotted.connect(func(pos: Vector2) -> void: _spotted.append(pos))
	Events.lockdown_started.connect(func() -> void: _events.append("lockdown"))
	Events.door_opened.connect(func(color: StringName) -> void: _events.append("door_" + color))
	Events.game_lost.connect(func(reason: StringName) -> void: _events.append("lost_" + reason))
	Events.game_won.connect(func() -> void: _events.append("won"))
	Events.loot_collected.connect(func(kind: StringName, _value: int) -> void: _loot.append(String(kind)))
	_watchdog()
	await _run()
	print("SMOKE TEST: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _tile(x: float, y: float) -> Vector2:
	return Vector2(x, y) * TILE


func _run() -> void:
	GameState.reset()
	var main: Node = (load(MAIN_SCENE) as PackedScene).instantiate()
	add_child(main)
	await _frames(5)

	var player := get_tree().get_first_node_in_group("player") as Player
	var inspector := main.get_node("Level/World/Inspector") as Inspector
	var door := main.get_node("Level/World/RedDoor") as Door
	var nav := get_tree().get_first_node_in_group("nav_grid") as NavGrid
	var lasers: Array[LaserTrap] = []
	var cameras: Array[SecurityCamera] = []
	var pickups: Array[Pickup] = []
	for node: Node in _all_nodes(main):
		if node is LaserTrap:
			lasers.append(node)
		elif node is SecurityCamera:
			cameras.append(node)
		elif node is Pickup:
			pickups.append(node)
	_check(player != null and inspector != null and door != null and nav != null, "level nodes exist")
	_check(lasers.size() >= 15 and cameras.size() >= 8, "level has lasers (%d) and cameras (%d)" % [lasers.size(), cameras.size()])
	_check(pickups.size() >= 40, "level has pickups (%d)" % pickups.size())
	if _failures > 0:
		return
	# Freeze the inspector for the hit / pickup tests (the real chase is tested later).
	inspector.set_physics_process(false)

	# Movement.
	var start_x: float = player.global_position.x
	Input.action_press("move_right")
	await _frames(20)
	Input.action_release("move_right")
	_check(player.global_position.x > start_x + 10.0, "player moves right")

	# Dodge (roll or slide, 50/50) + i-frames.
	await _frames(10)
	Input.action_press("dodge")
	await _frames(2)
	Input.action_release("dodge")
	_check(player.is_rolling(), "space starts a roll or slide")
	_check(player.is_sliding() != player.is_hopping(), "a dodge is either a slide or a roll")
	_check(player.is_invulnerable() and not player.is_hittable(), "dodge has i-frames")
	await _frames(40)
	_check(not player.is_rolling() and player.is_hittable(), "dodge ends, hittable again")

	# Laser hit -> alarm + spotted. The laser at the west end of the watch gallery's first lane.
	var laser: LaserTrap = _nearest(lasers, _tile(3.0, 68.5)) as LaserTrap
	player.global_position = _tile(15.0, 66.0)
	await _until(func() -> bool: return laser.is_on, 900)
	player.global_position = _tile(15.0, 68.5)
	await _frames(3)
	_check(GameState.alarm_level == 1, "laser hit raises alarm to 1 (got %d)" % GameState.alarm_level)
	_check(_spotted.size() >= 1, "hit emits player_spotted")
	_check(inspector.has_lead and inspector.state == Inspector.State.CHASE, "inspector starts chasing after the first spotting")
	await _frames(20)
	_check(GameState.alarm_level == 1, "grace period: no second hit while still in the beam")

	# Leave the beam, wait for the grace period, get hit again.
	player.global_position = _tile(15.0, 75.0)
	await _frames(int(player.hit_grace_time * 60.0) + 5)
	await _until(func() -> bool: return laser.is_on, 900)
	player.global_position = _tile(15.0, 68.5)
	await _frames(3)
	_check(GameState.alarm_level == 2, "second hit raises alarm to 2 (got %d)" % GameState.alarm_level)

	# Lockdown at max alarm.
	GameState.raise_alarm(5)
	_check(GameState.alarm_level == GameState.MAX_ALARM and GameState.is_lockdown, "alarm clamps at max, lockdown")
	_check(_events.has("lockdown"), "lockdown_started emitted")

	# Pickups: loot adds to the score.
	var before_value: int = GameState.loot_value
	var gold: Pickup = null
	for p: Pickup in pickups:
		if p.kind == "gold_bar":
			gold = p
			break
	player.global_position = gold.global_position + Vector2(0.0, 3.0)
	await _frames(4)
	_check(GameState.loot_value == before_value, "walking up to an item does not collect it (E is needed)")
	player.interact()
	await _frames(2)
	_check(GameState.loot_value >= before_value + 500 and _loot.has("gold_bar"), "gold bar adds $500 to the loot (loot $%d)" % GameState.loot_value)

	# Door: locked without the red key, opens with it.
	player.global_position = _tile(50.0, 26.0)
	await _frames(3)
	player.interact()
	_check(not door.is_open, "door stays closed without key")
	_check(nav.find_path(_tile(50.0, 14.0), _tile(50.0, 40.0)).is_empty(), "no path to the hall while the door is closed")
	var key: Pickup = null
	for p: Pickup in pickups:
		if p.kind == "key_red":
			key = p
	player.global_position = key.global_position + Vector2(0.0, 3.0)
	await _frames(4)
	player.interact()
	await _frames(2)
	_check(GameState.has_key(&"red"), "red key pickup is collected")
	player.global_position = _tile(50.0, 26.0)
	await _frames(3)
	player.interact()
	_check(door.is_open and _events.has("door_red"), "door opens with key, emits door_opened")
	await _frames(2)
	_check(not nav.find_path(_tile(50.0, 14.0), _tile(50.0, 40.0)).is_empty(), "path to the hall opens with the door")

	# The map is connected: from the lobby to every room and to the hall.
	var lobby: Vector2 = _tile(50.0, 72.0)
	var rooms: Dictionary = {
		"nw": _tile(12.0, 12.0), "n": _tile(50.0, 10.0), "ne": _tile(87.0, 10.0), "w": _tile(12.0, 40.0),
		"e": _tile(87.0, 40.0), "sw": _tile(12.0, 70.0), "se": _tile(87.0, 70.0), "hall": _tile(50.0, 40.0),
	}
	for room: String in rooms:
		_check(not nav.find_path(lobby, rooms[room]).is_empty(), "lobby is connected to room %s" % room)

	# The diamond in the middle of the hall.
	var diamond: Pickup = null
	for p: Pickup in pickups:
		if p.kind == "diamond":
			diamond = p
	_check(diamond != null and diamond.global_position.distance_to(_tile(50.0, 40.0)) < 24.0, "the diamond is in the middle of the hall")
	player.global_position = diamond.global_position + Vector2(0.0, 3.0)
	await _frames(4)
	player.interact()
	await _frames(2)
	_check(GameState.has_diamond, "diamond is stolen")

	# Exit with the diamond = win.
	player.global_position = _tile(50.0, 77.0)
	await _frames(4)
	_check(GameState.is_game_over and _events.has("won"), "reaching the exit with the diamond wins")

	# --- Second run: camera spotting and the chase ---------------------------------------------
	GameState.reset()
	player.global_position = _tile(50.0, 72.5)
	_spotted.clear()
	inspector.global_position = _tile(40.0, 71.0)
	inspector.state = Inspector.State.PATROL
	inspector.has_lead = false
	inspector.set_physics_process(true)
	await _frames(10)
	_check(not inspector.is_chasing(), "inspector patrols (does not chase) before anything spots the player")
	# The lobby camera sweeps over the middle of the room; stand there until it spots him.
	var lobby_cam: SecurityCamera = _nearest(cameras, _tile(50.0, 60.2)) as SecurityCamera
	player.global_position = _tile(50.0, 63.5)  # in front of the camera, not behind the counter
	var spotted_before: int = _spotted.size()
	await _until(func() -> bool: return _spotted.size() > spotted_before, 60 * 12)
	_check(_spotted.size() > spotted_before, "a camera spots the player")
	_check(inspector.is_chasing(), "inspector chases after a camera spots the player")
	_check(GameState.alarm_level == 0, "a camera spotting does not hurt (alarm stays 0)")
	player.global_position = _tile(62.0, 75.0)
	var start_dist: float = inspector.global_position.distance_to(player.global_position)
	await _frames(45)
	var end_dist: float = inspector.global_position.distance_to(player.global_position)
	_check(end_dist < start_dist - 20.0, "inspector runs after the player (%.0f -> %.0f units, speed %.0f)" % [start_dist, end_dist, inspector.velocity.length()])
	lobby_cam.enabled = false

	# Hiding player: the inspector goes to the last known position and does not catch him.
	# Inspector touch -> game over.
	player.global_position = inspector.global_position
	await _frames(3)
	_check(GameState.is_game_over and _events.has("lost_caught"), "inspector touch -> game_lost(caught)")


func _all_nodes(root: Node) -> Array[Node]:
	var out: Array[Node] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		out.append(node)
		stack.append_array(node.get_children())
	return out


func _nearest(nodes: Array, pos: Vector2) -> Node2D:
	var best: Node2D = null
	for node: Node2D in nodes:
		if best == null or node.global_position.distance_to(pos) < best.global_position.distance_to(pos):
			best = node
	return best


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
