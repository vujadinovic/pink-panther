class_name PaintedDoorAbility
extends Ability
## Panther, slot 3 (key P), the ultimate: he paints a door on the wall in front of him
## (`paint_time`, he stands still and can be caught), steps through it and comes out of a random
## wall behind Clouseau. "Behind" = farther from the goal than Clouseau: the goal is the
## diamond, or the active exit while the Panther carries the diamond. So the ultimate never
## puts him closer to the goal than Clouseau, and never right next to Clouseau.
## Both doors are world objects (painted_door.tscn), so the other peer sees them too.
## After the jump Clouseau sees an arrow toward the Panther for `reveal_arrow_time` (CameraTrackArrow).

const DOOR_SCENE: String = "res://scenes/abilities/panther/painted_door.tscn"
## Physics layer 1 (`world`): walls and closed doors.
const WORLD_MASK: int = 1
## Speed of the short step out of the exit door (px/s), and its time (s).
const STEP_OUT_SPEED: float = 480.0
const STEP_OUT_TIME: float = 0.225
## Where the Panther's feet go in the floor cell under the exit wall (px below the cell's top).
const EXIT_FEET_Y: float = 40.0

## Seconds he stands at the wall painting the door. Rooting him in that time cancels it.
@export var paint_time: float = 0.3
## How close the wall must be (tiles, from the edge of his body).
@export var wall_reach_tiles: float = 0.75
## How much farther from the goal than Clouseau the exit must be (tiles).
@export var behind_margin_tiles: float = 2.0
## The exit is at least this far from Clouseau (tiles).
@export var min_clouseau_distance_tiles: float = 5.0
## No exit door within this many tiles of an exit hatch (he must not land on the exit).
@export var exit_hatch_margin_tiles: float = 1.0
## Seconds both doors stay after the jump.
@export var door_linger: float = 1.5
## Seconds Clouseau sees an arrow pointing toward the Panther after the jump (0 = none).
@export var reveal_arrow_time: float = 2.0

## Floor positions (feet) under wall faces where he may come out. Built once per map.
var _exit_spots: Array[Vector2] = []
## The wall cell of each spot (for the exit door).
var _exit_walls: Array[Vector2i] = []
var _spots_built: bool = false
## Painting state (owner only).
var _painting: bool = false
var _paint_left: float = 0.0
var _entrance: PaintedDoor = null
## Wall found by can_activate(): { cell, normal }.
var _wall: Dictionary = {}
var _last_exit := Vector2.ZERO


func _init() -> void:
	ability_id = &"painted_door"
	display_name = "Painted Door"
	description = "Paint a door on the wall in front of you (0.3 s), then step out of a random wall behind Clouseau."
	cooldown = 25.0
	hud_color = Color("ff4fa8")


func _ready() -> void:
	# The arrow is drawn on Clouseau's peer, so every peer adds it (maps without cameras have none).
	_ensure_arrow.call_deferred()


func _ensure_arrow() -> void:
	if is_inside_tree():
		CameraTrackArrow.ensure_in(get_tree().get_first_node_in_group(&"match"))


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not _painting:
		return
	if not MatchState.is_playing() or not character.is_forced_moving():
		_cancel_paint()
		return
	_paint_left -= delta
	if _paint_left <= 0.0:
		_finish_paint()


func is_painting() -> bool:
	return _painting


## Where he came out the last time (for tests).
func get_last_exit() -> Vector2:
	return _last_exit


func can_activate() -> bool:
	if _painting or character.is_forced_moving() or not MatchState.can_move(character.role):
		return false
	_wall = _find_wall()
	return not _wall.is_empty() and not get_exit_candidates().is_empty()


func get_hud_text() -> String:
	return "painting..." if _painting else ""


func _activate() -> void:
	var normal: Vector2 = _wall["normal"]
	character.facing = -normal
	character.start_forced_move(Vector2.ZERO, Vector2.ZERO, paint_time + 0.05)
	_painting = true
	_paint_left = paint_time
	var style: int = PaintedDoor.STYLE_FRONT
	if normal.x > 0.5:
		style = PaintedDoor.STYLE_SIDE_RIGHT
	elif normal.x < -0.5:
		style = PaintedDoor.STYLE_SIDE_LEFT
	elif normal.y < -0.5:
		style = PaintedDoor.STYLE_TOP
	_entrance = spawn_world_object(DOOR_SCENE, _cell_bottom(_wall["cell"]), {
		"kind": &"entrance",
		"style": style,
		"draw_time": paint_time,
		"lifetime": paint_time + door_linger,
		"color": hud_color,
	}) as PaintedDoor


func _cancel_paint() -> void:
	_painting = false
	if _entrance != null and is_instance_valid(_entrance):
		_entrance.cancel()
	_entrance = null


func _finish_paint() -> void:
	_painting = false
	_entrance = null
	var candidates: Array[int] = get_exit_candidates()
	if candidates.is_empty():
		# Clouseau moved so that no wall is behind him any more: nothing happens, no cooldown.
		_cooldown_left = 0.0
		return
	var index: int = candidates[randi() % candidates.size()]
	_last_exit = _exit_spots[index]
	# TODO(LEAD): a Character.teleport_to(position) would be cleaner. Movement is
	# owner-authoritative, so setting our own position here syncs like normal walking.
	character.global_position = _last_exit
	character.velocity = Vector2.ZERO
	character.facing = Vector2.DOWN
	character.start_forced_move(Vector2.DOWN * STEP_OUT_SPEED, Vector2.ZERO, STEP_OUT_TIME)
	# Clouseau sees which way he went. Never shorten a longer arrow a camera already gave.
	if reveal_arrow_time > 0.0 \
			and MatchState.get_effect_time_left(Roles.PANTHER, CameraTrackArrow.TRACK_EFFECT) < reveal_arrow_time:
		MatchState.request_effect(Roles.PANTHER, CameraTrackArrow.TRACK_EFFECT, reveal_arrow_time)
	spawn_world_object(DOOR_SCENE, _cell_bottom(_exit_walls[index]), {
		"kind": &"exit",
		"style": PaintedDoor.STYLE_FRONT,
		"draw_time": 0.0,
		"lifetime": door_linger,
		"color": hud_color,
	})


## Indexes into the exit spots that are behind Clouseau right now.
func get_exit_candidates() -> Array[int]:
	_build_spots()
	var result: Array[int] = []
	var clouseau: Character = Character.find(get_tree(), Roles.CLOUSEAU)
	if clouseau == null:
		return result
	var goal: Vector2 = get_goal_position()
	var min_goal: float = clouseau.global_position.distance_to(goal) + behind_margin_tiles * Character.TILE
	var min_clouseau: float = min_clouseau_distance_tiles * Character.TILE
	for i in _exit_spots.size():
		var spot: Vector2 = _exit_spots[i]
		if spot.distance_to(goal) >= min_goal and spot.distance_to(clouseau.global_position) >= min_clouseau:
			result.append(i)
	return result


## What "behind Clouseau" is measured from: the active exit while the Panther carries the
## diamond (he knows which one), otherwise the diamond's pedestal.
func get_goal_position() -> Vector2:
	var map: Map = _get_map()
	if MatchState.diamond_holder == Roles.PANTHER:
		var exit: ExitZone = map.get_exit(MatchState.get_active_exit_for(Roles.PANTHER))
		if exit != null:
			return exit.to_global(exit.get_rect().get_center())
	return map.get_diamond().global_position


## The wall next to him: in the move direction (or facing) first, then the four sides.
## Only real wall tiles count (not doors). {} if there is none.
func _find_wall() -> Dictionary:
	var walls: WallsLayer = _get_map().get_walls()
	var space: PhysicsDirectSpaceState2D = character.get_world_2d().direct_space_state
	# The middle of the body (the shape is a 16 px circle 12 px above the feet).
	var center: Vector2 = character.global_position + Vector2(0.0, -12.0)
	var reach: float = 16.0 + wall_reach_tiles * Character.TILE
	var dirs: Array[Vector2] = []
	var main_dir: Vector2 = character.get_move_input()
	if main_dir == Vector2.ZERO:
		main_dir = character.facing
	if main_dir != Vector2.ZERO:
		dirs.append(main_dir.normalized())
	dirs.append_array([Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN])
	for dir: Vector2 in dirs:
		var query := PhysicsRayQueryParameters2D.create(center, center + dir * reach, WORLD_MASK)
		query.exclude = [character.get_rid()]
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty() or hit["collider"] != walls:
			continue
		var normal: Vector2 = hit["normal"]
		# Snap to the cell side that was hit.
		normal = Vector2(signf(normal.x), 0.0) if absf(normal.x) > absf(normal.y) else Vector2(0.0, signf(normal.y))
		var cell: Vector2i = walls.local_to_map(walls.to_local((hit["position"] as Vector2) - normal * 4.0))
		if walls.is_wall(cell):
			return {"cell": cell, "normal": normal}
	return {}


## All floor cells under a wall face (the light front of a wall), where he can step out.
func _build_spots() -> void:
	if _spots_built:
		return
	var map: Map = _get_map()
	if map == null:
		return
	_spots_built = true
	var walls: WallsLayer = map.get_walls()
	var tile: float = Character.TILE
	var blocked: Array[Rect2] = []
	for door: Door in map.get_doors():
		var r: Rect2 = door.get_rect()
		blocked.append(Rect2(door.to_global(r.position), r.size).grow(tile * 0.25))
	var hatches: Array[Rect2] = []
	for exit: ExitZone in map.get_exits():
		var r: Rect2 = exit.get_rect()
		hatches.append(Rect2(exit.to_global(r.position), r.size).grow(exit_hatch_margin_tiles * tile))
	var space: PhysicsDirectSpaceState2D = character.get_world_2d().direct_space_state
	var body := CircleShape2D.new()
	body.radius = 18.0
	for cell: Vector2i in walls.get_used_cells():
		var below: Vector2i = cell + Vector2i.DOWN
		if walls.is_wall(below) or not walls.is_floor(below):
			continue
		var floor_top_left: Vector2 = walls.to_global(walls.map_to_local(below)) - Vector2(tile, tile) * 0.5
		var floor_rect := Rect2(floor_top_left, Vector2(tile, tile))
		var feet := Vector2(floor_rect.get_center().x, floor_top_left.y + EXIT_FEET_Y)
		if _hits_any(floor_rect, blocked) or _hits_any(Rect2(feet, Vector2.ZERO).grow(1.0), hatches):
			continue
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = body
		query.transform = Transform2D(0.0, feet + Vector2(0.0, -12.0))
		query.collision_mask = WORLD_MASK
		if not space.intersect_shape(query, 1).is_empty():
			continue
		_exit_spots.append(feet)
		_exit_walls.append(cell)


func _hits_any(rect: Rect2, rects: Array[Rect2]) -> bool:
	for r: Rect2 in rects:
		if r.intersects(rect):
			return true
	return false


## Bottom-center of a wall cell in world coordinates (the origin of a door on it).
func _cell_bottom(cell: Vector2i) -> Vector2:
	var walls: WallsLayer = _get_map().get_walls()
	return walls.to_global(walls.map_to_local(cell)) + Vector2(0.0, Character.TILE * 0.5)


func _get_map() -> Map:
	var match_node := MatchState.get_match() as Match
	return match_node.get_map() if match_node != null else null
