class_name CutsceneActor
extends Node2D
## A stand-in for a character during an end-of-round animation (the catch, the escape through the floor hatch).
## The real character keeps being driven by its owner and by the network (position, facing, animation), so the
## animation hides his Visual and shows this actor instead: it has the same frames (idle, breathing idle, walk,
## roll) but every pose is set by the animation. Origin = feet, like a Character. The actors are visual only: no
## collision, nothing is synced. Every peer builds the same animation from the synced positions.

const DIRS: Array[String] = [
	"east", "south_east", "south", "south_west", "west", "north_west", "north", "north_east",
]
## Sprite scale (the same 1.4 as PantherVisual / ClouseauVisual).
const SPRITE_SCALE: float = 1.4
const FRAME_SIZE: int = 64
const WALK_FRAMES: Dictionary = {Roles.PANTHER: 9, Roles.CLOUSEAU: 8}
const ROLL_FRAMES: int = 16

const FLASH_SHADER: String = """
shader_type canvas_item;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	c.rgb = mix(c.rgb, vec3(1.0), flash);
	COLOR = c * COLOR;
}
"""

## Loaded frames: path -> Texture2D (shared by every actor).
static var _textures: Dictionary = {}

var role: StringName = Roles.PANTHER
## The flat shadow under his feet, 0..1 (0 = none: he is in the air or in a hole).
var shadow_alpha: float = 1.0:
	set(value):
		shadow_alpha = value
		queue_redraw()

var _sprite: Sprite2D
var _material: ShaderMaterial


## Direction index (0 = east, 2 = south, 4 = west, 6 = north) for a vector; south when it is zero.
static func dir_index(direction: Vector2) -> int:
	if direction == Vector2.ZERO:
		return 2
	return posmod(roundi(direction.angle() / (PI / 4.0)), 8)


## Hide (or bring back) everything a real character draws: his sprite, his shadow and the diamond over his head.
## The animations hide the real one and show a CutsceneActor instead.
## (`real` is untyped: the round may free the character before the animation ends.)
static func set_real_hidden(real: Variant, do_hide: bool) -> void:
	if not is_instance_valid(real):
		return
	var character: Character = real as Character
	if character.get_visual() != null:
		character.get_visual().visible = not do_hide
	var shadow: Node2D = character.get_node_or_null("Shadow") as Node2D
	if shadow != null:
		shadow.visible = not do_hide
	var carry: Node2D = character.get_node_or_null("CarryIcon") as Node2D
	if carry != null:
		carry.visible = not do_hide and MatchState.diamond_holder == Roles.PANTHER


static func make(actor_role: StringName) -> CutsceneActor:
	var actor := CutsceneActor.new()
	actor.role = actor_role
	actor.name = "Cutscene" + String(actor_role).capitalize()
	return actor


func _ready() -> void:
	var shader := Shader.new()
	shader.code = FLASH_SHADER
	_material = ShaderMaterial.new()
	_material.shader = shader
	_sprite = Sprite2D.new()
	_sprite.name = "Sprite"
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.material = _material
	add_child(_sprite)
	idle(2)


func _draw() -> void:
	if shadow_alpha > 0.0:
		draw_colored_polygon(DrawUtil.ellipse(Vector2.ZERO, Vector2(30.0, 12.0), 12), Color(0.0, 0.0, 0.0, 0.35 * shadow_alpha))


## Standing frame; `breath` shows the breath-in frame.
func idle(dir: int, breath: bool = false) -> void:
	_set_texture(_idle_path(dir, breath))


## Walk frame `frame` (wraps).
func walk(dir: int, frame: int) -> void:
	_set_texture("%s/walk/%s/%d.png" % [_root(), DIRS[dir], posmod(frame, WALK_FRAMES[role])])


## Roll frame `frame` (0..15, one full turn).
func roll(dir: int, frame: int) -> void:
	_set_texture("%s/roll/%s/%d.png" % [_root(), DIRS[dir], clampi(frame, 0, ROLL_FRAMES - 1)])


## Where the sprite sits: `offset` moves it (px, y down), `scale_mult` scales it about the feet. `clip_y` cuts
## everything below that line (px below the actor's origin, in the actor's own space): a character sinking into
## a hole is hidden below the hole's near edge. INF = no cut.
func set_pose(offset: Vector2 = Vector2.ZERO, scale_mult: float = 1.0, clip_y: float = INF) -> void:
	if _sprite == null:
		return
	var s: float = SPRITE_SCALE * scale_mult
	_sprite.scale = Vector2(s, s)
	_sprite.position = Vector2(-FRAME_SIZE * 0.5 * s, -FRAME_SIZE * s) + offset
	var rows: float = float(FRAME_SIZE)
	var cut: float = offset.y - clip_y
	if clip_y < INF and cut > 0.0:
		rows = float(FRAME_SIZE) - cut / s
	_sprite.visible = rows > 0.5
	_sprite.region_enabled = rows < float(FRAME_SIZE)
	if _sprite.region_enabled:
		_sprite.region_rect = Rect2(0.0, 0.0, float(FRAME_SIZE), maxf(rows, 1.0))


## White flash, 0..1.
func set_flash(value: float) -> void:
	if _material != null:
		_material.set_shader_parameter("flash", value)


## Darken the sprite (0 = black, 1 = normal): a character going down a dark shaft.
func set_brightness(value: float) -> void:
	if _sprite != null:
		_sprite.modulate = Color(value, value, value, 1.0)


func _root() -> String:
	return "res://assets/player_64" if role == Roles.PANTHER else "res://assets/inspector_64"


func _idle_path(dir: int, breath: bool) -> String:
	if role == Roles.PANTHER:
		return "res://assets/player_64/%s/%s.png" % ["idle_b" if breath else "idle", DIRS[dir]]
	return "res://assets/inspector_64/%s%s.png" % ["idle_b/" if breath else "", DIRS[dir]]


func _set_texture(path: String) -> void:
	if _sprite == null:
		return
	if not _textures.has(path):
		_textures[path] = load(path) as Texture2D
	_sprite.texture = _textures[path]
