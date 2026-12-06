extends Control
## One ability slot in the HUD: color or icon, cooldown overlay, key label, name.
## Juice: the box squishes when the ability is used and pops with a white flash when its cooldown is over
## (a damped spring on the drawing's scale; the Control itself keeps its size and scale).

## The icons are 32x32 pixel art, drawn at 3.5x (112 px, nearest filter): a pixel is 3 or 4 screen pixels wide.
const BOX_SIZE: float = 112.0
const FLASH_TIME: float = 0.25
const OUTLINE_COLOR := Color("1b1020")
const BOX_COLOR := Color(0.08, 0.05, 0.12, 0.85)
## Spring of the squish / pop: how fast it settles and how fast it wobbles.
const BOUNCE_DAMP: float = 11.0
const BOUNCE_FREQ: float = 32.0
const BOUNCE_TIME: float = 0.45
const READY_FLASH_TIME: float = 0.3

var _character: Character
var _slot: int = 0
var _flash_left: float = 0.0
var _bounce_amount: float = 0.0
var _bounce_t: float = BOUNCE_TIME
var _ready_flash_left: float = 0.0
var _was_cooling: bool = false


## Show this slot of this character.
func bind(character: Character, slot: int) -> void:
	_character = character
	_slot = slot
	if character != null and character.get_abilities() != null:
		character.get_abilities().ability_failed.connect(_on_ability_failed)
		character.get_abilities().ability_activated.connect(_on_ability_activated)


func _process(delta: float) -> void:
	_flash_left = maxf(_flash_left - delta, 0.0)
	_ready_flash_left = maxf(_ready_flash_left - delta, 0.0)
	_bounce_t = minf(_bounce_t + delta, BOUNCE_TIME)
	var cooling: bool = _get_ability() != null and _get_ability().get_cooldown_ratio() > 0.0
	if _was_cooling and not cooling:
		_bounce(0.2)  # ready again: pop
		_ready_flash_left = READY_FLASH_TIME
	_was_cooling = cooling
	queue_redraw()


## The drawing's scale right now (1 = still).
func get_bounce_scale() -> float:
	if _bounce_t >= BOUNCE_TIME:
		return 1.0
	return 1.0 + _bounce_amount * exp(-BOUNCE_DAMP * _bounce_t) * cos(BOUNCE_FREQ * _bounce_t)


func _bounce(amount: float) -> void:
	_bounce_amount = amount
	_bounce_t = 0.0


func _get_ability() -> Ability:
	if is_instance_valid(_character) and _character.get_abilities() != null:
		return _character.get_abilities().get_ability(_slot)
	return null


func _on_ability_activated(slot: int, _ability_id: StringName) -> void:
	if slot == _slot:
		_bounce(-0.16)  # pressed: squish


func _on_ability_failed(slot: int) -> void:
	if slot == _slot:
		_flash_left = FLASH_TIME


func _draw() -> void:
	var scale_now: float = get_bounce_scale()
	if scale_now != 1.0:
		var center := Vector2(BOX_SIZE, BOX_SIZE) * 0.5
		draw_set_transform(center - center * scale_now, 0.0, Vector2(scale_now, scale_now))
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
	if _ready_flash_left > 0.0:
		draw_rect(box, Color(1.0, 1.0, 1.0, 0.7 * _ready_flash_left / READY_FLASH_TIME))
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
