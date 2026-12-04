@tool
class_name Prop
extends StaticBody2D
## Furniture of the jewelry store (owned by area C): display cases, counters, safes, pedestals, tables,
## plants, sofas. Origin = bottom center (the floor point under it). It blocks the player and the
## inspector with a small footprint at its base (layer "world"), like the Gungeon 3/4 look.
## The sprite comes from assets/props/props.png (art at 2 px per world unit).

const ATLAS: Texture2D = preload("res://assets/props/props.png")
const ATLAS_HEIGHT: int = 56
const HD: float = 2.0
## kind -> [x in the atlas, frame width in art px, footprint width, footprint depth] (footprint in world units).
const KINDS: Dictionary = {
	"display_case": [0, 32, 14.0, 6.0],
	"counter": [32, 64, 30.0, 6.0],
	"safe": [96, 32, 14.0, 6.0],
	"pedestal": [128, 40, 12.0, 6.0],
	"table": [168, 40, 18.0, 8.0],
	"plant": [208, 32, 8.0, 5.0],
	"sofa": [240, 48, 24.0, 6.0],
}

@export_enum("display_case", "counter", "safe", "pedestal", "table", "plant", "sofa") var kind: String = "display_case":
	set(value):
		kind = value
		_rebuild()

var _sprite: Sprite2D
var _shape: CollisionShape2D


func _ready() -> void:
	add_to_group("props")  # the inspector's NavGrid keeps prop footprints solid
	collision_layer = 1  # world
	collision_mask = 0
	_sprite = Sprite2D.new()
	_sprite.name = "Sprite"
	_sprite.texture = ATLAS
	_sprite.region_enabled = true
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)
	_shape = CollisionShape2D.new()
	_shape.name = "Footprint"
	_shape.shape = RectangleShape2D.new()
	add_child(_shape)
	_rebuild()


func _rebuild() -> void:
	if _sprite == null or not KINDS.has(kind):
		return
	var info: Array = KINDS[kind]
	var width: int = info[1]
	_sprite.region_rect = Rect2(info[0], 0, width, ATLAS_HEIGHT)
	_sprite.scale = Vector2.ONE / HD
	_sprite.position = Vector2(-width / HD * 0.5, -ATLAS_HEIGHT / HD)
	var rect := _shape.shape as RectangleShape2D
	rect.size = Vector2(info[2], info[3])
	_shape.position = Vector2(0.0, -float(info[3]) * 0.5)
	# Only the prop's top matters for sorting: how tall it stands (for pickups placed on it).


## How high above the floor point the top surface is (where items lie), in world units.
func top_height() -> float:
	match kind:
		"display_case": return 12.0
		"counter": return 15.0
		"safe": return 20.0
		"pedestal": return 21.0
		"table": return 12.0
		_: return 0.0
