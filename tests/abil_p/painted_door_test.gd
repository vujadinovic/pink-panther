extends Node
## Painted Door (Panther ultimate, slot 3 / key P) test.
## Run: godot --headless --fixed-fps 60 res://tests/abil_p/painted_door_test.tscn
## Must end with "PAINTED DOOR TEST: PASS".

const SLOT: int = 2
const TILE: float = 64.0

var _failures: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(12345)
	var match_node := (load("res://scenes/match/match.tscn") as PackedScene).instantiate() as Match
	match_node.countdown_time = 0.0
	add_child(match_node)
	await _frames(3)
	await _test(match_node)
	match_node.queue_free()
	await _frames(2)
	MatchState.reset()
	if _failures.is_empty():
		print("PAINTED DOOR TEST: PASS")
		get_tree().quit(0)
	else:
		for f in _failures:
			print("  FAIL: ", f)
		print("PAINTED DOOR TEST: FAIL (%d)" % _failures.size())
		get_tree().quit(1)


func _test(match_node: Match) -> void:
	var map: Map = match_node.get_map()
	var panther: Character = match_node.get_character(Roles.PANTHER)
	var clouseau: Character = match_node.get_character(Roles.CLOUSEAU)
	var panther_input := ScriptedInput.new()
	panther.set_input(panther_input)
	clouseau.set_input(ScriptedInput.new())
	var ability := panther.get_abilities().get_ability(SLOT) as PaintedDoorAbility
	_check(ability != null, "slot 3 (key P) is not Painted Door")
	if ability == null:
		return
	_check(is_equal_approx(ability.cooldown, 25.0), "cooldown is %.1f, not 25" % ability.cooldown)
	var objects: Node2D = map.get_ability_objects_root()

	# Away from walls: nothing happens and the cooldown is not used.
	clouseau.position = _cell(60, 13)
	panther.position = _cell(8, 6)
	await _frames(2)
	_check(not panther.request_ability(SLOT), "it worked in the middle of a room (no wall)")
	_check(ability.is_ready(), "a failed use spent the cooldown")

	# Under the top wall of the spawn room, facing it.
	panther.position = _cell(5, 2)
	panther.facing = Vector2.UP
	await _frames(2)
	var start: Vector2 = panther.position
	_check(panther.request_ability(SLOT), "it did not start next to a wall")
	_check(ability.is_painting(), "he is not painting")
	_check(objects.get_child_count() == 1, "no painted door on the wall")
	panther_input.move = Vector2.RIGHT
	panther_input.press_roll()
	await _frames(15)
	_check(panther.position.distance_to(start) < 1.0, "he moved or rolled while painting")
	_check(panther.position.distance_to(start) < 1.0 and ability.is_painting(), "the painting stopped early")
	panther_input.move = Vector2.ZERO
	await _frames(6)
	_check(not ability.is_painting(), "the painting takes longer than 0.3 s")
	var exit_spot: Vector2 = ability.get_last_exit()
	_check(panther.position.distance_to(exit_spot) < 60.0, "he did not come out of the exit door")
	_check_spot(ability, exit_spot, clouseau.position, map.get_diamond().global_position)
	_check(objects.get_child_count() == 2, "the exit door is missing (%d objects)" % objects.get_child_count())
	_check(not ability.is_ready(), "no cooldown after the jump")
	# Clouseau sees an arrow toward the Panther for 2 s after the jump.
	_check(MatchState.get_effect_time_left(Roles.PANTHER, CameraTrackArrow.TRACK_EFFECT) > ability.reveal_arrow_time - 0.3,
		"no arrow for Clouseau after the jump")
	var arrow := get_tree().get_first_node_in_group(CameraTrackArrow.GROUP) as CameraTrackArrow
	_check(arrow != null, "no CameraTrackArrow in the match")
	if arrow != null:
		LocalView.set_view_role(Roles.CLOUSEAU)
		await _frames(2)
		_check(arrow.visible, "Clouseau does not see the arrow")
		var to_panther: Vector2 = (panther.global_position - clouseau.global_position).normalized()
		_check(Vector2.RIGHT.rotated(arrow.rotation).dot(to_panther) > 0.9, "the arrow does not point at the Panther")
		LocalView.set_view_role(Roles.PANTHER)
		await _frames(2)
		_check(not arrow.visible, "the Panther's view shows Clouseau's arrow")
	await _frames(int(ability.reveal_arrow_time * 60.0) + 5)
	_check(not MatchState.has_effect(Roles.PANTHER, CameraTrackArrow.TRACK_EFFECT), "the arrow lasts longer than 2 s")

	# Every possible exit obeys the rules (Clouseau in the middle of the corridor).
	_check_all(ability, map, clouseau, map.get_diamond().global_position)
	# Many random jumps never put him in front of Clouseau.
	await _frames(120)
	for i in 6:
		ability._cooldown_left = 0.0
		panther.position = _cell(5, 2)
		panther.facing = Vector2.UP
		await _frames(2)
		_check(panther.request_ability(SLOT), "jump %d did not start" % i)
		# 0.3 s painting + 0.225 s stepping out.
		await _frames(60)
		_check_spot(ability, panther.position, clouseau.position, map.get_diamond().global_position)

	# Rooted while painting: it stops, he stays, the half-painted door fades.
	await _frames(120)
	ability._cooldown_left = 0.0
	panther.position = _cell(5, 2)
	panther.facing = Vector2.UP
	await _frames(2)
	start = panther.position
	_check(panther.request_ability(SLOT), "it did not start for the root test")
	await _frames(10)
	var entrance: PaintedDoor = null
	for child: Node in objects.get_children():
		if child is PaintedDoor and not (child as PaintedDoor).is_queued_for_deletion():
			entrance = child as PaintedDoor
	MatchState.request_effect(Roles.PANTHER, &"test_root", 1.0, {MatchTypes.PARAM_ROOTED: true})
	await _frames(2)
	_check(not ability.is_painting(), "rooting did not stop the painting")
	_check(entrance != null and entrance.is_cancelled(), "the half-painted door was not cancelled")
	await _frames(60)
	_check(panther.position.distance_to(start) < 1.0, "he jumped although he was rooted")
	await _frames(30)

	# Nothing behind Clouseau (he stands at the far left): P does nothing.
	ability._cooldown_left = 0.0
	clouseau.position = _cell(2, 13)
	panther.position = _cell(5, 2)
	await _frames(2)
	_check(ability.get_exit_candidates().is_empty(), "there are exits behind a Clouseau at the left end")
	_check(not panther.request_ability(SLOT), "it worked with no wall behind Clouseau")
	_check(ability.is_ready(), "a failed use spent the cooldown")

	# Carrying the diamond: measured from the active exit instead.
	clouseau.position = _cell(60, 13)
	MatchState.report_diamond_touched(Roles.PANTHER)
	await _frames(2)
	var exit: ExitZone = map.get_exit(MatchState.get_active_exit_for(Roles.PANTHER))
	_check(exit != null, "no active exit after the theft")
	if exit != null:
		var goal: Vector2 = exit.to_global(exit.get_rect().get_center())
		_check(ability.get_goal_position().distance_to(goal) < 1.0, "with the diamond the goal is not the active exit")
		_check_all(ability, map, clouseau, goal)


## Every candidate: farther from the goal than Clouseau (+2 tiles), 5+ tiles from him, off the hatches.
func _check_all(ability: PaintedDoorAbility, map: Map, clouseau: Character, goal: Vector2) -> void:
	var candidates: Array[int] = ability.get_exit_candidates()
	_check(candidates.size() > 3, "only %d exit walls behind Clouseau" % candidates.size())
	for i: int in candidates:
		_check_spot(ability, ability._exit_spots[i], clouseau.position, goal)
		var walls: WallsLayer = map.get_walls()
		var cell: Vector2i = walls.local_to_map(walls.to_local(ability._exit_spots[i]))
		_check(walls.is_wall(cell + Vector2i.UP) and walls.is_floor(cell), "exit %s is not under a wall" % cell)
		for exit: ExitZone in map.get_exits():
			var r: Rect2 = exit.get_rect()
			var hatch := Rect2(exit.to_global(r.position), r.size)
			_check(not hatch.grow(TILE * 0.5).has_point(ability._exit_spots[i]), "exit %s is on a hatch" % cell)


func _check_spot(ability: PaintedDoorAbility, spot: Vector2, clouseau_pos: Vector2, goal: Vector2) -> void:
	var margin: float = ability.behind_margin_tiles * TILE
	_check(spot.distance_to(goal) >= clouseau_pos.distance_to(goal) + margin - 1.0,
		"exit %s is not behind Clouseau" % spot)
	_check(spot.distance_to(clouseau_pos) >= ability.min_clouseau_distance_tiles * TILE - 1.0,
		"exit %s is too close to Clouseau" % spot)


func _cell(x: int, y: int) -> Vector2:
	return (Vector2(x, y) + Vector2(0.5, 0.5)) * Map.TILE


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
