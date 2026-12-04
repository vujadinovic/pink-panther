class_name PaintTestGuard
extends CharacterBody2D
## TEST ONLY (area A): a stand-in guard, so puddles and noise can be tried
## without area C's branch. In group "guards", on layer "guards", with
## on_noise(position) and slip(seconds). It walks back and forth, walks to a
## noise it hears, and stands still while stunned. It never catches anyone.

## Half of the patrol path, left and right of where it starts (px).
@export var patrol_distance: float = 192.0
## Walking speed (px/s).
@export var speed: float = 140.0

var heard_noise: bool = false
var stun_left: float = 0.0

var _home: Vector2 = Vector2.ZERO
var _direction: float = 1.0
var _target: Vector2 = Vector2.INF
var _question_left: float = 0.0
var _clock: float = 0.0


func _ready() -> void:
	add_to_group("guards")
	collision_layer = 1 << 9
	collision_mask = 1
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 18.0
	shape.shape = circle
	shape.position = Vector2(0.0, -12.0)
	add_child(shape)
	_home = global_position
	Events.noise_made.connect(_on_noise_made)


func on_noise(noise_position: Vector2) -> void:
	heard_noise = true
	_target = noise_position
	_question_left = 2.0


func slip(seconds: float) -> void:
	stun_left = maxf(stun_left, seconds)


func is_stunned() -> bool:
	return stun_left > 0.0


func _on_noise_made(noise_position: Vector2, radius: float) -> void:
	if global_position.distance_to(noise_position) <= radius:
		on_noise(noise_position)


func _physics_process(delta: float) -> void:
	_clock += delta
	stun_left = maxf(stun_left - delta, 0.0)
	_question_left = maxf(_question_left - delta, 0.0)
	velocity = Vector2.ZERO
	if stun_left <= 0.0:
		if _target != Vector2.INF:
			if global_position.distance_to(_target) < 8.0:
				_target = Vector2.INF
			else:
				velocity = global_position.direction_to(_target) * speed
		else:
			if global_position.x > _home.x + patrol_distance:
				_direction = -1.0
			elif global_position.x < _home.x - patrol_distance:
				_direction = 1.0
			velocity = Vector2(_direction * speed, 0.0)
	move_and_slide()
	queue_redraw()


func _draw() -> void:
	draw_colored_polygon(DrawUtil.ellipse(Vector2.ZERO, Vector2(22.0, 9.0), 14), Color(0, 0, 0, 0.35))
	var tilt: float = sin(_clock * 20.0) * 4.0 if is_stunned() else 0.0
	var body := Rect2(-16.0 + tilt, -48.0, 32.0, 44.0)
	draw_rect(body.grow(3.0), Color("161a2b"))
	draw_rect(body, Color("7d8299"))
	draw_colored_polygon(DrawUtil.ellipse(Vector2(tilt, -58.0), Vector2(12.0, 11.0), 16), Color("d9a77e"))
	var font: Font = ThemeDB.fallback_font
	if is_stunned():
		for i in 3:
			var angle: float = _clock * 5.0 + TAU * float(i) / 3.0
			var star: Vector2 = Vector2(cos(angle) * 20.0, -78.0 + sin(angle) * 6.0)
			draw_rect(Rect2(star - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), Color("ffe066"))
	elif _question_left > 0.0:
		draw_string_outline(font, Vector2(-20.0, -78.0), "?", HORIZONTAL_ALIGNMENT_CENTER, 40.0, 40, 8, Color.BLACK)
		draw_string(font, Vector2(-20.0, -78.0), "?", HORIZONTAL_ALIGNMENT_CENTER, 40.0, 40, Color("ffe066"))
	draw_string_outline(font, Vector2(-100.0, 26.0), "guard (dummy)", HORIZONTAL_ALIGNMENT_CENTER, 200.0, 18, 5, Color.BLACK)
	draw_string(font, Vector2(-100.0, 26.0), "guard (dummy)", HORIZONTAL_ALIGNMENT_CENTER, 200.0, 18, Color.WHITE)
