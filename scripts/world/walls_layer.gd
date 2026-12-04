@tool
class_name WallsLayer
extends TileMapLayer
## Wall TileMapLayer with automatic 3/4 "Gungeon" look (owned by area C).
##
## Paint walls with ANY wall tile. retile() then picks, per cell:
##  - WALL_FACE (light front face) if the cell below is floor,
##  - WALL_TOP  (dark top) otherwise,
## and gives floor tiles directly under a wall a shadow variant.
## Everything here works in tile cells, so it does not depend on the tile size
## (64 x 64 px). It runs automatically when the game starts. In the editor, use the
## "Retile walls" button in the Inspector, then save the scene.

const SOURCE_ID: int = 0
const FLOOR_A := Vector2i(0, 0)
const FLOOR_B := Vector2i(1, 0)
const WALL_TOP := Vector2i(2, 0)
const WALL_FACE := Vector2i(3, 0)
const FLOOR_A_SHADOW := Vector2i(0, 1)
const FLOOR_B_SHADOW := Vector2i(1, 1)
const BASE_FLOOR_TILES: Array[Vector2i] = [FLOOR_A, FLOOR_B, FLOOR_A_SHADOW, FLOOR_B_SHADOW]

## The floor layer (used to decide where faces go, and for floor shadows).
@export var floor_layer: TileMapLayer
## Retile when the game starts (cheap; keeps faces right even if you forget the button).
@export var retile_on_ready: bool = true
@export_tool_button("Retile walls", "TileMap") var retile_button: Callable = retile


func _ready() -> void:
	if retile_on_ready and not Engine.is_editor_hint():
		retile()


func is_wall(cell: Vector2i) -> bool:
	return get_cell_source_id(cell) != -1


func is_floor(cell: Vector2i) -> bool:
	return floor_layer != null and floor_layer.get_cell_source_id(cell) != -1


func retile() -> void:
	for cell: Vector2i in get_used_cells():
		var below: Vector2i = cell + Vector2i.DOWN
		var face: bool = not is_wall(below) and is_floor(below)
		set_cell(cell, SOURCE_ID, WALL_FACE if face else WALL_TOP)

	if floor_layer == null:
		return
	for cell: Vector2i in floor_layer.get_used_cells():
		# Leave custom floor tiles alone; only re-pick the base checker tiles.
		if floor_layer.get_cell_source_id(cell) != SOURCE_ID:
			continue
		if not BASE_FLOOR_TILES.has(floor_layer.get_cell_atlas_coords(cell)):
			continue
		var checker_a: bool = posmod(cell.x + cell.y, 2) == 0
		var shadow: bool = is_wall(cell + Vector2i.UP)
		var coords: Vector2i
		if shadow:
			coords = FLOOR_A_SHADOW if checker_a else FLOOR_B_SHADOW
		else:
			coords = FLOOR_A if checker_a else FLOOR_B
		floor_layer.set_cell(cell, SOURCE_ID, coords)
