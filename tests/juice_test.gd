extends Node
## Game feel (scripts/world/game_feel.gd, screen_fx.gd, game_camera.gd): every reaction lands on the right screen
## only, and goes away again. Checks state (camera zoom / trauma / tilt, screen-effect channels), not pixels.
## Run: godot --headless --fixed-fps 60 res://tests/juice_test.tscn   (must print "JUICE TEST: PASS")

const DOOR: String = "res://scenes/abilities/panther/painted_door.tscn"

var _failures: Array[String] = []
var _match: Match = null
var _feel: GameFeel = null
var _camera: GameCamera = null


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_match = (load("res://scenes/match/match.tscn") as PackedScene).instantiate() as Match
	_match.countdown_time = 0.0
	add_child(_match)
	await _frames(40)
	_feel = _match.get_node_or_null("GameFeel") as GameFeel
	_camera = _match.get_node_or_null("ViewCamera") as GameCamera
	_check(_feel != null and _camera != null, "no GameFeel or no GameCamera in the match")
	if _feel == null or _camera == null:
		_finish()
		return
	GameFeel.intensity = 1.0
	var panther: Character = _match.get_character(Roles.PANTHER)
	var clouseau: Character = _match.get_character(Roles.CLOUSEAU)
	_check(MatchState.is_playing() and panther != null and clouseau != null, "the match did not start")
	await _frames(40)
	_check(not _feel.fx.is_active(), "screen effects are on with nothing happening")
	_check(is_equal_approx(_camera.get_zoom_factor(), 1.0), "the zoom is not 1 with nothing happening")

	# Speed Up on the Panther's screen: nothing (it belongs to Clouseau's screen).
	LocalView.set_view_role(Roles.PANTHER)
	await _frames(2)
	var speed_slot: int = _slot_of(clouseau, &"speed_up")
	_check(speed_slot >= 0, "Clouseau has no Speed Up")
	_use(clouseau, speed_slot)
	await _frames(20)
	_check(is_equal_approx(_camera.get_zoom_factor(), 1.0), "Speed Up zoomed the Panther's screen")
	_check(_feel.fx.get_value(&"speed_lines") == 0.0, "Speed Up drew speed lines on the Panther's screen")
	await _frames(160)

	# Speed Up on Clouseau's screen: wider view and speed lines, then back to normal.
	LocalView.set_view_role(Roles.CLOUSEAU)
	await _frames(2)
	_use(clouseau, speed_slot)
	await _frames(4)
	_check(_slot_bounced(), "the HUD slot did not squish when Speed Up was used")
	await _frames(26)
	_check(_camera.get_zoom_factor() < 0.95, "Speed Up did not widen Clouseau's view (zoom %.3f)" % _camera.get_zoom_factor())
	_check(_feel.fx.get_value(&"speed_lines") > 0.5, "Speed Up has no speed lines")
	await _frames(170)
	_check(is_equal_approx(_camera.get_zoom_factor(), 1.0), "the zoom did not come back after Speed Up (%.3f)" % _camera.get_zoom_factor())
	_check(not _feel.fx.is_active(), "screen effects stayed on after Speed Up")

	# A view switch (Tab) in the middle of Speed Up clears it at once.
	_use(clouseau, speed_slot)
	await _frames(20)
	LocalView.set_view_role(Roles.PANTHER)
	await _frames(2)
	_check(is_equal_approx(_camera.get_zoom_factor(), 1.0) and not _feel.fx.is_active(), "a view switch did not clear Speed Up")
	await _frames(150)

	# Painted Door: blur while painting and after stepping out, on the Panther's screen only.
	var slots: AbilitySlots = panther.get_abilities()
	LocalView.set_view_role(Roles.CLOUSEAU)
	await _frames(2)
	slots.spawn_world_object_remote(DOOR, panther.global_position, {"kind": &"entrance", "style": 0, "draw_time": 0.3, "lifetime": 1.0})
	await _frames(15)
	_check(_feel.fx.get_value(&"blur") == 0.0, "the Painted Door blurred Clouseau's screen")
	await _frames(60)
	LocalView.set_view_role(Roles.PANTHER)
	await _frames(2)
	slots.spawn_world_object_remote(DOOR, panther.global_position, {"kind": &"entrance", "style": 0, "draw_time": 0.3, "lifetime": 1.0})
	await _frames(15)
	_check(_feel.fx.get_value(&"blur") > 0.2, "no blur while the Panther paints a door")
	_check(_feel.fx.get_value(&"tint") > 0.1, "no pink tint while the Panther paints a door")
	slots.spawn_world_object_remote(DOOR, panther.global_position, {"kind": &"exit", "style": 0, "draw_time": 0.0, "lifetime": 1.0})
	await _frames(4)
	_check(_feel.fx.get_value(&"blur") > 0.6, "no strong blur when the Panther steps out of the door")
	_check(_camera.get_zoom_factor() > 1.03, "no zoom punch when the Panther steps out of the door")
	await _frames(90)
	_check(_feel.fx.get_value(&"blur") == 0.0 and not _feel.fx.is_active(), "the door blur did not clear")

	# Paint slip on Clouseau's screen: the view rocks and goes pink.
	LocalView.set_view_role(Roles.CLOUSEAU)
	await _frames(2)
	MatchState.request_effect(Roles.CLOUSEAU, PaintSpillAbility.SLIP_EFFECT, 1.5)
	var max_tilt: float = 0.0
	for i in 40:
		await _frames(1)
		max_tilt = maxf(max_tilt, absf(_camera.rotation))
	_check(max_tilt > deg_to_rad(1.0), "the paint slip did not rock Clouseau's view")
	_check(_feel.fx.get_value(&"tint") > 0.05, "the paint slip did not tint Clouseau's screen")
	await _frames(120)
	_check(absf(_camera.rotation) < deg_to_rad(0.5), "the view stayed tilted after the slip")

	# Danger: Clouseau close and in sight darkens the Panther's screen edges.
	LocalView.set_view_role(Roles.PANTHER)
	await _frames(30)
	var clouseau_home: Vector2 = clouseau.global_position
	clouseau.global_position = panther.global_position + Vector2(128.0, 0.0)
	await _frames(20)
	_check(_feel.fx.get_value(&"vignette") > 0.1, "no danger vignette with Clouseau 2 tiles away")
	clouseau.global_position = clouseau_home
	await _frames(40)
	_check(_feel.fx.get_value(&"vignette") == 0.0, "the danger vignette stayed after Clouseau left")

	# Lasso hit on the Panther's screen: shake and color split.
	MatchState.request_effect(Roles.PANTHER, LassoProjectile.EFFECT_ID, 0.3)
	await _frames(3)
	_check(_camera.get_trauma() > 0.2, "the Lasso hit did not shake the Panther's screen")
	_check(_feel.fx.get_value(&"aberration") > 1.0, "the Lasso hit has no color split")
	await _frames(90)

	# Roll: a dust puff at the feet.
	var scripted := ScriptedInput.new()
	panther.set_input(scripted)
	scripted.move = Vector2.RIGHT
	await _frames(3)
	panther.request_roll()
	await _frames(3)
	_check(_match.get_map().get_node("FloorDecals").find_child("DustPuff*", false, false) != null, "no dust puff at the roll")
	scripted.move = Vector2.ZERO
	await _frames(60)

	# The diamond: both screens shake.
	MatchState.report_diamond_touched(Roles.PANTHER)
	await _frames(2)
	_check(_camera.get_trauma() > 0.2, "taking the diamond did not shake the screen")

	# Turned off (godot -- nojuice): nothing happens.
	await _frames(90)
	GameFeel.intensity = 0.0
	MatchState.request_effect(Roles.PANTHER, LassoProjectile.EFFECT_ID, 0.3)
	await _frames(3)
	_check(_camera.get_trauma() == 0.0 and not _feel.fx.is_active(), "juice=0 still shook or tinted the screen")
	GameFeel.intensity = 1.0
	_finish()


func _use(character: Character, slot: int) -> void:
	var ability: Ability = character.get_abilities().get_ability(slot)
	ability._cooldown_left = 0.0
	_check(character.execute_ability(slot), "%s could not use slot %d" % [character.role, slot])


func _slot_bounced() -> bool:
	for node: Node in _match.find_children("*", "Control", true, false):
		if node.has_method("get_bounce_scale") and float(node.call("get_bounce_scale")) != 1.0:
			return true
	return false


func _slot_of(character: Character, ability_id: StringName) -> int:
	var slots: AbilitySlots = character.get_abilities()
	for slot in AbilitySlots.SLOT_COUNT:
		var ability: Ability = slots.get_ability(slot)
		if ability != null and ability.ability_id == ability_id:
			return slot
	return -1


func _finish() -> void:
	if _match != null and is_instance_valid(_match):
		_match.queue_free()
	await _frames(2)
	MatchState.reset()
	# Stop the sounds and give the audio server a moment (else the exit prints "resources still in use").
	for node_name: String in [SfxPlayer.NODE_NAME, MusicPlayer.NODE_NAME]:
		var node: Node = get_tree().root.get_node_or_null(node_name)
		if node == null:
			continue
		for child: Node in node.get_children():
			if child is AudioStreamPlayer:
				(child as AudioStreamPlayer).stop()
		if node is AudioStreamPlayer:
			(node as AudioStreamPlayer).stop()
	for i in 5:
		OS.delay_msec(100)
		await _frames(2)
	if _failures.is_empty():
		print("JUICE TEST: PASS")
		get_tree().quit(0)
	else:
		for failure: String in _failures:
			printerr("  FAIL: " + failure)
		print("JUICE TEST: FAIL (%d)" % _failures.size())
		get_tree().quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
