class_name FootprintTrail
extends Node2D
## Pink paw prints the Panther leaves behind him: one print every `interval` seconds while he walks
## (standing still and rolling do not count). Each print stays `lifetime` seconds and fades out at the end. It is a floor decal under the fog, so a player sees prints only where he can see the floor: Clouseau
## can follow a fresh trail he walks into, and the Panther sees his own. Every peer makes the prints from
## the Panther's (synced) position, so nothing extra goes over the network. Rolls and slides leave none.

## Seconds of walking between two prints.
@export var interval: float = 2.0
## How long a print stays (s).
@export var lifetime: float = 10.0
## The last part of the lifetime in which a print fades out (s).
@export var fade_time: float = 2.0
## Left / right prints sit this far from the walk line (tiles).
@export var side_offset_tiles: float = 0.11
## A jump longer than this (tiles, e.g. a network correction) leaves no prints between.
@export var max_step_tiles: float = 2.0
@export var print_color: Color = Color(0.86, 0.36, 0.6, 0.55)

const TILE: float = 64.0

var target: Character = null
## Each print: {pos: Vector2, angle: float, age: float}
var _prints: Array[Dictionary] = []
var _last_pos: Vector2 = Vector2.ZERO
## Seconds walked since the last print.
var _walk_time: float = 0.0
var _left: bool = false


func setup(character: Character) -> void:
	target = character
	_last_pos = character.global_position


func _physics_process(delta: float) -> void:
	var changed: bool = _age_prints(delta)
	if is_instance_valid(target):
		changed = _track(target.global_position, delta) or changed
	if changed:
		queue_redraw()


func _age_prints(delta: float) -> bool:
	if _prints.is_empty():
		return false
	for item: Dictionary in _prints:
		item["age"] = float(item["age"]) + delta
	while not _prints.is_empty() and float(_prints[0]["age"]) >= lifetime:
		_prints.pop_front()
	return true


func _track(pos: Vector2, delta: float) -> bool:
	var step: Vector2 = pos - _last_pos
	_last_pos = pos
	var length: float = step.length()
	if length < 0.01:
		return false
	if length > max_step_tiles * TILE or target.anim != &"" or MatchState.is_invisible(Roles.PANTHER):
		return false
	_walk_time += delta
	if _walk_time < interval:
		return false
	_walk_time -= interval
	_left = not _left
	var dir: Vector2 = step / length
	var side: Vector2 = dir.orthogonal() * side_offset_tiles * TILE * (1.0 if _left else -1.0)
	_prints.append({"pos": to_local(pos + side), "angle": dir.angle(), "age": 0.0})
	return true


func _draw() -> void:
	for item: Dictionary in _prints:
		var left: float = lifetime - float(item["age"])
		var color: Color = print_color
		color.a *= clampf(left / fade_time, 0.0, 1.0)
		_draw_paw(item["pos"] as Vector2, float(item["angle"]), color)
	draw_set_transform(Vector2.ZERO)


## One paw print pointing along `angle`: a wide pad and four toes in front of it.
func _draw_paw(at: Vector2, angle: float, color: Color) -> void:
	# Local frame: -y is the walk direction.
	draw_set_transform(at, angle + PI * 0.5, Vector2(1.15, 0.9))
	draw_circle(Vector2(0.0, 1.5), 4.2, color)
	draw_set_transform(at, angle + PI * 0.5)
	for toe: Vector2 in [Vector2(-5.0, -4.0), Vector2(-1.8, -6.6), Vector2(1.8, -6.6), Vector2(5.0, -4.0)]:
		draw_circle(toe, 1.8, color)
