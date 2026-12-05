class_name BlackoutAbility
extends Ability
## Clouseau's ultimate (P): he turns all the lights off. For `duration` seconds the Panther sees only
## `panther_vision_tiles` around him (the fog is almost black for him) while Clouseau sees farther
## than normal (`clouseau_vision_tiles`). Two MatchState effects (`vision_tiles` param) carry it to every peer.
## Every peer shows the lights flickering out (a full-screen overlay) when the effect starts.

const EFFECT_ID: StringName = &"blackout"
## Flicker of the lights going out: [time (s), darkness 0..1] keys, then the fog takes over.
const FLICKER: Array[Vector2] = [
	Vector2(0.0, 0.0), Vector2(0.05, 0.85), Vector2(0.12, 0.15), Vector2(0.2, 0.9),
	Vector2(0.26, 0.3), Vector2(0.36, 1.0), Vector2(0.7, 0.0),
]
## Flicker when the lights come back (shorter).
const FLICKER_BACK: Array[Vector2] = [
	Vector2(0.0, 0.0), Vector2(0.05, 0.6), Vector2(0.12, 0.0), Vector2(0.18, 0.5), Vector2(0.3, 0.0),
]

## Seconds the lights stay off.
@export var duration: float = 5.0
## The Panther's sight while the lights are off (tiles; normal is 8).
@export var panther_vision_tiles: float = 2.0
## Clouseau's sight while the lights are off (tiles; normal is 8, so this is more).
@export var clouseau_vision_tiles: float = 12.0

var _overlay: CanvasLayer = null
var _shade: ColorRect = null
var _label: Label = null
var _keys: Array[Vector2] = []
var _time: float = -1.0


func _init() -> void:
	ability_id = &"blackout"
	display_name = "Blackout"
	description = "Turn all the lights off for 5 s (30 s cooldown). The Panther sees only 2 tiles around him, Clouseau 12 (more than normal)."
	cooldown = 30.0
	hud_color = Color("3b3f6b")


func _ready() -> void:
	# A CanvasLayer is not hidden with Clouseau (the fog hides him on the Panther's screen).
	_overlay = CanvasLayer.new()
	_overlay.name = "BlackoutOverlay"
	_overlay.layer = 5
	add_child(_overlay)
	_shade = ColorRect.new()
	_shade.color = Color(0.0, 0.0, 0.02, 0.0)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(_shade)
	_label = Label.new()
	_label.text = "LIGHTS OUT!"
	_label.add_theme_font_size_override("font_size", 72)
	_label.add_theme_color_override("font_color", Color("f3e9c6"))
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 12)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.offset_top = -260.0
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.modulate.a = 0.0
	_overlay.add_child(_label)
	MatchState.effect_started.connect(_on_effect_started)
	MatchState.effect_ended.connect(_on_effect_ended)


func _process(delta: float) -> void:
	if _time < 0.0:
		return
	_time += delta
	var end: float = _keys[_keys.size() - 1].x
	_shade.color.a = _sample(_time)
	# The label only for the lights going out: in fast, then it fades.
	_label.modulate.a = clampf(1.0 - (_time - 1.0) / 0.6, 0.0, 1.0) if _keys == FLICKER else 0.0
	if _time >= maxf(end, 1.6 if _keys == FLICKER else 0.0):
		_time = -1.0
		_shade.color.a = 0.0
		_label.modulate.a = 0.0


func _activate() -> void:
	MatchState.request_effect(Roles.PANTHER, EFFECT_ID, duration, {MatchTypes.PARAM_VISION_TILES: panther_vision_tiles})
	MatchState.request_effect(Roles.CLOUSEAU, EFFECT_ID, duration, {MatchTypes.PARAM_VISION_TILES: clouseau_vision_tiles})


func get_hud_text() -> String:
	var left: float = MatchState.get_effect_time_left(Roles.PANTHER, EFFECT_ID)
	return "%.1f s" % left if left > 0.0 else ""


## True while the lights are off.
static func is_dark() -> bool:
	return MatchState.has_effect(Roles.PANTHER, EFFECT_ID)


func _on_effect_started(role: StringName, effect_id: StringName, _duration: float, _params: Dictionary) -> void:
	if role == Roles.PANTHER and effect_id == EFFECT_ID:
		_play(FLICKER)


func _on_effect_ended(role: StringName, effect_id: StringName) -> void:
	if role == Roles.PANTHER and effect_id == EFFECT_ID and MatchState.is_playing():
		_play(FLICKER_BACK)


func _play(keys: Array[Vector2]) -> void:
	_keys = keys
	_time = 0.0


## Darkness at `time` from the keys (linear between them).
func _sample(time: float) -> float:
	for i in range(1, _keys.size()):
		if time <= _keys[i].x:
			var a: Vector2 = _keys[i - 1]
			var b: Vector2 = _keys[i]
			return lerpf(a.y, b.y, (time - a.x) / maxf(b.x - a.x, 0.001))
	return 0.0
