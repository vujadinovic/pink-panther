extends Control
## One ability slot in the HUD: color or icon, cooldown overlay, key label, name.

## The icons are 32x32 pixel art, drawn at 3.5x (112 px, nearest filter): a pixel is 3 or 4 screen pixels wide.
const BOX_SIZE: float = 112.0
const FLASH_TIME: float = 0.25
const OUTLINE_COLOR := Color("1b1020")
const BOX_COLOR := Color(0.08, 0.05, 0.12, 0.85)

var _character: Character
var _slot: int = 0
var _flash_left: float = 0.0


## Show this slot of this character.
func bind(character: Character, slot: int) -> void:
	_character = character
	_slot = slot
	if character != null and character.get_abilities() != null:
		character.get_abilities().ability_failed.connect(_on_ability_failed)


func _process(delta: float) -> void:
	_flash_left = maxf(_flash_left - delta, 0.0)
	queue_redraw()


func _on_ability_failed(slot: int) -> void:
	if slot == _slot:
		_flash_left = FLASH_TIME


func _draw() -> void:
	var box := Rect2(0.0, 0.0, BOX_SIZE, BOX_SIZE)
	draw_rect(box, BOX_COLOR)
	var ability: Ability = null
	var key_label: String = ""
	if is_instance_valid(_character):
		if _character.get_abilities() != null:
			ability = _character.get_abilities().get_ability(_slot)
		if _character.input != null:
			key_label = _character.input.get_slot_key_label(_slot)
	if ability == null:
		_text("-", BOX_SIZE * 0.65, 44, Color(1, 1, 1, 0.35))
	else:
		if ability.icon != null:
			# The icon is a full plate with its own outline and rim: it fills the whole box.
			draw_texture_rect(ability.icon, box, false)
		else:
			draw_rect(box.grow(-12.0), ability.hud_color)
		var ratio: float = ability.get_cooldown_ratio()
		if ratio > 0.0:
			draw_rect(Rect2(0.0, 0.0, BOX_SIZE, BOX_SIZE * ratio), Color(0, 0, 0, 0.65))
			_text("%.1f" % ability.get_cooldown_left(), BOX_SIZE * 0.65, 36, Color.WHITE)
		_text(ability.display_name, BOX_SIZE + 24.0, 22, Color.WHITE)
		_text(ability.get_hud_text(), BOX_SIZE + 47.0, 18, Color(1, 1, 1, 0.75))
	if _flash_left > 0.0:
		draw_rect(box, Color(1.0, 0.2, 0.2, 0.6 * _flash_left / FLASH_TIME))
	draw_rect(box, OUTLINE_COLOR, false, 4.0)
	if key_label != "":
		draw_rect(Rect2(4.0, 4.0, 32.0, 32.0), OUTLINE_COLOR)
		draw_string(ThemeDB.fallback_font, Vector2(4.0, 29.0), key_label, HORIZONTAL_ALIGNMENT_CENTER, 32.0, 24, Color.WHITE)


## Centered text with its baseline at `baseline`.
func _text(text: String, baseline: float, font_size: int, color: Color) -> void:
	if text == "":
		return
	var font: Font = ThemeDB.fallback_font
	var origin := Vector2(-BOX_SIZE * 0.5, baseline)
	draw_string_outline(font, origin, text, HORIZONTAL_ALIGNMENT_CENTER, BOX_SIZE * 2.0, font_size, 8, OUTLINE_COLOR)
	draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_CENTER, BOX_SIZE * 2.0, font_size, color)
