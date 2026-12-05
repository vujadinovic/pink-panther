class_name PaymentStore
extends RefCounted
## What this computer knows about payments: its customer id, the payment server's address and the maps
## the server said are unlocked (a cache in user://payments.cfg). The server decides; this is only its
## last answer, so the game also works while the server is down.
## Contract with the menus (part C): docs/payten/plan/UGOVOR.md, section 7.
##
## Another server: `godot -- pay_server=http://192.168.1.10:8765`, or the key `server_url` in section
## `[payments]` of user://payments.cfg (edit the file while the game is closed). The command line wins.

const FILE_PATH: String = "user://payments.cfg"
const DEFAULT_SERVER_URL: String = "http://127.0.0.1:8765"
## Command line after `--`: `pay_server=http://192.168.1.10:8765` picks another server.
const CMDLINE_SERVER_PREFIX: String = "pay_server="
const _SECTION: String = "payments"
const _ID_BYTES: int = 16

## Tests set this to false: nothing is read from or written to FILE_PATH, the state lives in memory only.
static var persist: bool = true
static var _loaded: bool = false
static var _customer_id: String = ""
static var _unlocked: PackedStringArray = PackedStringArray()
## `server_url` from the file ("" when the file has none).
static var _file_server_url: String = ""


## This computer's customer id: 32 lowercase hex characters, made once and saved.
static func get_customer_id() -> String:
	_load()
	if not _is_customer_id(_customer_id):
		_customer_id = Crypto.new().generate_random_bytes(_ID_BYTES).hex_encode()
		_save()
	return _customer_id


## The server's base URL, without a trailing slash: command line, then FILE_PATH, then DEFAULT_SERVER_URL.
static func get_server_url() -> String:
	_load()
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(CMDLINE_SERVER_PREFIX):
			var from_cmdline: String = _clean_url(argument.trim_prefix(CMDLINE_SERVER_PREFIX))
			if from_cmdline != "":
				return from_cmdline
	if _file_server_url != "":
		return _file_server_url
	return DEFAULT_SERVER_URL


## True when the server said this map is unlocked on this computer (cached).
static func is_unlocked(map_id: String) -> bool:
	_load()
	return _unlocked.has(map_id)


## Every unlocked map id (cached).
static func get_unlocked_maps() -> PackedStringArray:
	_load()
	return _unlocked.duplicate()


## Add one map (a paid order). Saves when `persist`.
static func mark_unlocked(map_id: String) -> void:
	get_customer_id()
	if map_id == "" or _unlocked.has(map_id):
		return
	_unlocked.append(map_id)
	_save()


## Replace the whole list with the server's answer. Saves when `persist`.
static func set_unlocked_maps(map_ids: PackedStringArray) -> void:
	get_customer_id()
	var cleaned := PackedStringArray()
	for map_id: String in map_ids:
		if map_id != "" and not cleaned.has(map_id):
			cleaned.append(map_id)
	_unlocked = cleaned
	_save()


## Tests: forget everything in memory (the next call starts empty, or reads FILE_PATH again when `persist`).
static func reset_memory() -> void:
	_loaded = false
	_customer_id = ""
	_unlocked = PackedStringArray()
	_file_server_url = ""


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	if not persist:
		return
	var config := ConfigFile.new()
	if config.load(FILE_PATH) != OK:
		return
	_customer_id = str(config.get_value(_SECTION, "customer_id", ""))
	_file_server_url = _clean_url(str(config.get_value(_SECTION, "server_url", "")))
	var saved: Variant = config.get_value(_SECTION, "unlocked_maps", PackedStringArray())
	if saved is PackedStringArray or saved is Array:
		for map_id: Variant in saved:
			if not _unlocked.has(str(map_id)):
				_unlocked.append(str(map_id))


static func _save() -> void:
	if not persist:
		return
	var config := ConfigFile.new()
	config.set_value(_SECTION, "customer_id", _customer_id)
	config.set_value(_SECTION, "unlocked_maps", _unlocked)
	if _file_server_url != "":
		config.set_value(_SECTION, "server_url", _file_server_url)
	config.save(FILE_PATH)


static func _clean_url(url: String) -> String:
	return url.strip_edges().rstrip("/")


static func _is_customer_id(id: String) -> bool:
	return id.length() == _ID_BYTES * 2 and id.is_valid_hex_number() and id == id.to_lower()
