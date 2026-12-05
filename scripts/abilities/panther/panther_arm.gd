class_name PantherArm
extends RefCounted
## Draws the Panther's pink arm for his overlay animations (the paint throw, the diamond pickup): two bones with
## an elbow (2-bone IK, like ClouseauArmRig), a thick dark outline, and a paw with three little toes, so the arm
## is one continuous limb from the shoulder to the paw instead of a stick. Static drawing helpers only.

const OUTLINE := Color("1b1020")
const FUR := Color("ff5fae")
const FUR_LIGHT := Color("ffa6d4")
const FUR_DARK := Color("c0306f")
const UPPER: float = 17.0
const FORE: float = 17.0
## The longest the arm can reach (px).
const REACH: float = UPPER + FORE - 0.5


## Draw an arm on `canvas` from `shoulder` to `hand` (both in the canvas' space). `bend` is +1 or -1: which side the
## elbow sticks out to. Returns the paw position (it stops at REACH when the hand target is farther).
static func draw_arm(canvas: CanvasItem, shoulder: Vector2, hand: Vector2, bend: float, alpha: float = 1.0) -> Vector2:
	var to_hand: Vector2 = hand - shoulder
	var distance: float = clampf(to_hand.length(), 8.0, REACH)
	var direction: Vector2 = to_hand.normalized() if to_hand.length() > 0.001 else Vector2.DOWN
	var paw: Vector2 = shoulder + direction * distance
	# Where the elbow sits: the circle intersection of the two bones.
	var along: float = (distance * distance + UPPER * UPPER - FORE * FORE) / (2.0 * distance)
	var height: float = sqrt(maxf(UPPER * UPPER - along * along, 0.0))
	var elbow: Vector2 = shoulder + direction * along + direction.orthogonal() * height * bend
	var outline := Color(OUTLINE, alpha)
	# Outline first (both bones), then the fur, so the elbow joint has no seam.
	canvas.draw_line(shoulder, elbow, outline, 10.0)
	canvas.draw_line(elbow, paw, outline, 10.0)
	canvas.draw_circle(elbow, 5.5, outline)
	canvas.draw_line(shoulder, elbow, Color(FUR, alpha), 6.0)
	canvas.draw_line(elbow, paw, Color(FUR, alpha), 6.0)
	canvas.draw_circle(elbow, 3.2, Color(FUR, alpha))
	# a lit edge on top of the upper arm and a darker one under the forearm
	var up: Vector2 = (elbow - shoulder).orthogonal().normalized() * 2.0
	canvas.draw_line(shoulder - up, elbow - up, Color(FUR_LIGHT, alpha), 1.6)
	canvas.draw_line(elbow + up, paw + up, Color(FUR_DARK, alpha), 1.6)
	_draw_paw(canvas, paw, (paw - elbow).normalized(), alpha)
	return paw


## The paw: a round hand with three toes toward `direction`.
static func _draw_paw(canvas: CanvasItem, at: Vector2, direction: Vector2, alpha: float) -> void:
	var side: Vector2 = direction.orthogonal()
	var outline := Color(OUTLINE, alpha)
	for k in [-1.0, 0.0, 1.0]:
		var toe: Vector2 = at + direction * 4.5 + side * 3.6 * k - direction * absf(k) * 0.8
		canvas.draw_circle(toe, 3.0, outline)
	canvas.draw_circle(at, 6.2, outline)
	for k in [-1.0, 0.0, 1.0]:
		var toe: Vector2 = at + direction * 4.5 + side * 3.6 * k - direction * absf(k) * 0.8
		canvas.draw_circle(toe, 1.8, Color(FUR, alpha))
	canvas.draw_circle(at, 4.4, Color(FUR, alpha))
	canvas.draw_circle(at - direction * 0.5 - side * 1.0, 1.4, Color(FUR_LIGHT, alpha))
