extends Node
## A/B engine test: `godot --headless res://tests/ab/ab_test.tscn` must print "AB TEST: PASS".
## Checks: the hash is deterministic and matches known values (the Python analysis checks the same
## values), the split is fair (chi-square), weights work, overrides work, every log line is JSON,
## and the menu router opens a menu and logs one exposure. The menu experiment is disabled since
## 2026-12-08 (design 3 is the only menu): then the control arm, no assignment events, and an
## override still works.

const LOG_PATH: String = "user://ab_test_tmp/events.jsonl"
const N_UNITS: int = 20000

var _failures: Array[String] = []


func _ready() -> void:
	_test_known_buckets()
	_test_determinism()
	_test_split_is_fair()
	_test_weights()
	_test_override_and_logging()
	await _test_router()
	_finish()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
		printerr("FAIL: ", message)


## The same values are asserted in tools/ab/test_abstats.py: Godot and Python agree on the hash.
func _test_known_buckets() -> void:
	_check(ABTest.bucket("salt", "unit-1") == ("salt:unit-1".sha256_text().substr(0, 8).hex_to_int() % 10000),
		"bucket formula")
	print("known bucket salt/unit-1 = ", ABTest.bucket("salt", "unit-1"))
	print("known bucket menu_design_v1_a7c3/00000000000000000000000000000000 = ",
		ABTest.bucket("menu_design_v1_a7c3", "00000000000000000000000000000000"))


func _test_determinism() -> void:
	for i: int in 200:
		var unit: String = "unit-%d" % i
		_check(ABTest.bucket("s", unit) == ABTest.bucket("s", unit), "same input, same bucket")
		var b: int = ABTest.bucket("s", unit)
		_check(b >= 0 and b < ABTest.BUCKETS, "bucket in range")


## Pearson chi-square, 1 df, 50/50: the 0.999 quantile is 10.83 (a fair split fails 1 time in 1000).
## A second salt must split the same units independently (2x2 table, also 1 df).
func _test_split_is_fair() -> void:
	var variants: Dictionary = {&"a": {"weight": 1.0}, &"b": {"weight": 1.0}}
	var counts: Dictionary = {&"a": 0, &"b": 0}
	var table: Dictionary = {}
	for i: int in N_UNITS:
		var unit: String = ABTest.new_random_id()
		var arm: StringName = ABTest.variant_for_bucket(variants, ABTest.bucket("exp1", unit))
		var arm2: StringName = ABTest.variant_for_bucket(variants, ABTest.bucket("exp2", unit))
		counts[arm] += 1
		var key: String = String(arm) + String(arm2)
		table[key] = int(table.get(key, 0)) + 1
	var expected: float = N_UNITS / 2.0
	var chi2: float = 0.0
	for arm: StringName in counts:
		chi2 += pow(counts[arm] - expected, 2.0) / expected
	print("split a=%d b=%d chi2=%.3f" % [counts[&"a"], counts[&"b"], chi2])
	_check(chi2 < 10.83, "50/50 split is fair (chi2 %.2f)" % chi2)
	var chi2_ind: float = 0.0
	for key: String in ["aa", "ab", "ba", "bb"]:
		var e: float = N_UNITS / 4.0
		chi2_ind += pow(int(table.get(key, 0)) - e, 2.0) / e
	# Four cells, three df under full uniformity: the 0.999 quantile is 16.27.
	print("independence of two salts chi2=%.3f" % chi2_ind)
	_check(chi2_ind < 16.27, "two salts split independently (chi2 %.2f)" % chi2_ind)


func _test_weights() -> void:
	var variants: Dictionary = {&"b": {"weight": 3.0}, &"a": {"weight": 1.0}}
	# Sorted by name: a owns buckets 0..2499, b owns 2500..9999.
	_check(ABTest.variant_for_bucket(variants, 0) == &"a", "weight: bucket 0 -> a")
	_check(ABTest.variant_for_bucket(variants, 2499) == &"a", "weight: bucket 2499 -> a")
	_check(ABTest.variant_for_bucket(variants, 2500) == &"b", "weight: bucket 2500 -> b")
	_check(ABTest.variant_for_bucket(variants, 9999) == &"b", "weight: bucket 9999 -> b")


func _test_override_and_logging() -> void:
	DirAccess.make_dir_recursive_absolute(LOG_PATH.get_base_dir())
	DirAccess.remove_absolute(LOG_PATH)
	ABTest.log_path = LOG_PATH
	ABTest.log_enabled = true
	ABTest.reset_for_tests("11111111111111111111111111111111", "22222222222222222222222222222222")
	var first: StringName = ABTest.get_variant(ABConfig.MENU_EXPERIMENT)
	_check(first == ABTest.get_variant(ABConfig.MENU_EXPERIMENT), "arm is fixed for the launch")
	var config: Dictionary = ABConfig.EXPERIMENTS[ABConfig.MENU_EXPERIMENT]
	# A disabled experiment (the test is over) gives everyone its control arm and logs no assignment.
	var enabled: bool = config.get("enabled", true)
	var expected: StringName = ABTest.variant_for_bucket(config["variants"],
		ABTest.bucket(config["salt"], "11111111111111111111111111111111")) if enabled else config["control"]
	_check(first == expected, "unit=session hashes the session id" if enabled else "disabled: the control arm")
	ABTest.log_exposure(ABConfig.MENU_EXPERIMENT, {"scene": "x"})
	ABTest.log_event(&"menu_click", {"button": "host"})

	ABTest.reset_for_tests("33333333333333333333333333333333", "22222222222222222222222222222222")
	ABTest.set_override_for_tests(ABConfig.MENU_EXPERIMENT, &"design3")
	_check(ABTest.get_variant(ABConfig.MENU_EXPERIMENT) == &"design3", "override forces the arm")

	var lines: PackedStringArray = FileAccess.get_file_as_string(LOG_PATH).strip_edges().split("\n")
	var want: Array[String] = ["exposure", "menu_click"]
	if enabled:
		want = ["assignment", "exposure", "menu_click", "assignment"]
	_check(lines.size() == want.size(), "%d events logged (got %d)" % [want.size(), lines.size()])
	var events: Array[String] = []
	for line: String in lines:
		var parsed: Variant = JSON.parse_string(line)
		_check(parsed is Dictionary, "every line is a JSON object")
		if parsed is Dictionary:
			var record: Dictionary = parsed
			for key: String in ["schema", "ts", "t", "event", "install_id", "session_id", "arms", "props"]:
				_check(record.has(key), "field %s present" % key)
			events.append(String(record.get("event", "")))
	_check(events == want, "event order %s" % [events])
	if enabled:
		var last: Dictionary = JSON.parse_string(lines[lines.size() - 1])
		_check(bool(last["props"]["forced"]), "a forced arm is marked forced")


func _test_router() -> void:
	await get_tree().process_frame  # the root is busy while _ready runs
	ABTest.reset_for_tests("44444444444444444444444444444444", "22222222222222222222222222222222")
	var before: int = FileAccess.get_file_as_string(LOG_PATH).strip_edges().split("\n").size()
	var telemetry := ABTelemetry.new()
	get_tree().root.add_child(telemetry)
	var router: Node = (load(Net.MENU_SCENE) as PackedScene).instantiate()
	# The router replaces the current scene with the menu: make the router current, so this test
	# (also a child of the root) survives.
	get_tree().root.add_child(router)
	get_tree().current_scene = router
	for i: int in 10:
		await get_tree().process_frame
	var lines: PackedStringArray = FileAccess.get_file_as_string(LOG_PATH).strip_edges().split("\n")
	var exposures: int = 0
	for i: int in range(before, lines.size()):
		var record: Dictionary = JSON.parse_string(lines[i])
		if record["event"] == "exposure":
			exposures += 1
			_check(String(record["props"]["scene"]).ends_with(".tscn"), "exposure names the scene")
	_check(exposures == 1, "the router logs one exposure (got %d)" % exposures)
	var scene: Node = get_tree().current_scene
	var expected: String = ABTest.get_variant_scene(ABConfig.MENU_EXPERIMENT)
	_check(scene != null and scene.scene_file_path == expected,
		"the router opened this launch's arm %s (%s)" % [expected, scene])
	# Conversion: Local Game opens a match; the telemetry logs match_started with the time since the menu.
	if scene != null and scene.has_method("_on_local_pressed"):
		scene.call("_on_local_pressed")
		for i: int in 10:
			await get_tree().process_frame
		lines = FileAccess.get_file_as_string(LOG_PATH).strip_edges().split("\n")
		var last: Dictionary = JSON.parse_string(lines[lines.size() - 1])
		_check(last["event"] == "match_started", "match_started logged (got %s)" % last["event"])
		_check(last["props"]["mode"] == "local", "match mode local")
		_check(float(last["props"]["since_first_exposure"]) >= 0.0, "time from menu to match logged")
		_check(int(last["props"]["menu_shown"]) == 1, "menu shown once before the match")
	telemetry.queue_free()


func _finish() -> void:
	ABTest.log_enabled = false
	DirAccess.remove_absolute(LOG_PATH)
	if _failures.is_empty():
		print("AB TEST: PASS")
	else:
		print("AB TEST: FAIL (%d)" % _failures.size())
	get_tree().quit(0 if _failures.is_empty() else 1)
