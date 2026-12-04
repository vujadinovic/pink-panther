class_name Vision
extends RefCounted
## Line of sight and "can this character see that one". Sight is a 360 degree circle.

## Walls and closed doors.
const WORLD_MASK: int = 1
## The eye of the viewer, above his feet (px).
const EYE_OFFSET := Vector2(0.0, -8.0)
## Target points checked for line of sight: feet and body center (px above the feet).
const TARGET_OFFSETS: Array[Vector2] = [Vector2.ZERO, Vector2(0.0, -40.0)]


static func has_line_of_sight(space: PhysicsDirectSpaceState2D, from: Vector2, to: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(from, to, WORLD_MASK)
	return space.intersect_ray(query).is_empty()


static func can_see(viewer: Character, target: Character) -> bool:
	if MatchState.phase == MatchTypes.Phase.ENDED:
		return true
	if MatchState.is_revealed(target.role):
		return true
	if MatchState.is_invisible(target.role):
		return false
	if viewer.global_position.distance_to(target.global_position) > viewer.get_vision_radius():
		return false
	var space: PhysicsDirectSpaceState2D = viewer.get_world_2d().direct_space_state
	var eye: Vector2 = viewer.global_position + EYE_OFFSET
	for offset: Vector2 in TARGET_OFFSETS:
		if has_line_of_sight(space, eye, target.global_position + offset):
			return true
	return false
