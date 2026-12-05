class_name ClouseauThrow
extends Node2D
## Base of the world objects made by Clouseau's three throwing abilities (net, lasso, lure).
## It exists on every peer (spawn_world_object), plays the whole animation (arm, thrown thing, rope) and
## reacts to the Panther's effects. **Only the authority judges a hit** (it asks MatchState for an effect);
## the other peers follow the effect, so every peer shows the same thing.
## Coordinates: `head` is a global position on the ground; things are drawn a little above it.

const TILE: float = 64.0
const OUTLINE := Color("1b1020")
const ROPE_COLOR := Color("d9b878")
const ROPE_DARK := Color("8e562c")
const NET_COLOR := Color("efe3c4")
## Where on the Panther's body (above his feet) ropes and nets wrap around.
const PANTHER_BODY := Vector2(0.0, -30.0)
## Height of a thrown thing above the ground (px).
const AIR_HEIGHT: float = 24.0
## Collision layer of the walls (they stop a throw).
const WALL_MASK: int = 1

var dir: Vector2 = Vector2.RIGHT
var stage: int = 0
var stage_time: float = 0.0
## Global ground position of the thrown end (net, loop, sparkle).
var head: Vector2 = Vector2.ZERO
var clouseau: Character
var panther: Character
var rig: ClouseauArmRig


func _init() -> void:
	z_index = 1
	# After the characters moved, so the leash can correct them in the same frame.
	process_physics_priority = 100


## Called by AbilitySlots after the object is in the tree. `data`: dir (Vector2) + the numbers of the ability.
func setup(data: Dictionary) -> void:
	dir = (data.get("dir", Vector2.RIGHT) as Vector2).normalized()
	clouseau = Character.find(get_tree(), Roles.CLOUSEAU)
	panther = Character.find(get_tree(), Roles.PANTHER)
	if clouseau == null:
		queue_free()
		return
	rig = ClouseauArmRig.for_character(clouseau)
	_begin(data)


func _physics_process(delta: float) -> void:
	stage_time += delta
	if not is_instance_valid(clouseau):
		queue_free()
		return
	_tick(delta)
	queue_redraw()


## Virtual: start the animation (the object is in the tree and `dir` is set).
func _begin(_data: Dictionary) -> void:
	pass


## Virtual: one physics frame.
func _tick(_delta: float) -> void:
	pass


func _enter(new_stage: int) -> void:
	stage = new_stage
	stage_time = 0.0


## Stop posing the arm and remove the object.
func _finish() -> void:
	if rig != null:
		rig.release(self)
	queue_free()


func _exit_tree() -> void:
	if rig != null and is_instance_valid(rig):
		rig.release(self)


func _hand() -> Vector2:
	return rig.get_hand_global() if rig != null else clouseau.global_position


## The Panther's body center (where nets and loops close), global.
func _panther_body() -> Vector2:
	return panther.global_position + PANTHER_BODY if panther != null else head


## True if the Panther can be hit now (alive, playing, catchable).
func _panther_hittable() -> bool:
	return panther != null and MatchState.is_playing() and MatchState.is_catchable(Roles.PANTHER)


## Move `from` to `to` but stop at the first wall. Returns the end point; `blocked` says if a wall stopped it.
func _sweep(from: Vector2, to: Vector2) -> Dictionary:
	var query := PhysicsRayQueryParameters2D.create(from, to, WALL_MASK)
	var hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return {"point": to, "blocked": false}
	var back: Vector2 = (from - to).normalized() * 3.0
	return {"point": (hit["position"] as Vector2) + back, "blocked": true}


# ----- drawing -----

## A rope from `from` to `to` (global) that hangs a little (`sag` px).
func _draw_rope(from: Vector2, to: Vector2, sag: float, width: float = 3.0) -> void:
	var points := PackedVector2Array()
	var steps: int = 14
	for i in steps + 1:
		var t: float = float(i) / float(steps)
		var p: Vector2 = from.lerp(to, t) + Vector2(0.0, sin(t * PI) * sag)
		points.append(to_local(p))
	draw_polyline(points, OUTLINE, width + 2.5)
	draw_polyline(points, ROPE_COLOR, width)


## A net disc: rim with weights, radial strands, rings. `squash` flattens it (0.75 on the ground).
func _draw_net(center: Vector2, radius: float, spin: float, squash: float, alpha: float = 1.0) -> void:
	_draw_net_part(center, radius, spin, squash, alpha, 0.0, TAU)


## A piece of the net disc: the part of the circle from `start_angle` over `sweep` radians
## (TAU = all of it; PI = a half, with a straight cut edge).
func _draw_net_part(center: Vector2, radius: float, spin: float, squash: float, alpha: float,
		start_angle: float, sweep: float) -> void:
	var local: Vector2 = to_local(center)
	var partial: bool = sweep < TAU - 0.01
	var steps: int = maxi(int(16.0 * sweep / TAU), 3)
	var fill := PackedVector2Array()
	if partial:
		fill.append(local)
	for i in steps + (1 if partial else 0):
		var angle: float = start_angle + sweep * float(i) / float(steps)
		fill.append(local + Vector2(cos(angle) * radius, sin(angle) * radius * squash))
	draw_colored_polygon(fill, Color(NET_COLOR, 0.18 * alpha))
	for pass_index in 2:
		var color: Color = OUTLINE if pass_index == 0 else Color(NET_COLOR, alpha)
		var width: float = 4.0 if pass_index == 0 else 2.0
		for ring in 3:
			var r: float = radius * float(ring + 1) / 3.0
			var points := PackedVector2Array()
			for i in steps + 1:
				var angle: float = start_angle + sweep * float(i) / float(steps)
				points.append(local + Vector2(cos(angle) * r, sin(angle) * r * squash))
			draw_polyline(points, color, width)
		for i in 8:
			var angle: float = spin + TAU * float(i) / 8.0
			if partial and fposmod(angle - start_angle, TAU) > sweep:
				continue
			draw_line(local, local + Vector2(cos(angle) * radius, sin(angle) * radius * squash), color, width)
		if partial:
			# The straight cut edge.
			for edge_angle: float in [start_angle, start_angle + sweep]:
				draw_line(local, local + Vector2(cos(edge_angle) * radius, sin(edge_angle) * radius * squash), color, width)
	for i in 8:
		var angle: float = spin + TAU * float(i) / 8.0
		if partial and fposmod(angle - start_angle, TAU) > sweep:
			continue
		var weight: Vector2 = local + Vector2(cos(angle) * radius, sin(angle) * radius * squash)
		draw_circle(weight, 4.0, OUTLINE)
		draw_circle(weight, 2.4, Color(0.62, 0.6, 0.66, alpha))


## An open rope loop (lasso).
func _draw_loop(center: Vector2, radius: float, squash: float, width: float = 3.0) -> void:
	var local: Vector2 = to_local(center)
	var points := PackedVector2Array()
	for i in 25:
		var angle: float = TAU * float(i) / 24.0
		points.append(local + Vector2(cos(angle) * radius, sin(angle) * radius * squash))
	draw_polyline(points, OUTLINE, width + 2.5)
	draw_polyline(points, ROPE_COLOR, width)
	# The knot.
	var knot: Vector2 = local + Vector2(-radius, 0.0)
	draw_circle(knot, width + 1.5, OUTLINE)
	draw_circle(knot, width * 0.5 + 0.5, ROPE_DARK)
