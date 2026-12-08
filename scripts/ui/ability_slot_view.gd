extends Control
## One ability slot in the HUD, "Pink Caper" style (docs/design/ui-style-guide.md, section 7): the icon on a PAPER box
## with an INK outline and the key on a key cap at the bottom. While it cools down the icon is dimmed under an INK
## clock sweep with the seconds left in the middle; a silenced character gets an INK_SOFT veil and a DANGER slash.
## Juice: the box squishes when the ability is used and pops with a white flash when its cooldown is over
## (a damped spring on the drawing's scale; the Control itself keeps its size and scale).

## The icons are 32x32 pixel art drawn at exactly 3x (96 px, nearest filter) inside the box's 8 px border ring.
const BOX_SIZE: float = 112.0
const BORDER: float = 8.0
const FLASH_TIME: float = 0.25
## Opacity of the icon while it cools down, and of the INK clock sweep over it.
const COOLDOWN_ICON_ALPHA: float = 0.45
const SWEEP_ALPHA: float = 0.7
## Spring of the squish / pop: how fast it settles and how fast it wobbles.
const BOUNCE_DAMP: float = 11.0
const BOUNCE_FREQ: float = 32.0
const BOUNCE_TIME: float = 0.45
const READY_FLASH_TIME: float = 0.3
const S_SECONDS: int = 36
const S_NAME: int = UiPalette.SIZE_CAPTION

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


## True while the character may not use abilities (the Paint Spill slip, the lasso): the slots are veiled.
func _is_silenced() -> bool:
	return is_instance_valid(_character) and MatchState.phase == MatchTypes.Phase.PLAYING \
			and MatchState.get_effect_flag(_character.role, MatchTypes.PARAM_SILENCED)


func _draw() -> void:
	var black: Font = UiPalette.font(&"black")
	var ability: Ability = _get_ability()
	var key_label: String = ""
	if is_instance_valid(_character) and _character.input != null:
		key_label = _character.input.get_slot_key_label(_slot)
	var scale_now: float = get_bounce_scale()
	if scale_now != 1.0:
		var center := Vector2(BOX_SIZE, BOX_SIZE) * 0.5
		draw_set_transform(center - center * scale_now, 0.0, Vector2(scale_now, scale_now))
	var box := Rect2(0.0, 0.0, BOX_SIZE, BOX_SIZE)
	var inner := box.grow(-BORDER)
	if ability == null:
		TopBarView.draw_box(self, box, UiPalette.PAPER_2, UiPalette.LINE)
		TopBarView.draw_text(self, black, Vector2(BOX_SIZE * 0.5 - 8.0, BOX_SIZE * 0.5 + 14.0), "-", UiPalette.SIZE_HEADING, UiPalette.INK_SOFT)
	else:
		TopBarView.draw_box(self, box, UiPalette.PAPER)
		var ratio: float = ability.get_cooldown_ratio()
		var silenced: bool = _is_silenced()
		if ability.icon != null:
			# The icon is a full plate with its own outline and rim: it fills the ring inside the border.
			if ratio > 0.0:
				draw_rect(inner, UiPalette.INK)
				draw_texture_rect(ability.icon, inner, false, Color(UiPalette.PAPER, COOLDOWN_ICON_ALPHA))
			else:
				draw_texture_rect(ability.icon, inner, false)
		else:
			draw_rect(inner, ability.hud_color)
		if ratio > 0.0:
			_draw_sweep(inner, ratio)
		if silenced:
			draw_rect(inner, Color(UiPalette.INK_SOFT, 0.75))
			draw_line(inner.position + Vector2(8.0, 8.0), inner.end - Vector2(8.0, 8.0), UiPalette.INK, 14.0)
			draw_line(inner.position + Vector2(8.0, 8.0), inner.end - Vector2(8.0, 8.0), UiPalette.DANGER, 8.0)
		if ratio > 0.0:
			var seconds: String = "%.1f" % ability.get_cooldown_left()
			var seconds_w: float = UiPalette.font(&"display").get_string_size(seconds, HORIZONTAL_ALIGNMENT_LEFT, -1, S_SECONDS).x
			TopBarView.draw_text(self, UiPalette.font(&"display"), Vector2((BOX_SIZE - seconds_w) * 0.5, BOX_SIZE * 0.5 + 12.0),
					seconds, S_SECONDS, UiPalette.PAPER, 8)
		if _flash_left > 0.0:
			draw_rect(inner, Color(UiPalette.DANGER, 0.6 * _flash_left / FLASH_TIME))
		if _ready_flash_left > 0.0:
			draw_rect(inner, Color(UiPalette.PAPER, 0.7 * _ready_flash_left / READY_FLASH_TIME))
	if key_label != "":
		var key_w: float = maxf(black.get_string_size(key_label, HORIZONTAL_ALIGNMENT_LEFT, -1, UiPalette.SIZE_CAPTION).x + UiPalette.L, 40.0)
		var key := Rect2((BOX_SIZE - key_w) * 0.5, BOX_SIZE - 18.0, key_w, 32.0)
		TopBarView.draw_box(self, key, UiPalette.PAPER, UiPalette.INK, 3, UiPalette.R_SM, 3.0, UiPalette.LINE)
		var label_w: float = black.get_string_size(key_label, HORIZONTAL_ALIGNMENT_LEFT, -1, UiPalette.SIZE_CAPTION).x
		TopBarView.draw_text(self, black, Vector2(key.position.x + (key_w - label_w) * 0.5,
				TopBarView.baseline_for(black, UiPalette.SIZE_CAPTION, key.get_center().y - 1.0)), key_label, UiPalette.SIZE_CAPTION, UiPalette.INK)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if ability != null:
		_draw_caption(ability, black)


## The name of the ability on a small plate under the slot; while it is active its status (the "2.1 s") rides on an
## amber chip above the slot.
func _draw_caption(ability: Ability, black: Font) -> void:
	var name_w: float = black.get_string_size(ability.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, S_NAME).x
	var plate := Rect2((BOX_SIZE - name_w) * 0.5 - UiPalette.S, BOX_SIZE + 22.0, name_w + UiPalette.M, 30.0)
	TopBarView.draw_box(self, plate, UiPalette.PLATE, UiPalette.INK, 3, UiPalette.R_SM, 0.0)
	TopBarView.draw_text(self, black, Vector2(plate.position.x + (plate.size.x - name_w) * 0.5,
			TopBarView.baseline_for(black, S_NAME, plate.get_center().y)), ability.display_name, S_NAME, UiPalette.PAPER)
	var status: String = ability.get_hud_text()
	if status != "":
		var status_w: float = black.get_string_size(status, HORIZONTAL_ALIGNMENT_LEFT, -1, S_NAME).x
		var chip := Rect2((BOX_SIZE - status_w) * 0.5 - UiPalette.S, -38.0, status_w + UiPalette.M, 30.0)
		TopBarView.draw_box(self, chip, UiPalette.AMBER, UiPalette.INK, 3, UiPalette.R_PILL, 0.0)
		TopBarView.draw_text(self, black, Vector2(chip.position.x + (chip.size.x - status_w) * 0.5,
				TopBarView.baseline_for(black, S_NAME, chip.get_center().y - 1.0)), status, S_NAME, UiPalette.INK)


## The clock sweep: INK over the part of `rect` that is still cooling, shrinking clockwise from 12 o'clock.
func _draw_sweep(rect: Rect2, ratio: float) -> void:
	var center: Vector2 = rect.get_center()
	var half: float = rect.size.x * 0.5
	var start: float = (1.0 - ratio) * TAU
	var points := PackedVector2Array([center, _square_point(center, half, start)])
	# The straight edges of the square are exact between its corners (45, 135, 225, 315 degrees).
	for corner: float in [PI * 0.25, PI * 0.75, PI * 1.25, PI * 1.75]:
		if corner > start:
			points.append(_square_point(center, half, corner))
	points.append(_square_point(center, half, TAU))
	if points.size() >= 3:
		draw_colored_polygon(points, Color(UiPalette.INK, SWEEP_ALPHA))


## The point of the square (half-size `half` around `center`) in the direction `angle` (0 = up, clockwise).
static func _square_point(center: Vector2, half: float, angle: float) -> Vector2:
	var dir := Vector2(sin(angle), -cos(angle))
	return center + dir * (half / maxf(absf(dir.x), absf(dir.y)))
