extends Node
## Clouseau may not come within 2 tiles of the diamond until 5 s after the Panther has taken it (DiamondGuard), and the
## Panther is not stopped. Also: the alarm runs for 5 seconds when the diamond is taken, and the grab effect
## holds the Panther for a moment. Run: godot --headless --fixed-fps 60 res://tests/diamond_guard_test.tscn

var _failures: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	for map_id: String in ["standard", "museum"]:
		await _test_map(map_id)
	MapCatalog.selected_id = MapCatalog.DEFAULT_ID
	if _failures.is_empty():
		print("DIAMOND GUARD TEST: PASS")
		get_tree().quit(0)
	else:
		for f in _failures:
			print("  FAIL: ", f)
		print("DIAMOND GUARD TEST: FAIL (%d)" % _failures.size())
		get_tree().quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _test_map(map_id: String) -> void:
	MapCatalog.selected_id = map_id
	var match_node := (load("res://scenes/match/match.tscn") as PackedScene).instantiate() as Match
	match_node.countdown_time = 0.0
	add_child(match_node)
	await _frames(5)
	var panther: Character = match_node.get_character(Roles.PANTHER)
	var clouseau: Character = match_node.get_character(Roles.CLOUSEAU)
	var diamond: Diamond = match_node.get_map().get_diamond()
	var tag: String = "[%s] " % map_id
	_check(match_node.get_map().find_child("DiamondGuard", true, false) != null, tag + "no DiamondGuard")
	_check((clouseau.collision_mask & DiamondGuard.LAYER) != 0, tag + "Clouseau does not mask the guard wall")
	_check((panther.collision_mask & DiamondGuard.LAYER) == 0, tag + "the Panther must walk through the guard wall")
	# A free approach direction: a straight line to the diamond, 3 tiles long, with no wall on it.
	var space: PhysicsDirectSpaceState2D = clouseau.get_world_2d().direct_space_state
	var feet: Vector2 = diamond.global_position
	var found := Vector2.ZERO
	for k in 8:
		var dir: Vector2 = Vector2.from_angle(TAU * float(k) / 8.0)
		var from: Vector2 = feet + dir * 3.0 * Character.TILE
		var query := PhysicsRayQueryParameters2D.create(from + Vector2(0.0, -12.0), feet + Vector2(0.0, -12.0), 1)
		if space.intersect_ray(query).is_empty():
			found = dir
			break
	_check(found != Vector2.ZERO, tag + "no free approach to the diamond")
	if found == Vector2.ZERO:
		match_node.queue_free()
		await _frames(2)
		MatchState.reset()
		return
	# Put the Panther far away, run Clouseau at the diamond.
	panther.global_position = match_node.get_map().get_spawn_position(Roles.PANTHER)
	clouseau.global_position = feet + found * 3.0 * Character.TILE
	var input := ScriptedInput.new()
	clouseau.set_input(input)
	input.move = -found
	await _frames(150)
	var distance: float = clouseau.global_position.distance_to(feet)
	_check(distance >= DiamondGuard.RADIUS_TILES * Character.TILE - 3.0, tag + "Clouseau got %.0f px from the diamond (need 128)" % distance)
	_check(distance < DiamondGuard.RADIUS_TILES * Character.TILE + 40.0, tag + "Clouseau did not come up to the ring (%.0f px)" % distance)
	# The Panther takes the diamond: the alarm rings, he is held for a moment.
	panther.global_position = feet + Vector2(0.0, 10.0)
	await _frames(5)
	_check(MatchState.diamond_holder == Roles.PANTHER, tag + "the Panther did not take the diamond")
	var alarm := _find_alarm(match_node)
	_check(alarm != null and alarm.is_ringing(), tag + "the alarm is not ringing")
	if alarm != null:
		_check(alarm.get_time_left() > 4.0 and alarm.get_time_left() <= AlarmOverlay.DURATION, tag + "the alarm is not about 5 s")
	_check(MatchState.has_effect(Roles.PANTHER, Diamond.GRAB_EFFECT), tag + "no grab effect on the Panther")
	_check(match_node.get_map().get_node("World").get_node_or_null("DiamondPickupFx") != null, tag + "no pickup animation")
	input.move = -found
	# The keep-out ring still works for 5 s after the diamond was taken (about 2.5 s have passed here).
	await _frames(120)
	var late: float = clouseau.global_position.distance_to(feet)
	_check(late >= DiamondGuard.RADIUS_TILES * Character.TILE - 3.0, tag + "Clouseau got into the ring %.0f px from the diamond 2 s after it was taken" % late)
	# After the 5 s the ring is gone and he runs in.
	await _frames(int(DiamondGuard.LINGER_TIME * 60.0))
	_check(clouseau.global_position.distance_to(feet) < 100.0, tag + "Clouseau is still kept out 5 s after the diamond was taken")
	# The alarm is over after 5 s.
	if alarm != null:
		_check(not alarm.is_ringing(), tag + "the alarm did not stop")
	match_node.queue_free()
	await _frames(2)
	MatchState.reset()
	LocalView.set_view_role(Roles.PANTHER)


func _find_alarm(match_node: Node) -> AlarmOverlay:
	var hud: Node = match_node.get_node_or_null("Hud")
	if hud == null:
		return null
	return hud.get_node_or_null("Alarm") as AlarmOverlay
