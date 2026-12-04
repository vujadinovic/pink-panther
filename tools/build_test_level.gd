extends SceneTree
## Paints the Floor and Walls TileMapLayers of the test level from the ASCII
## layout below and re-saves the scene. Only tiles change: every other node
## (player, traps, doors, ...) is kept as it is in the scene.
## Run:  godot --headless --script res://tools/build_test_level.gd
##
## Legend:  '#' wall   '.' floor   ' ' nothing
## Horizontal walls are 2 tiles thick (dark top + light face), vertical walls 1.

const LEVEL_PATH := "res://scenes/world/test_level.tscn"
const SOURCE_ID := 0

const LAYOUT: Array[String] = [
	"                  ####################",  # 0   room C (vault) top wall
	"                  ####################",  # 1
	"                  #..................#",  # 2
	"                  #..................#",  # 3
	"                  #..................#",  # 4
	"                  #..................#",  # 5
	"                  #..................#",  # 6
	"                  #..................#",  # 7
	"                  #..................#",  # 8
	"                  #..................#",  # 9
	"                  #..................#",  # 10
	"##########################..##########",  # 11  door gap at x 26-27
	"##########################..##########",  # 12
	"#................#...................#",  # 13  room A | room B
	"#................#...................#",  # 14
	"#................#...................#",  # 15
	"#................#...................#",  # 16
	"#....................................#",  # 17  opening A <-> B
	"#....................................#",  # 18
	"#....................................#",  # 19
	"#................#...................#",  # 20
	"#................#...................#",  # 21
	"#................#...................#",  # 22
	"#................#...................#",  # 23
	"######################################",  # 24
]


func _initialize() -> void:
	var packed := load(LEVEL_PATH) as PackedScene
	# Edit-state instantiation, so re-packing only saves real overrides of sub-scenes.
	var level_root := packed.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	var floor_layer := level_root.get_node("Floor") as TileMapLayer
	var walls := level_root.get_node("World/Walls") as TileMapLayer

	floor_layer.clear()
	walls.clear()
	for y in LAYOUT.size():
		var row: String = LAYOUT[y]
		for x in row.length():
			var cell := Vector2i(x, y)
			match row[x]:
				"#":
					walls.set_cell(cell, SOURCE_ID, Vector2i(2, 0))
				".":
					floor_layer.set_cell(cell, SOURCE_ID, Vector2i(0, 0))

	walls.set("floor_layer", floor_layer)
	walls.call("retile")

	var out := PackedScene.new()
	var err := out.pack(level_root)
	if err == OK:
		err = ResourceSaver.save(out, LEVEL_PATH)
	print("Saved %s (%s)" % [LEVEL_PATH, error_string(err)])
	level_root.free()
	quit(0 if err == OK else 1)
