class_name UiMotion
extends RefCounted
## UI motion helpers ("juice"), timings from UiPalette (docs/design/ui-style-guide.md, section 5).
## Everything respects UiSettings.reduce_motion (no overshoot, no stagger, no idle motion) and every
## tween is killed before a new one on the same node starts, so animation never blocks input.
## Tweens run with TWEEN_PAUSE_PROCESS, so they also play in the pause menu.

const META_TWEEN: StringName = &"_ui_motion_tween"


static func reduced() -> bool:
	return UiSettings.get_reduce_motion()


## A tween on `node` that replaces the node's previous UiMotion tween (kill before start).
static func tween(node: Node, slot: StringName = &"main") -> Tween:
	var key := StringName(String(META_TWEEN) + String(slot))
	if node.has_meta(key):
		var old := node.get_meta(key) as Tween
		if old != null and old.is_valid():
			old.kill()
	var tw: Tween = node.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	node.set_meta(key, tw)
	return tw


## Hover = focus (the mouse gives the focus, so one button glows), a small scale pop on hover /
## focus, a sink on press, and the UI sounds. sound: &"confirm" or &"back" (played on press).
## The scale is drawn from the center (pivot) and is only a visual: a container may reset it on a
## re-layout, which is harmless.
static func wire_button(button: BaseButton, sound: StringName = &"confirm") -> void:
	button.mouse_entered.connect(func() -> void:
		if not button.disabled and button.focus_mode != Control.FOCUS_NONE and button.is_visible_in_tree():
			button.grab_focus())
	button.focus_entered.connect(func() -> void:
		UiSfx.play(&"hover")
		_scale_to(button, UiPalette.HOVER_SCALE))
	button.focus_exited.connect(_scale_to.bind(button, 1.0))
	button.resized.connect(func() -> void: button.pivot_offset = button.size * 0.5)
	button.pivot_offset = button.size * 0.5
	button.pressed.connect(func() -> void:
		UiSfx.play(sound)
		press(button))


static func _scale_to(control: Control, target: float) -> void:
	if not is_instance_valid(control):
		return
	control.pivot_offset = control.size * 0.5
	if reduced():
		control.scale = Vector2.ONE
		return
	var tw := tween(control, &"scale")
	tw.tween_property(control, "scale", Vector2.ONE * target, UiPalette.T_HOVER) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A quick squash and back (a press, an ability used).
static func press(control: Control) -> void:
	if reduced() or not is_instance_valid(control):
		return
	control.pivot_offset = control.size * 0.5
	var back: float = UiPalette.HOVER_SCALE if control.has_focus() else 1.0
	var tw := tween(control, &"scale")
	tw.tween_property(control, "scale", Vector2(1.02, 0.94), UiPalette.T_PRESS) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(control, "scale", Vector2.ONE * back, UiPalette.T_RELEASE) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Fade + rise in (a panel, a card, a line of text). `playful` = overshoot (cards, logo, the
## primary button only). Animates modulate always and position only for non-container children.
static func enter(control: Control, delay: float = 0.0, playful: bool = false) -> void:
	if not is_instance_valid(control):
		return
	var tw := tween(control, &"enter")
	if reduced():
		control.modulate.a = 1.0
		return
	control.modulate.a = 0.0
	var free: bool = not (control.get_parent() is Container)
	if free:
		var target: Vector2 = control.position
		control.position = target + Vector2(0.0, float(UiPalette.L))
		tw.set_parallel(true)
		tw.tween_property(control, "position", target, UiPalette.T_PANEL).set_delay(delay) \
			.set_trans(Tween.TRANS_BACK if playful else Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	tw.tween_property(control, "modulate:a", 1.0, UiPalette.T_PANEL).set_delay(delay) \
		.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)


## enter() on each control, T_STAGGER apart (all at once with reduce motion).
static func stagger(controls: Array, playful: bool = false) -> void:
	var i: int = 0
	for c: Variant in controls:
		var control := c as Control
		if control != null and control.visible:
			enter(control, 0.0 if reduced() else float(i) * UiPalette.T_STAGGER, playful)
			i += 1


## A one-off "look here" pop (a value that changed, a slot that became ready).
static func pop(control: Control, amount: float = 1.12) -> void:
	if reduced() or not is_instance_valid(control):
		return
	control.pivot_offset = control.size * 0.5
	var tw := tween(control, &"scale")
	tw.tween_property(control, "scale", Vector2.ONE * amount, UiPalette.T_HOVER) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(control, "scale", Vector2.ONE, UiPalette.T_RELEASE) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## A small horizontal shake (a wrong IP, a failed connection).
static func shake(control: Control) -> void:
	if reduced() or not is_instance_valid(control) or control.get_parent() is Container:
		return
	var x: float = control.position.x
	var tw := tween(control, &"shake")
	for dx: float in [10.0, -8.0, 6.0, -4.0, 0.0]:
		tw.tween_property(control, "position:x", x + dx, 0.04)


## A slow endless breathing (idle): scale 1 -> 1 + amount -> 1 over `period` seconds. None with
## reduce motion. Returns the tween (kill it to stop).
static func breathe(control: CanvasItem, amount: float = 0.02, period: float = 2.4) -> Tween:
	if reduced():
		return null
	var tw := tween(control, &"idle")
	tw.set_loops()
	tw.tween_property(control, "scale", Vector2.ONE * (1.0 + amount), period * 0.5) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(control, "scale", Vector2.ONE, period * 0.5) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return tw
