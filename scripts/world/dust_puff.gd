class_name DustPuff
extends Node2D
## A small cloud of dust kicked up at a character's feet when a roll / slide starts. A floor decal (under
## Map/FloorDecals, so the fog hides it where the viewer cannot see the floor). Made by `GameFeel` on every peer
## from the synced `anim`; frees itself.

const LIFETIME: float = 0.42
const PUFF_COUNT: int = 7
const DUST := Color(0.93, 0.88, 0.8, 0.85)
const OUTLINE := Color(0.27, 0.2, 0.22, 0.5)

var _age: float = 0.0
## Each puff: [direction (Vector2), speed (px/s), radius (px)]
var _puffs: Array = []


## A puff at the character's feet, thrown mostly along `back` (behind the roll).
static func spawn(character: Character, back: Vector2) -> void:
	var map: Node = character.get_parent()
	while map != null and not map is Map:
		map = map.get_parent()
	if map == null or GameFeel.intensity <= 0.0:
		return
	var decals: Node = (map as Map).get_node_or_null("FloorDecals")
	if decals == null:
		return
	var puff := DustPuff.new()
	puff.name = "DustPuff"
	puff.setup(back)
	decals.add_child(puff)
	puff.global_position = character.global_position


func setup(back: Vector2) -> void:
	var base: Vector2 = back.normalized() if back != Vector2.ZERO else Vector2.UP
	for i in PUFF_COUNT:
		var spread: float = randf_range(-1.1, 1.1)
		_puffs.append([base.rotated(spread), randf_range(70.0, 150.0), randf_range(7.0, 13.0)])


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t: float = _age / LIFETIME
	var travel: float = 1.0 - (1.0 - t) * (1.0 - t)  # fast, then slows down
	var alpha: float = 1.0 - t
	for puff: Array in _puffs:
		var dir: Vector2 = puff[0]
		var pos: Vector2 = dir * float(puff[1]) * LIFETIME * travel + Vector2(0.0, -6.0 * travel)
		var radius: float = float(puff[2]) * (0.6 + 0.8 * t)
		draw_circle(pos, radius + 2.0, Color(OUTLINE, OUTLINE.a * alpha))
		draw_circle(pos, radius, Color(DUST, DUST.a * alpha))
