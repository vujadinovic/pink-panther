extends Node
## Player name checks: sanitizing, HUD spelling, series names. Run: godot --headless res://tests/player_profile_test.tscn

var _failures: Array[String] = []


func _ready() -> void:
	PlayerProfile.persist = false
	_check(PlayerProfile.sanitize("  Mika   Mikić\t") == "Mika Mikić", "spaces / tabs are not cleaned")
	_check(PlayerProfile.sanitize("ABCDEFGHIJKLMNOPQRST").length() == PlayerProfile.MAX_LENGTH, "name is not cut")
	_check(PlayerProfile.sanitize("   ") == "", "blank name is not empty")
	_check(PlayerProfile.to_display("Đorđe Šć", "X") == "DJORDJE SC", "accents: %s" % PlayerProfile.to_display("Đorđe Šć", "X"))
	_check(PlayerProfile.to_display("", "PLAYER") == "PLAYER", "fallback")
	PlayerProfile.set_player_name("Pera")
	_check(PlayerProfile.get_display_name() == "PERA", "display name")
	MatchSeries.start_local(Roles.PANTHER)
	_check(MatchSeries.display_name_of_player(0) == "PERA", "local player 1 name")
	_check(MatchSeries.display_name_of_player(1) == "PLAYER 2", "local player 2 name")
	MatchSeries.stop()
	PlayerProfile.set_player_name("")
	_check(MatchSeries.display_name_of_player(0) == "PLAYER 1", "local player 1 default")
	if _failures.is_empty():
		print("PLAYER PROFILE TEST: PASS")
		get_tree().quit(0)
	else:
		for failure: String in _failures:
			print("  FAIL: ", failure)
		print("PLAYER PROFILE TEST: FAIL (%d)" % _failures.size())
		get_tree().quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
