class_name PlayerProfile
extends RefCounted
## The player's chosen name. The menus have a name field (both designs); the name is saved on this computer
## (`user://profile.cfg`), sent to the other computer when a network session starts (`Net`), and shown in the HUD
## (`TopBarView`), the round intro and the result strip (`SeriesHud`, `MatchSeries.player_name()`).
## The font of the HUD (Silkscreen) has no accented letters, so `get_display_name()` turns č ć š ž đ into c c s z dj.

const MAX_LENGTH: int = 12
const DEFAULT_NAME: String = "Player"
const FILE_PATH: String = "user://profile.cfg"
const MAP := {
	"č": "c", "ć": "c", "š": "s", "ž": "z", "đ": "dj",
	"Č": "C", "Ć": "C", "Š": "S", "Ž": "Z", "Đ": "Dj",
}

## Tests turn this off so they do not overwrite the real player's saved name.
static var persist: bool = true
static var _name: String = ""
static var _loaded: bool = false
## The other player's name (network games); empty when unknown.
static var _rival: String = ""


## Trim, drop control characters, collapse spaces, cut to MAX_LENGTH. Can return "".
static func sanitize(text: String) -> String:
	var cleaned: String = ""
	for i in text.length():
		var ch: String = text.substr(i, 1)
		if ch.unicode_at(0) < 32 or ch.unicode_at(0) == 127:
			continue
		cleaned += ch
	cleaned = cleaned.strip_edges()
	while cleaned.contains("  "):
		cleaned = cleaned.replace("  ", " ")
	return cleaned.substr(0, MAX_LENGTH).strip_edges()


## What the player typed (what the field shows). Empty = not chosen.
static func get_player_name() -> String:
	_load()
	return _name


## Save the name (sanitized). Pass "" to clear it.
static func set_player_name(text: String) -> void:
	_load()
	var cleaned: String = sanitize(text)
	if cleaned == _name:
		return
	_name = cleaned
	if not persist:
		return
	var config := ConfigFile.new()
	config.set_value("player", "name", _name)
	config.save(FILE_PATH)


## The name as the HUD writes it: upper case, plain letters, "PLAYER" when the player chose none.
static func get_display_name() -> String:
	return to_display(get_player_name(), DEFAULT_NAME)


## The other player's name for the HUD ("" when we do not know it).
static func get_rival_name() -> String:
	return to_display(_rival, "")


## Set by `Net` when the other computer sends its name (and cleared when the session ends).
static func set_rival_name(text: String) -> void:
	_rival = sanitize(text)


static func to_display(text: String, fallback: String) -> String:
	var cleaned: String = sanitize(text)
	if cleaned == "":
		cleaned = fallback
	for key: String in MAP:
		cleaned = cleaned.replace(key, MAP[key])
	return cleaned.to_upper()


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var config := ConfigFile.new()
	if config.load(FILE_PATH) == OK:
		_name = sanitize(str(config.get_value("player", "name", "")))
