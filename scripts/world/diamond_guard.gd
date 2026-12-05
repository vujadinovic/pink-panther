class_name DiamondGuard
extends StaticBody2D
## The security perimeter around the diamond: Clouseau may not come within 2 tiles of it (measured from his feet to
## the diamond's base) until the Panther has taken it, and for LINGER_TIME (5 s, the length of the alarm) after that. An invisible wall on physics layer 6 (`DiamondGuard.LAYER`)
## that only Clouseau's body masks in (Match adds the bit to his `collision_mask`, so the frozen character files
## stay as they are); the Panther walks through. On the floor it is a hazard-tape ring that stays for the 5 s after the
## diamond is taken, then fades out together with the wall. Every peer builds it; only the peer that moves Clouseau feels it.

## Physics layer 6 (bit 32): "diamond_guard". Only Clouseau's mask has it.
const LAYER: int = 32
## Radius of the keep-out circle in tiles (from his feet to the diamond's base).
const RADIUS_TILES: float = 2.0
## Radius of Clouseau's body circle (px) and its height over his feet: the wall is smaller by the body.
const BODY_RADIUS: float = 16.0
const BODY_LIFT: float = 12.0
const TAPE_RED := Color("e2354b")
const TAPE_DARK := Color("1b1020")
const DASHES: int = 28
## Seconds the wall and the ring stay after the Panther takes the diamond (the alarm lasts as long).
const LINGER_TIME: float = 5.0
## Seconds the ring takes to fade out after that.
const FADE_TIME: float = 0.6

var _clock: float = 0.0
var _fade: float = 1.0
var _taken: bool = false
## Seconds since the diamond was taken.
var _since_taken: float = 0.0


func _ready() -> void:
	collision_layer = LAYER
	collision_mask = 0
	var shape := CircleShape2D.new()
	shape.radius = RADIUS_TILES * Character.TILE - BODY_RADIUS
	var collider := CollisionShape2D.new()
	collider.name = "Zone"
	collider.position = Vector2(0.0, -BODY_LIFT)
	collider.shape = shape
	add_child(collider)
	MatchState.diamond_holder_changed.connect(_on_holder_changed)
	_on_holder_changed(MatchState.diamond_holder)


func _process(delta: float) -> void:
	_clock += delta
	if _taken:
		_since_taken += delta
		if _since_taken >= LINGER_TIME:
			# The wall goes (Clouseau may run to the Panther), the tape fades.
			($Zone as CollisionShape2D).disabled = true
			_fade -= delta / FADE_TIME
			if _fade <= 0.0:
				queue_free()
				return
	queue_redraw()


func _on_holder_changed(holder: StringName) -> void:
	if holder == &"" or _taken:
		return
	_taken = true
	_since_taken = 0.0


func _draw() -> void:
	var radius: float = RADIUS_TILES * Character.TILE
	var alpha: float = clampf(_fade, 0.0, 1.0)
	var pulse: float = 0.5 + 0.5 * sin(_clock * 3.0)
	# A faint red wash inside, so the area reads as "do not enter".
	draw_circle(Vector2.ZERO, radius, Color(TAPE_RED, (0.07 + 0.05 * pulse) * alpha))
	# Hazard tape: alternating red and dark dashes that creep around the circle.
	var step: float = TAU / float(DASHES)
	var turn: float = _clock * 0.25
	for i in DASHES:
		var from: float = turn + step * float(i)
		var color: Color = TAPE_RED if i % 2 == 0 else TAPE_DARK
		draw_arc(Vector2.ZERO, radius, from, from + step, 4, Color(color, 0.85 * alpha), 6.0)
	draw_arc(Vector2.ZERO, radius + 4.0, 0.0, TAU, 64, Color(TAPE_DARK, 0.6 * alpha), 2.0)
	draw_arc(Vector2.ZERO, radius - 4.0, 0.0, TAU, 64, Color(TAPE_DARK, 0.6 * alpha), 2.0)
