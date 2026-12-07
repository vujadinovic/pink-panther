class_name UiSettings
extends RefCounted
## Player settings from the Settings screen, saved in user://settings.cfg: master volume, full
## screen, reduce motion, the last host IP typed (Join) and the port (Advanced). The player's name
## stays in PlayerProfile (user://profile.cfg). Tests set `persist = false`.
## apply() sets the volume and the window mode; the menu calls it when it opens.

const FILE_PATH: String = "user://settings.cfg"
const SECTION: String = "settings"
## Same as Net.DEFAULT_PORT (not referenced: tools run without autoloads).
const DEFAULT_PORT: int = 7777

static var persist: bool = true
static var _loaded: bool = false
static var _values: Dictionary = {
	"volume": 1.0,
	"fullscreen": false,
	"reduce_motion": false,
	"last_ip": "",
	"port": 0,
}


static func get_volume() -> float:
	_load()
	return float(_values["volume"])


## 0..1, linear. Applied at once to the Master bus.
static func set_volume(value: float) -> void:
	_store("volume", clampf(value, 0.0, 1.0))
	_apply_volume()


static func get_fullscreen() -> bool:
	_load()
	return bool(_values["fullscreen"])


static func set_fullscreen(value: bool) -> void:
	_store("fullscreen", value)
	_apply_window()


static func get_reduce_motion() -> bool:
	_load()
	return bool(_values["reduce_motion"])


static func set_reduce_motion(value: bool) -> void:
	_store("reduce_motion", value)


## The last host IP typed in Join ("" = none yet).
static func get_last_ip() -> String:
	_load()
	return String(_values["last_ip"])


static func set_last_ip(ip: String) -> void:
	_store("last_ip", ip.strip_edges())


## The port for Host / Join (Net.DEFAULT_PORT unless changed under Advanced).
static func get_port() -> int:
	_load()
	var port: int = int(_values["port"])
	return port if port > 0 and port < 65536 else DEFAULT_PORT


static func set_port(port: int) -> void:
	_store("port", port if port > 0 and port < 65536 else 0)


static func apply() -> void:
	_load()
	_apply_volume()
	_apply_window()


## Forget everything (tests).
static func reset_memory() -> void:
	_loaded = true
	_values = {"volume": 1.0, "fullscreen": false, "reduce_motion": false, "last_ip": "", "port": 0}


static func _apply_volume() -> void:
	var bus: int = AudioServer.get_bus_index(&"Master")
	if bus < 0:
		return
	var volume: float = get_volume()
	AudioServer.set_bus_mute(bus, volume <= 0.001)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, 0.001)))


static func _apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var want_full: bool = get_fullscreen()
	var mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	var is_full: bool = mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if want_full and not is_full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not want_full and is_full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


static func _store(key: String, value: Variant) -> void:
	_load()
	_values[key] = value
	if not persist:
		return
	var config := ConfigFile.new()
	for k: String in _values:
		config.set_value(SECTION, k, _values[k])
	config.save(FILE_PATH)


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	if not persist:
		return
	var config := ConfigFile.new()
	if config.load(FILE_PATH) != OK:
		return
	for k: String in _values:
		if config.has_section_key(SECTION, k):
			_values[k] = config.get_value(SECTION, k)
