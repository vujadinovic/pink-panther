@tool
class_name Pickup
extends Area2D
## A collectable item: gold bar, ruby, ... a red key, or THE diamond (owned by area A).
## Stand next to it and press E to collect it (the player's interact system: this Area2D is on the
## `interactables` layer and has interact(player)). Origin = the floor point under the item; the item is drawn
## `height` units above it (an item lying on a display case has height ~12).
##
## Gold, gems, pearls, ... emit Events.loot_collected(kind, value). The key emits key_collected(&"red"),
## the diamond emits diamond_stolen. Everything else (score, HUD, win, the camera pulse) listens to those signals.
## The pickup animation (pop, fly to the player's chest, sparkle burst) is purely visual and lives here.

const KINDS: Array[String] = [
	"gold_bar", "ruby", "emerald", "sapphire", "pearls", "coins", "watch", "ring", "key_red", "diamond",
]
## Worth in dollars of every loot kind (the key is worth nothing, the diamond is the jackpot).
const VALUES: Dictionary = {
	"gold_bar": 500, "ruby": 300, "emerald": 250, "sapphire": 250, "pearls": 200, "coins": 100,
	"watch": 200, "ring": 350, "key_red": 0, "diamond": 5000,
}
## Sparkle colors of the burst, per kind.
const COLORS: Dictionary = {
	"gold_bar": Color("ffd84a"), "ruby": Color("ff3b5c"), "emerald": Color("3bdc7a"), "sapphire": Color("4a8dff"),
	"pearls": Color("fff2f8"), "coins": Color("ffcf3a"), "watch": Color("e6d9a8"), "ring": Color("ffe36a"),
	"key_red": Color("ff5a5a"), "diamond": Color("b8f4ff"),
}
const ATLAS: Texture2D = preload("res://assets/items/items.png")
const FRAME: int = 32
## Art is drawn at 2 px per world unit (see CLAUDE.md "Art scale").
const HD: float = 2.0

@export_enum("gold_bar", "ruby", "emerald", "sapphire", "pearls", "coins", "watch", "ring", "key_red", "diamond") var kind: String = "gold_bar":
	set(value):
		kind = value
		_update_sprite()
## How high above the floor point the item floats / lies (world units).
@export_range(0.0, 40.0, 0.5, "suffix:u") var height: float = 6.0:
	set(value):
		height = value
		_update_sprite()
## Bobbing amplitude (world units) and speed.
@export var bob_amount: float = 1.2
@export var bob_speed: float = 2.4

var _sprite: Sprite2D
var _t: float = 0.0
var _glint: float = 0.0
var _collected: bool = false
var _near: bool = false  # the player is in reach: show the E hint
var _base_scale: Vector2 = Vector2.ONE


func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.name = "Sprite"
	_sprite.texture = ATLAS
	_sprite.region_enabled = true
	_sprite.centered = true
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)
	_update_sprite()
	if Engine.is_editor_hint():
		return
	_t = randf() * TAU  # so a row of items does not bob in lockstep
	collision_layer = 16  # interactables: the player's InteractArea finds us and calls interact()
	collision_mask = 2  # the player (only for the E hint)
	# A generous zone around the floor point under the item, so he can grab it from in front of a case.
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 12.0
	shape.shape = circle
	shape.position = Vector2(0.0, 3.0)
	add_child(shape)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	# Only animate while it is on (or near) the screen. (Headless has no screen: everything stays on.)
	if DisplayServer.get_name() == "headless":
		return
	var enabler := VisibleOnScreenEnabler2D.new()
	enabler.rect = Rect2(-24.0, -56.0, 48.0, 72.0)
	add_child(enabler)
	enabler.enable_node_path = NodePath("..")


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _collected or _sprite == null:
		return
	_t += delta * bob_speed
	_sprite.position.y = -height + sin(_t) * bob_amount
	# Little glint every ~1.6 s.
	var g: float = fposmod(_t * 0.5, 1.0)
	var new_glint: float = 1.0 - g / 0.18 if g < 0.18 else 0.0
	if not is_equal_approx(new_glint, _glint):
		_glint = new_glint
		queue_redraw()


func _draw() -> void:
	if _collected:
		return
	if _near:
		_draw_key_hint()
	if _glint <= 0.0:
		return
	var c := Color(1.0, 1.0, 1.0, _glint)
	var p: Vector2 = Vector2(3.0, -height - 4.0)
	var r: float = 1.0 + 2.0 * _glint
	draw_line(p + Vector2(-r, 0.0), p + Vector2(r, 0.0), c, 0.7)
	draw_line(p + Vector2(0.0, -r), p + Vector2(0.0, r), c, 0.7)


func value() -> int:
	return int(VALUES.get(kind, 0))


func _update_sprite() -> void:
	if _sprite == null:
		return
	var idx: int = maxi(KINDS.find(kind), 0)
	_sprite.region_rect = Rect2(idx * FRAME, 0, FRAME, FRAME)
	var s: float = (1.0 if kind == "diamond" else 0.6) / HD * (1.4 if kind == "diamond" else 1.0)
	_sprite.scale = Vector2(s, s)
	_sprite.position = Vector2(0.0, -height)


## A little "E" key cap above the item while the player is in reach.
func _draw_key_hint() -> void:
	var lift: float = -height - 13.0 + sin(_t * 1.5) * 0.6
	draw_set_transform(Vector2(0.0, lift), 0.0, Vector2.ONE / HD)
	draw_rect(Rect2(-7.0, -7.0, 14.0, 15.0), Color("15131f"))   # shadow / body
	draw_rect(Rect2(-7.0, -7.0, 14.0, 13.0), Color("f4f0e6"))   # cap
	draw_rect(Rect2(-6.0, -6.0, 12.0, 11.0), Color("ffffff"))
	var ink := Color("2b2740")
	draw_rect(Rect2(-3.0, -4.0, 2.0, 7.0), ink)                 # the letter E
	draw_rect(Rect2(-3.0, -4.0, 6.0, 2.0), ink)
	draw_rect(Rect2(-3.0, -1.0, 5.0, 2.0), ink)
	draw_rect(Rect2(-3.0, 1.0, 6.0, 2.0), ink)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _on_body_entered(body: Node2D) -> void:
	if not _collected and body.is_in_group("player"):
		_near = true
		queue_redraw()


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_near = false
		queue_redraw()


## Called by the player when E is pressed next to us.
func interact(player: Node2D) -> void:
	if _collected:
		return
	_collected = true
	_near = false
	match kind:
		"key_red":
			Events.key_collected.emit(&"red")
		"diamond":
			Events.diamond_stolen.emit()
			Events.loot_collected.emit(&"diamond", value())
		_:
			Events.loot_collected.emit(StringName(kind), value())
	set_deferred("monitorable", false)
	set_deferred("monitoring", false)
	queue_redraw()
	_play_pickup_animation(player)


## Pop up, then fly in an arc into the player's chest while shrinking; sparkles at both ends.
func _play_pickup_animation(player: Node2D) -> void:
	_base_scale = _sprite.scale
	_sprite.z_index = 10  # above the player, whatever the y-sort says
	_burst(global_position + Vector2(0.0, -height), 12 if kind != "diamond" else 24, 1.0)
	var pop: Tween = create_tween().set_parallel(true)
	pop.tween_property(_sprite, "position:y", _sprite.position.y - 7.0, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(_sprite, "scale", _base_scale * 1.45, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.chain().tween_callback(_start_fly.bind(player))


func _start_fly(player: Node2D) -> void:
	var from: Vector2 = _sprite.global_position
	var fly: Tween = create_tween()
	fly.tween_method(_fly_step.bind(from, player), 0.0, 1.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fly.tween_callback(_land.bind(player))


func _fly_step(t: float, from: Vector2, player: Node2D) -> void:
	# The player may keep walking: aim at where his chest is NOW.
	var to: Vector2 = player.global_position + Vector2(0.0, -11.0) if is_instance_valid(player) else from
	_sprite.global_position = from.lerp(to, t) + Vector2(0.0, -9.0 * sin(t * PI))
	_sprite.scale = _base_scale * 1.45 * lerpf(1.0, 0.25, t)
	_sprite.modulate.a = 1.0 - maxf(t - 0.7, 0.0) / 0.3


func _land(player: Node2D) -> void:
	if is_instance_valid(player):
		_burst(player.global_position + Vector2(0.0, -11.0), 8, 0.6)
	queue_free()


## One-shot sparkle burst, a child of the level (it outlives this pickup). Few particles: cheap.
func _burst(at: Vector2, amount: int, strength: float) -> void:
	var sparks := CPUParticles2D.new()
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = amount
	sparks.lifetime = 0.55
	sparks.direction = Vector2.UP
	sparks.spread = 180.0
	sparks.initial_velocity_min = 18.0 * strength
	sparks.initial_velocity_max = 48.0 * strength
	sparks.gravity = Vector2(0.0, 90.0)
	sparks.damping_min = 10.0
	sparks.damping_max = 25.0
	sparks.scale_amount_min = 1.0
	sparks.scale_amount_max = 2.2
	var color: Color = COLORS.get(kind, Color.WHITE)
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color.WHITE, color, Color(color, 0.0)])
	ramp.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	sparks.color_ramp = ramp
	sparks.z_index = 10
	sparks.finished.connect(sparks.queue_free)
	get_parent().add_child(sparks)
	sparks.global_position = at
	sparks.emitting = true
