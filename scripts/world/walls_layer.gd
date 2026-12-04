@tool
class_name WallsLayer
extends TileMapLayer
## Wall TileMapLayer with automatic 3/4 "Gungeon" look (owned by area C).
##
## Atlas (see assets/world/world_tiles.png, 32 px tiles, tile set world_tileset.tres):
##  - walls: columns 4/5/6 = TOP / FACE_UPPER / FACE_LOWER, one ROW per wall style (0 brick, 1 wood,
##    2 steel, 3 cream stone). The row you paint is kept: paint a TOP tile in the row you want.
##  - floors: columns 0..3 = A, B, A with shadow, B with shadow, one ROW per floor type.
##
## retile() picks, for every wall cell (keeping its style row):
##  - FACE_LOWER if the cell below is floor,
##  - FACE_UPPER if the cell below is a FACE_LOWER (faces are 2 tiles tall, so a horizontal wall is 3 tiles
##    thick: top + upper face + lower face),
##  - TOP otherwise,
## and switches floor tiles directly under a wall to their shadow variant.
## It runs automatically when the game starts. In the editor, use the "Retile walls" button, then save.

const SOURCE_ID: int = 0
const COL_TOP: int = 4
const COL_FACE_UPPER: int = 5
const COL_FACE_LOWER: int = 6
const WALL_STYLES: int = 4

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
	var cells: Array[Vector2i] = get_used_cells()
	var lower: Dictionary = {}
	for cell: Vector2i in cells:
		var below: Vector2i = cell + Vector2i.DOWN
		if not is_wall(below) and is_floor(below):
			lower[cell] = true
	for cell: Vector2i in cells:
		var style: int = clampi(get_cell_atlas_coords(cell).y, 0, WALL_STYLES - 1)
		var col: int = COL_TOP
		if lower.has(cell):
			col = COL_FACE_LOWER
		elif lower.has(cell + Vector2i.DOWN):
			col = COL_FACE_UPPER
		set_cell(cell, SOURCE_ID, Vector2i(col, style))

	if floor_layer == null:
		return
	for cell: Vector2i in floor_layer.get_used_cells():
		if floor_layer.get_cell_source_id(cell) != SOURCE_ID:
			continue
		var atlas: Vector2i = floor_layer.get_cell_atlas_coords(cell)
		if atlas.x > 3:
			continue
		# Checker parity (A/B) is kept, the shadow variant is picked here.
		var coords := Vector2i((atlas.x & 1) + (2 if is_wall(cell + Vector2i.UP) else 0), atlas.y)
		if coords != atlas:
			floor_layer.set_cell(cell, SOURCE_ID, coords)
