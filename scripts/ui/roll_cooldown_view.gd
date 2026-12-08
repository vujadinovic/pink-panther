class_name RollCooldownView
extends Control
## The roll's cooldown in the HUD: a small icon to the left of the ability slots with a cooldown sweep, the
## seconds left and the roll key on a key cap (SPACE, or R-SHIFT for the arrow-keys player on one computer).
## Same look as the ability slots (AbilitySlotView): a PAPER box, an INK clock sweep, an INK_SOFT veil with a DANGER
## slash while the character is rooted (a roll cannot start then).
## The roll is a base action of the character (Character.request_roll), not an ability slot, so it has no
## Ability to bind: this view reads the character's roll timers.

const ROLL_ICON: Texture2D = preload("res://assets/ui/roll_icon.png")
## The icon is 32x32 pixel art drawn at exactly 2x (nearest filter).
const ICON_SIZE: float = 64.0
const BOX_SIZE: float = 72.0
const S_SECONDS: int = 30
const S_CAPTION: int = UiPalette.SIZE_CAPTION
## Seconds the box flashes red after a press that did nothing (cooldown, rooted).
const FLASH_TIME: float = 0.25

var _character: Character
var _clock: float = 0.0
var _flash_left: float = 0.0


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


## Seconds until the action can be used again (0 = ready).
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


## True while the action is running.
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
		action = "p2_" + action_name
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


func _is_rooted() -> bool:
	return is_instance_valid(_character) and MatchState.phase == MatchTypes.Phase.PLAYING \
			and MatchState.get_effect_flag(_character.role, MatchTypes.PARAM_ROOTED)


func _draw() -> void:
	var black: Font = UiPalette.font(&"black")
	var box := Rect2(0.0, 0.0, BOX_SIZE, BOX_SIZE)
	var inner := box.grow(-UiPalette.OUTLINE)
	TopBarView.draw_box(self, box, UiPalette.PAPER)
	var ratio: float = get_cooldown_ratio()
	if ratio > 0.0:
		draw_rect(inner, UiPalette.INK)
	draw_texture_rect(_get_icon(), Rect2((BOX_SIZE - ICON_SIZE) * 0.5, (BOX_SIZE - ICON_SIZE) * 0.5, ICON_SIZE, ICON_SIZE),
			false, Color(UiPalette.PAPER, 0.45 if ratio > 0.0 else 1.0))
	if ratio > 0.0:
		# The same clock sweep as the ability slots: the dark part shrinks clockwise from 12 o'clock.
		_draw_sweep(inner, ratio)
	if _is_rooted():
		draw_rect(inner, Color(UiPalette.INK_SOFT, 0.75))
		draw_line(inner.position + Vector2(6.0, 6.0), inner.end - Vector2(6.0, 6.0), UiPalette.INK, 12.0)
		draw_line(inner.position + Vector2(6.0, 6.0), inner.end - Vector2(6.0, 6.0), UiPalette.DANGER, 6.0)
	if ratio > 0.0:
		var titan: Font = UiPalette.font(&"display")
		var seconds: String = "%.1f" % get_cooldown_left()
		var seconds_w: float = titan.get_string_size(seconds, HORIZONTAL_ALIGNMENT_LEFT, -1, S_SECONDS).x
		TopBarView.draw_text(self, titan, Vector2((BOX_SIZE - seconds_w) * 0.5, BOX_SIZE * 0.5 + 10.0), seconds, S_SECONDS, UiPalette.PAPER, 8)
	if _is_active():
		# Running: a bright amber frame that flickers.
		var flicker: float = 0.7 + 0.3 * sin(_clock * 30.0)
		draw_rect(box.grow(3.0), Color(UiPalette.AMBER, flicker), false, 5.0)
	if _flash_left > 0.0:
		draw_rect(inner, Color(UiPalette.DANGER, 0.6 * _flash_left / FLASH_TIME))
	# The key on a key cap over the bottom edge, the name of the action on a small plate under the box.
	var key_label: String = get_key_label(_character, _get_action_name()) if is_instance_valid(_character) else ""
	if key_label != "":
		var label_w: float = black.get_string_size(key_label, HORIZONTAL_ALIGNMENT_LEFT, -1, S_CAPTION).x
		var key_w: float = maxf(label_w + UiPalette.L, 40.0)
		var key := Rect2((BOX_SIZE - key_w) * 0.5, BOX_SIZE - 18.0, key_w, 32.0)
		TopBarView.draw_box(self, key, UiPalette.PAPER, UiPalette.INK, 3, UiPalette.R_SM, 3.0, UiPalette.LINE)
		TopBarView.draw_text(self, black, Vector2(key.position.x + (key_w - label_w) * 0.5,
				TopBarView.baseline_for(black, S_CAPTION, key.get_center().y - 1.0)), key_label, S_CAPTION, UiPalette.INK)
	var caption: String = _get_caption()
	var caption_w: float = black.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, S_CAPTION).x
	var plate := Rect2((BOX_SIZE - caption_w) * 0.5 - UiPalette.S, BOX_SIZE + 22.0, caption_w + UiPalette.M, 30.0)
	TopBarView.draw_box(self, plate, UiPalette.PLATE, UiPalette.INK, 3, UiPalette.R_SM, 0.0)
	TopBarView.draw_text(self, black, Vector2(plate.position.x + (plate.size.x - caption_w) * 0.5,
			TopBarView.baseline_for(black, S_CAPTION, plate.get_center().y)), caption, S_CAPTION, UiPalette.PAPER)


## The clock sweep: INK over the part of `rect` that is still cooling, shrinking clockwise from 12 o'clock.
func _draw_sweep(rect: Rect2, ratio: float) -> void:
	var center: Vector2 = rect.get_center()
	var half: float = rect.size.x * 0.5
	var start: float = (1.0 - ratio) * TAU
	var points := PackedVector2Array([center, _square_point(center, half, start)])
	for corner: float in [PI * 0.25, PI * 0.75, PI * 1.25, PI * 1.75]:
		if corner > start:
			points.append(_square_point(center, half, corner))
	points.append(_square_point(center, half, TAU))
	if points.size() >= 3:
		draw_colored_polygon(points, Color(UiPalette.INK, 0.35 if _is_active() else 0.7))


## The point of the square (half-size `half` around `center`) in the direction `angle` (0 = up, clockwise).
static func _square_point(center: Vector2, half: float, angle: float) -> Vector2:
	var dir := Vector2(sin(angle), -cos(angle))
	return center + dir * (half / maxf(absf(dir.x), absf(dir.y)))
