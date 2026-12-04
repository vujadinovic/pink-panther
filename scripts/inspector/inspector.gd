class_name Inspector
extends CharacterBody2D
## The inspector / detective (owned by area C).
##
## PATROL: walks a loop through `patrol_points` (slowly), or stands still if there are none.
## CHASE:  as soon as ANYTHING spots the player (a laser hit, a camera: Events.player_spotted) he runs after
##         him at current_speed() (faster with the alarm level), re-planning his path a few times a second.
##         He follows the player's real position, unless the player is hiding: then he goes to the last
##         known position. During lockdown he always knows where the player is.
## SEARCH: at the last known position of a hiding player he looks around for a few seconds, then goes
##         back to patrolling (he stays alert: the next spotting sends him straight back into CHASE).
## Touching the player (CatchArea) ends the game (Events.player_caught).
## Pathfinding uses the level's NavGrid (A* on the tile grid, group "nav_grid"); closed doors block him.
## Origin = feet. Collision layer "inspector", collides with "world".

enum State { PATROL, CHASE, SEARCH }

signal state_changed(new_state: State)

@export_group("Speed")
## Chase speed at alarm level 0 (px/s).
@export var base_speed: float = 55.0
## Extra speed per alarm level (px/s).
@export var speed_per_alarm_level: float = 12.0
## Walking speed while patrolling (px/s).
@export var patrol_speed: float = 34.0

@export_group("Behaviour")
## Points (world positions) he walks through, in a loop, while patrolling. Empty = stands still.
@export var patrol_points: PackedVector2Array = PackedVector2Array()
## Seconds he waits at every patrol point.
@export var patrol_wait: float = 1.2
## Seconds he searches at the last known position of a hiding player.
@export var search_time: float = 4.0
## How often he re-plans his path (s). Pathfinding is cheap, but there is no need to do it every frame.
@export var repath_interval: float = 0.3

## Where the player was last seen / hit. Valid if has_lead is true.
var last_known_player_position: Vector2 = Vector2.ZERO
var has_lead: bool = false
var state: State = State.PATROL

var _nav: NavGrid
var _player: Node2D
var _path: PackedVector2Array = PackedVector2Array()
var _path_index: int = 0
var _repath_left: float = 0.0
var _patrol_index: int = 0
var _wait_left: float = 0.0
var _search_left: float = 0.0

@onready var _catch_area: Area2D = $CatchArea


func _ready() -> void:
	Events.player_spotted.connect(_on_player_spotted)
	_catch_area.body_entered.connect(_on_catch_area_body_entered)


func _physics_process(delta: float) -> void:
	if GameState.is_game_over:
		velocity = Vector2.ZERO
		return
	match state:
		State.PATROL:
			_patrol(delta)
		State.CHASE:
			_chase(delta)
		State.SEARCH:
			_search(delta)
	move_and_slide()


func current_speed() -> float:
	return base_speed + speed_per_alarm_level * GameState.alarm_level


func is_chasing() -> bool:
	return state == State.CHASE


# --- States ------------------------------------------------------------------

func _patrol(delta: float) -> void:
	if patrol_points.is_empty():
		velocity = Vector2.ZERO
		return
	if _wait_left > 0.0:
		_wait_left -= delta
		velocity = Vector2.ZERO
		return
	var target: Vector2 = patrol_points[_patrol_index]
	if global_position.distance_to(target) < 6.0:
		_patrol_index = (_patrol_index + 1) % patrol_points.size()
		_wait_left = patrol_wait
		_path = PackedVector2Array()
		velocity = Vector2.ZERO
		return
	_follow(target, patrol_speed, delta)


func _chase(delta: float) -> void:
	var target: Vector2 = last_known_player_position
	var knows_where: bool = _player_visible_to_him()
	if knows_where:
		target = _player.global_position
		last_known_player_position = target
	if global_position.distance_to(target) < 8.0 and not knows_where:
		_set_state(State.SEARCH)
		_search_left = search_time
		velocity = Vector2.ZERO
		return
	_follow(target, current_speed(), delta)


func _search(delta: float) -> void:
	velocity = Vector2.ZERO
	_search_left -= delta
	if _search_left <= 0.0:
		_set_state(State.PATROL)
		_path = PackedVector2Array()


## Walk along an A* path to `target` at `speed`.
func _follow(target: Vector2, speed: float, delta: float) -> void:
	_repath_left -= delta
	if _repath_left <= 0.0 or _path.is_empty():
		_repath_left = repath_interval
		_replan(target)
	if _path.is_empty():
		# No way (closed door, ...): wait; if the target is close and clear, walk straight to it.
		velocity = Vector2.ZERO
		return
	# Skip the path points we have already reached.
	while _path_index < _path.size() - 1 and global_position.distance_to(_path[_path_index]) < 4.0:
		_path_index += 1
	var waypoint: Vector2 = _path[_path_index]
	# The last point of the path is a cell center: replace it with the exact target.
	if _path_index == _path.size() - 1:
		waypoint = target
	var to_waypoint: Vector2 = waypoint - global_position
	velocity = to_waypoint.normalized() * speed if to_waypoint.length() > 1.0 else Vector2.ZERO


func _replan(target: Vector2) -> void:
	if _nav == null or not is_instance_valid(_nav):
		_nav = get_tree().get_first_node_in_group("nav_grid") as NavGrid
	if _nav == null:
		# No grid (e.g. a tiny test scene): walk straight to the target.
		_path = PackedVector2Array([global_position, target])
		_path_index = 1
		return
	_path = _nav.find_path(global_position, target)
	_path_index = 1 if _path.size() > 1 else 0


func _player_visible_to_him() -> bool:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player == null:
		return false
	return not GameState.is_player_hidden or GameState.is_lockdown


func _set_state(new_state: State) -> void:
	if new_state == state:
		return
	state = new_state
	state_changed.emit(new_state)


# --- Signals -----------------------------------------------------------------

func _on_player_spotted(spotted_position: Vector2) -> void:
	last_known_player_position = spotted_position
	has_lead = true
	_repath_left = 0.0
	_set_state(State.CHASE)


func _on_catch_area_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	# A hidden player can not be caught, unless it is lockdown.
	if GameState.is_player_hidden and not GameState.is_lockdown:
		return
	Events.player_caught.emit()
