extends CanvasLayer
## Match HUD: timer, viewed role, diamond status, countdown / end text, exit pointer, ability slots.
## Reads only public APIs (MatchState, LocalView). NET-1 owns the UI after the foundation.

## Seconds "GO!" stays on screen.
const GO_TIME: float = 0.8
const LOW_TIME: float = 30.0
## Distance of the exit pointer from the screen edges (px). Top and bottom keep clear of the HUD.
const POINTER_MARGIN := Vector2(64.0, 200.0)
## Length of the exit pointer triangle (px).
const POINTER_SIZE: float = 40.0
## The pointer fills with the exit color and has an INK outline (this width, px).
const POINTER_OUTLINE: float = 5.0
## Theme variation of the countdown / GO text (Titan One, PAPER, INK outline).
const COUNTDOWN_LABEL: StringName = UiTheme.HUD_COUNTDOWN_LABEL
const END_TEXTS: Dictionary = {
	&"escaped": "THE PINK PANTHER ESCAPED WITH THE DIAMOND!",
	&"caught": "CLOUSEAU CAUGHT THE PANTHER!",
	&"time_up": "TIME UP: CLOUSEAU WINS!",
	&"disconnect": "THE OTHER PLAYER LEFT",
}

const SLOT_VIEW: PackedScene = preload("res://scenes/ui/ability_slot_view.tscn")

var _go_left: float = 0.0
## The character whose slots the ability bar shows.
var _bar_character: Character
## The roll's cooldown icon, left of the ability slots (the roll is not an ability slot).
var _roll_view: RollCooldownView
## The small top bar (role, series, timer, diamond) that replaced the big labels.
var _top_bar: TopBarView
var _alarm: AlarmOverlay

@onready var _timer_label: Label = $Root/TimerLabel
@onready var _status_label: Label = $Root/StatusLabel
@onready var _view_label: Label = $Root/ViewLabel
@onready var _diamond_label: Label = $Root/DiamondLabel
@onready var _center_label: Label = $Root/CenterLabel
@onready var _hint_label: Label = $Root/HintLabel
@onready var _exit_pointer: Control = $Root/ExitPointer
@onready var _ability_bar: HBoxContainer = $Root/AbilityBar


func _ready() -> void:
	MatchState.phase_changed.connect(_on_phase_changed)
	# The end screen in the style of this launch's menu design (A/B test, scripts/ab/):
	# scripts/ui/menu/design1/d1_end_banner.gd or design2/d2_end_banner.gd. The old one is
	# EndBanner (scripts/ui/end_banner.gd).
	var banner: Control
	var arm: StringName = ABTest.get_variant(ABConfig.MENU_EXPERIMENT)
	if arm == &"design3":
		banner = D3EndBanner.new()  # "Pink Caper" (scripts/ui/menu/design3/d3_end_banner.gd)
	elif arm == &"design2":
		banner = D2EndBanner.new()
	else:
		banner = D1EndBanner.new()
	banner.name = "EndBanner"
	$Root.add_child(banner)
	# A CanvasLayer stops theme inheritance: the HUD's Root gets the shared theme (and the countdown variation).
	UiTheme.apply($Root)  # a CanvasLayer stops theme inheritance
	_exit_pointer.draw.connect(_draw_exit_pointer)
	_build_roll_view()
	_build_top_bar()
	_alarm = AlarmOverlay.new()
	_alarm.name = "Alarm"
	add_child(_alarm)


func _process(delta: float) -> void:
	_go_left = maxf(_go_left - delta, 0.0)
	_update_timer()
	_update_labels()
	_update_center()
	_update_ability_bar()
	_exit_pointer.queue_redraw()


func _on_phase_changed(new_phase: int) -> void:
	_go_left = GO_TIME if new_phase == MatchTypes.Phase.PLAYING else 0.0


func _update_timer() -> void:
	var seconds: int = ceili(MatchState.time_left)
	@warning_ignore("integer_division")
	_timer_label.text = "%d:%02d" % [seconds / 60, seconds % 60]
	var low: bool = MatchState.is_playing() and MatchState.time_left < LOW_TIME
	_timer_label.modulate = UiPalette.DANGER if low else UiPalette.PAPER


func _update_labels() -> void:
	var role: StringName = LocalView.view_role
	var hint: String = "  [Tab: switch]" if LocalView.allow_switch else ""
	_view_label.text = Roles.display_name(role).to_upper() + hint
	var effect_names := PackedStringArray()
	for effect_id: StringName in MatchState.get_effects(role):
		effect_names.append(String(effect_id).to_upper())
	_status_label.text = "  ".join(effect_names)
	_diamond_label.text = "Diamond: in the vault" if MatchState.diamond_holder == &"" else "DIAMOND STOLEN!"


func _update_center() -> void:
	var center: String = ""
	var hint: String = ""
	match MatchState.phase:
		MatchTypes.Phase.COUNTDOWN:
			center = str(ceili(MatchState.countdown_left))
		MatchTypes.Phase.PLAYING:
			center = "GO!" if _go_left > 0.0 else ""
		MatchTypes.Phase.ENDED:
			# EndBanner shows the result (winner, reason, "R: play again").
			pass
	_center_label.text = center
	_hint_label.text = hint


## The top bar draws the role, the series, the timer and the diamond; the big labels stay in the scene (tests and
## other scripts may read them) but are hidden.
func _build_top_bar() -> void:
	for label: Label in [_timer_label, _status_label, _view_label, _diamond_label]:
		label.visible = false
	_top_bar = TopBarView.new()
	_top_bar.name = "TopBar"
	$Root.add_child(_top_bar)


## The roll icon sits left of the 3 slots (the bar is 424 px wide and centered), its bottom on the slots' bottom.
func _build_roll_view() -> void:
	_roll_view = RollCooldownView.new()
	_roll_view.name = "RollView"
	_roll_view.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_roll_view.offset_left = -212.0 - 24.0 - RollCooldownView.BOX_SIZE
	_roll_view.offset_right = -212.0 - 24.0
	# 16 px higher than the first version, like the AbilityBar: the name plates keep 24 px off the edge.
	_roll_view.offset_top = -76.0 - RollCooldownView.BOX_SIZE
	_roll_view.offset_bottom = -76.0
	$Root.add_child(_roll_view)


## Rebuild the slots when the viewed character changes (Tab, or a late spawn).
func _update_ability_bar() -> void:
	var character: Character = LocalView.get_view_character()
	if is_instance_valid(_bar_character) and character == _bar_character:
		return
	if character == null:
		return
	_bar_character = character
	_roll_view.bind(character)
	for child: Node in _ability_bar.get_children():
		_ability_bar.remove_child(child)
		child.queue_free()
	for slot in AbilitySlots.SLOT_COUNT:
		var view: Control = SLOT_VIEW.instantiate()
		view.call("bind", character, slot)
		_ability_bar.add_child(view)


## A triangle at the screen edge pointing at the active exit (Panther view only).
func _draw_exit_pointer() -> void:
	if LocalView.view_role != Roles.PANTHER or MatchState.phase == MatchTypes.Phase.ENDED:
		return
	var exit_id: int = MatchState.get_active_exit_for(Roles.PANTHER)
	var match_node := MatchState.get_match() as Match
	if exit_id < 0 or match_node == null:
		return
	var exit: ExitZone = match_node.get_map().get_exit(exit_id)
	if exit == null:
		return
	var screen: Vector2 = _exit_pointer.size
	var target: Vector2 = get_viewport().get_canvas_transform() * (exit.global_position + exit.get_rect().get_center())
	if Rect2(Vector2.ZERO, screen).has_point(target):
		return
	var tip: Vector2 = target.clamp(POINTER_MARGIN, screen - POINTER_MARGIN)
	var dir: Vector2 = (target - tip).normalized()
	var side: Vector2 = dir.orthogonal() * POINTER_SIZE * 0.5
	var back: Vector2 = tip - dir * POINTER_SIZE
	var points := PackedVector2Array([tip, back + side, back - side])
	_exit_pointer.draw_colored_polygon(points, UiPalette.GOOD)
	points.append(tip)
	_exit_pointer.draw_polyline(points, UiPalette.INK, POINTER_OUTLINE)
