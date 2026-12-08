class_name ABTest
extends RefCounted
## A/B test engine: who gets which arm (assignment), and what happened (event log).
##
## Assignment is a deterministic hash, not randi():
##     bucket = int(first 8 hex digits of sha256(salt + ":" + unit_id)) mod 10000
##     arm    = the first arm (sorted by name) whose cumulative weight share * 10000 > bucket
## The same (salt, unit_id) always gives the same arm, on every computer and Godot version, so the
## analysis can recompute every assignment from the log and check it (tools/ab/abstats.py does).
## unit_id is the session id (a new random id every launch) or the install id (one per computer),
## see ABConfig.
##
## The log is JSON Lines, one event per line, appended and closed at once (a crash loses nothing):
##     user://ab/ab_events_<install id>.jsonl
## Linux:   ~/.local/share/godot/app_userdata/Pink Heist MP/ab/
## Windows: %APPDATA%\Godot\app_userdata\Pink Heist MP\ab\
## Copy these files from every playtest computer into one folder and run tools/ab/analyze.py.
##
## Command line (after `--`):
##     ab_menu_design=design2   force an arm (the events say forced=true; the analysis drops them)
##     ab_off                   every experiment gives its control arm, nothing is logged
##     ab_log                   log even in a headless run (headless runs do not log by default,
##                              so the verify commands and tests never pollute the data)
##
## Other scenes only need: get_variant(), get_variant_scene(), log_event(). Menu designs may log
## their own clicks: ABTest.log_event(&"menu_click", {"button": "host"}).

const SCHEMA_VERSION: int = 1
const BUCKETS: int = 10000
const LOG_DIR: String = "user://ab/"
const INSTALL_ID_FILE: String = "user://ab/install_id.txt"

## Writes events when true. Decided in ensure_started(); tests set it themselves.
static var log_enabled: bool = false
## The log file; "" = the default path for this install. Tests point it somewhere else.
static var log_path: String = ""

static var _started: bool = false
static var _install_id: String = ""
static var _session_id: String = ""
static var _assignments: Dictionary = {}  # experiment id -> { variant, bucket, forced, version }
static var _exposures: Dictionary = {}  # experiment id -> number of times shown
static var _overrides: Dictionary = {}  # experiment id -> forced variant (command line)
static var _all_off: bool = false


## Once per launch (safe to call again): ids, command line, logging, the telemetry node.
static func ensure_started() -> void:
	if _started:
		return
	_started = true
	_session_id = new_random_id()
	_install_id = _load_or_create_install_id()
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_all_off = "ab_off" in args
	for arg: String in args:
		if arg.begins_with("ab_") and "=" in arg:
			var key: String = arg.get_slice("=", 0).trim_prefix("ab_")
			_overrides[StringName(key)] = StringName(arg.get_slice("=", 1))
	var headless: bool = DisplayServer.get_name() == "headless"
	log_enabled = not _all_off and (not headless or "ab_log" in args)
	if not log_enabled:
		return
	log_event(&"session_start", {
		"build": "debug" if OS.is_debug_build() else "release",
		"platform": OS.get_name(),
		"godot": Engine.get_version_info()["string"],
		"locale": OS.get_locale_language(),
		"args": " ".join(args),
	})
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.root.add_child.call_deferred(ABTelemetry.new())


## The arm of an experiment for this launch (decided on the first call, then fixed).
static func get_variant(experiment_id: StringName) -> StringName:
	ensure_started()
	if _assignments.has(experiment_id):
		return _assignments[experiment_id]["variant"]
	var config: Dictionary = ABConfig.EXPERIMENTS.get(experiment_id, {})
	if config.is_empty():
		push_warning("ABTest: unknown experiment %s" % experiment_id)
		return &""
	var unit_id: String = _install_id if config.get("unit", &"session") == &"install" else _session_id
	var bucket_value: int = bucket(String(config["salt"]), unit_id)
	var variant: StringName = variant_for_bucket(config["variants"], bucket_value)
	var forced: bool = false
	if _all_off:
		variant = config["control"]
		forced = true
	elif _overrides.has(experiment_id) and config["variants"].has(_overrides[experiment_id]):
		# Also for a disabled experiment: a developer can still open an old arm.
		variant = _overrides[experiment_id]
		forced = true
	elif not config.get("enabled", true):
		variant = config["control"]
		forced = true
	_assignments[experiment_id] = {
		"variant": variant, "bucket": bucket_value, "forced": forced, "version": config["version"],
	}
	if config.get("enabled", true):
		log_event(&"assignment", {
			"experiment": String(experiment_id),
			"version": config["version"],
			"unit": String(config.get("unit", &"session")),
			"bucket": bucket_value,
			"forced": forced,
		})
	return variant


## The scene of this launch's arm (the control arm's scene if the arm has none).
static func get_variant_scene(experiment_id: StringName) -> String:
	var config: Dictionary = ABConfig.EXPERIMENTS.get(experiment_id, {})
	if config.is_empty():
		return ""
	var arm: Dictionary = config["variants"].get(get_variant(experiment_id), {})
	if not arm.has("scene"):
		arm = config["variants"][config["control"]]
	return String(arm["scene"])


## Call when the arm is really on screen (not when it is assigned): only people who saw the arm count.
static func log_exposure(experiment_id: StringName, extra: Dictionary = {}) -> void:
	var count: int = int(_exposures.get(experiment_id, 0)) + 1
	_exposures[experiment_id] = count
	var props: Dictionary = {"experiment": String(experiment_id), "n": count}
	props.merge(extra)
	log_event(&"exposure", props)
	if count == 1:
		var tree := Engine.get_main_loop() as SceneTree
		var telemetry := tree.root.get_node_or_null("ABTelemetry") as ABTelemetry if tree != null else null
		if telemetry != null:
			telemetry.note_exposure()


## How many times an experiment's arm was shown in this launch.
static func get_exposure_count(experiment_id: StringName) -> int:
	return int(_exposures.get(experiment_id, 0))


## Append one event. Every event carries the ids and all arms of this launch, so any event can be
## split by arm without joining tables.
static func log_event(event: StringName, props: Dictionary = {}) -> void:
	if not log_enabled:
		return
	var arms: Dictionary = {}
	for experiment_id: StringName in _assignments:
		arms[String(experiment_id)] = String(_assignments[experiment_id]["variant"])
	var record: Dictionary = {
		"schema": SCHEMA_VERSION,
		"ts": Time.get_unix_time_from_system(),
		"t": Time.get_ticks_msec() / 1000.0,
		"event": String(event),
		"install_id": _install_id,
		"session_id": _session_id,
		"arms": arms,
		"props": props,
	}
	var path: String = get_log_path()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file: FileAccess = FileAccess.open(path, FileAccess.READ_WRITE)
	if file == null:
		file = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("ABTest: cannot write %s" % path)
		return
	file.seek_end()
	file.store_line(JSON.stringify(record))
	file.close()


static func get_log_path() -> String:
	if log_path != "":
		return log_path
	return LOG_DIR + "ab_events_%s.jsonl" % _install_id.substr(0, 8)


static func get_session_id() -> String:
	return _session_id


static func get_install_id() -> String:
	return _install_id


# --- Pure functions (the analysis mirrors these exactly) -----------------------

## 0..BUCKETS-1 from sha256(salt:unit_id). Uniform for any unit_id; independent across salts.
static func bucket(salt: String, unit_id: String) -> int:
	var digest: String = (salt + ":" + unit_id).sha256_text()
	return digest.substr(0, 8).hex_to_int() % BUCKETS


## The arm for a bucket: arms sorted by name, each owns a share of the buckets equal to its weight.
static func variant_for_bucket(variants: Dictionary, bucket_value: int) -> StringName:
	var names: Array = variants.keys()
	names.sort_custom(func(a: Variant, b: Variant) -> bool: return String(a) < String(b))
	var total: float = 0.0
	for name: Variant in names:
		total += float(variants[name]["weight"])
	var cumulative: float = 0.0
	for name: Variant in names:
		cumulative += float(variants[name]["weight"])
		if float(bucket_value) < cumulative / total * BUCKETS:
			return StringName(name)
	return StringName(names[names.size() - 1])


## 128 random bits as 32 hex digits (Crypto uses the OS's secure random source).
static func new_random_id() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()


# --- Test hooks -----------------------------------------------------------------

## Tests only: forget the launch state (ids, arms, exposures). The next call starts again.
static func reset_for_tests(session_id: String, install_id: String) -> void:
	_started = true
	_session_id = session_id
	_install_id = install_id
	_assignments.clear()
	_exposures.clear()
	_overrides.clear()
	_all_off = false


static func set_override_for_tests(experiment_id: StringName, variant: StringName) -> void:
	_overrides[experiment_id] = variant


static func _load_or_create_install_id() -> String:
	if FileAccess.file_exists(INSTALL_ID_FILE):
		var saved: String = FileAccess.get_file_as_string(INSTALL_ID_FILE).strip_edges()
		if saved.length() == 32:
			return saved
	var id: String = new_random_id()
	DirAccess.make_dir_recursive_absolute(LOG_DIR)
	var file: FileAccess = FileAccess.open(INSTALL_ID_FILE, FileAccess.WRITE)
	if file != null:
		file.store_string(id)
		file.close()
	return id
