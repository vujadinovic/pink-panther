class_name RollCooldownView
extends Control
## The roll's cooldown in the HUD: a small icon to the left of the ability slots with a cooldown sweep, the
## seconds left and the roll key under it (SPACE, or R-SHIFT for the arrow-keys player on one computer).
## BoostCooldownView (Clouseau's boost) is the same view with another icon, timers and key.
## The roll is a base action of the character (Character.request_roll), not an ability slot, so it has no
## Ability to bind: this view reads the character's roll timers.

const ROLL_ICON: Texture2D = preload("res://assets/ui/roll_icon.png")
## The icon is 32x32 pixel art drawn at exactly 2x (nearest filter).
const ICON_SIZE: float = 64.0
const BOX_SIZE: float = 72.0
const OUTLINE_COLOR := Color("1b1020")
const BOX_COLOR := Color(0.08, 0.05, 0.12, 0.85)
const READY_GLOW := Color("ff4fa8")
## Seconds the box flashes red after a press that did nothing (cooldown, rooted).
const FLASH_TIME: float = 0.25

var _character: Character
var _clock: float = 0.0
var _flash_left: float = 0.0
var _last_wait: float = 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(BOX_SIZE, BOX_SIZE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Show the roll of this character.
func bind(character: Character) -> void:
	_character = character
	queue_redraw()


func _process(delta: float) -> void:
	_clock += delta
	_flash_left = maxf(_flash_left - delta, 0.0)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	# A roll press while it is cooling down: flash the box (the same feedback the ability slots give).
	if not is_instance_valid(_character) or not _character.is_locally_controlled():
		return
	for action: String in ["p1_roll", "p2_roll"]:
		if event.is_action_pressed(action) and _character.get_roll_cooldown_left() > 0.0:
			_flash_left = FLASH_TIME
			return


## Seconds from the start of a roll until the next one can start.
func get_total_time() -> float:
	if not is_instance_valid(_character):
		return 1.0
	return maxf(_character.roll_duration + _character.roll_cooldown, 0.001)


## Seconds until the action can be used again (0 = ready). Overridden by the boost view.
func get_cooldown_left() -> float:
	if not is_instance_valid(_character):
		return 0.0
	return _character.get_roll_cooldown_left()


## 1 = just used, 0 = ready.
func get_cooldown_ratio() -> float:
	return clampf(get_cooldown_left() / get_total_time(), 0.0, 1.0)


func _get_icon() -> Texture2D:
	return ROLL_ICON


func _get_caption() -> String:
	return "ROLL"


## The input actions (without the p1_ / p2_ prefix) that use this action.
func _get_action_name() -> String:
	return "roll"


## True while the action is running (the boost glows while it lasts).
func _is_active() -> bool:
	return false


## The roll key as the HUD writes it.
## (`character` is untyped: a freed character may still be passed while a round changes.)
static func get_key_label(character: Variant, action_name: String = "roll") -> String:
	var prefix: String = "p1_"
	var keyboard: LocalKeyboardInput = null
	if is_instance_valid(character):
		keyboard = (character as Character).input as LocalKeyboardInput
	if keyboard != null and keyboard.action_set == "p2":
		prefix = "p2_"
	var action: String = prefix + action_name
	if not InputMap.has_action(action):
		action = "p2_" + action_name  # the boost has p2_ (Enter) always; p1_ only when WASD plays Clouseau
	if not InputMap.has_action(action):
		return ""
	for event: InputEvent in InputMap.action_get_events(action):
		var key := event as InputEventKey
		if key == null:
			continue
		match key.physical_keycode:
			KEY_SPACE:
				return "SPACE"
			KEY_SHIFT:
				return "R-SHIFT" if key.location == KEY_LOCATION_RIGHT else ("L-SHIFT" if key.location == KEY_LOCATION_LEFT else "SHIFT")
			KEY_KP_ENTER:
				return "NUM ENTER"
		return OS.get_keycode_string(key.physical_keycode).to_upper()
	return ""


func _draw() -> void:
	var box := Rect2(0.0, 0.0, BOX_SIZE, BOX_SIZE)
	draw_rect(box, BOX_COLOR)
	var margin: float = (BOX_SIZE - ICON_SIZE) * 0.5
	draw_texture_rect(_get_icon(), Rect2(margin, margin, ICON_SIZE, ICON_SIZE), false)
	var ratio: float = get_cooldown_ratio()
	if ratio > 0.0:
		# The same sweep as the ability slots: the dark part shrinks from the top as the cooldown runs out.
		draw_rect(Rect2(0.0, 0.0, BOX_SIZE, BOX_SIZE * ratio), Color(0.0, 0.0, 0.0, 0.35 if _is_active() else 0.65))
		_text("%.1f" % get_cooldown_left(), BOX_SIZE * 0.62, 27, Color.WHITE)
	elif _is_active():
		pass
	else:
		# Ready: a soft pink pulse around the box.
		var pulse: float = 0.5 + 0.5 * sin(_clock * 4.0)
		draw_rect(box.grow(2.0), Color(READY_GLOW, 0.25 + 0.35 * pulse), false, 4.0)
	if _is_active():
		# Running: a bright amber frame that flickers.
		var flicker: float = 0.7 + 0.3 * sin(_clock * 30.0)
		draw_rect(box.grow(3.0), Color(Color("ffb52e"), flicker), false, 5.0)
	if _flash_left > 0.0:
		draw_rect(box, Color(1.0, 0.2, 0.2, 0.6 * _flash_left / FLASH_TIME))
	draw_rect(box, OUTLINE_COLOR, false, 4.0)
	_text(get_key_label(_character, _get_action_name()) if is_instance_valid(_character) else "", BOX_SIZE + 24.0, 22, Color.WHITE)
	_text(_get_caption(), BOX_SIZE + 47.0, 18, Color(1.0, 1.0, 1.0, 0.75))


## Centered text with its baseline at `baseline`.
func _text(text: String, baseline: float, font_size: int, color: Color) -> void:
	if text == "":
		return
	var font: Font = ThemeDB.fallback_font
	var origin := Vector2(-BOX_SIZE * 0.5, baseline)
	draw_string_outline(font, origin, text, HORIZONTAL_ALIGNMENT_CENTER, BOX_SIZE * 2.0, font_size, 8, OUTLINE_COLOR)
	draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_CENTER, BOX_SIZE * 2.0, font_size, color)
