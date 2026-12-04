extends SceneTree
## Builds the five first-level prototypes in scenes/levels/ out of reusable room
## "sections": a 3x3 grid of rooms walked as a snake, starting in the vault.
## WARNING: this REWRITES the level scenes; hand edits in them are lost. Once a
## level is picked, stop using this tool and edit that scene in the editor.
## Run all:   godot --headless --script res://tools/build_level_prototypes.gd
## Run one:   godot --headless --script res://tools/build_level_prototypes.gd -- level_1_clock
##
## Room coordinates in the sections are pixels inside the room: 384 x 208, the
## doorways on the left and right are centered on y = 104. Rooms in the middle
## row are mirrored (walked from right to left). Keep hazards between x = 40 and
## x = 344: the margins are where the player can stop and look.

const TILE := 16
const ROOM_TILES := Vector2i(24, 13)
const ROOM := Vector2(384.0, 208.0)
const COLUMNS := 3
const ROWS := 3
const SOURCE_ID := 0
## Meta on the level root: the intended route, used by the playthrough test.
const ROUTE_META := "bot_route"

const SCENES: Dictionary[String, String] = {
	"camera": "res://scenes/traps/security_camera.tscn",
	"laser": "res://scenes/traps/laser_trap.tscn",
	"moving": "res://scenes/traps/moving_laser.tscn",
	"turret": "res://scenes/traps/laser_turret.tscn",
	"diamond": "res://scenes/world/interactables/diamond.tscn",
	"exit": "res://scenes/world/interactables/level_exit.tscn",
	"key": "res://scenes/world/interactables/key_pickup.tscn",
	"door": "res://scenes/world/interactables/door.tscn",
	"case": "res://scenes/world/props/display_case.tscn",
	"player": "res://scenes/player/player.tscn",
	"debug_hud": "res://scenes/ui/debug_hud.tscn",
	"level_hud": "res://scenes/ui/level_hud.tscn",
}

const KEY_COLORS: Array[String] = ["red", "blue", "green", "yellow"]


func _initialize() -> void:
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var failed: bool = false
	for level: Dictionary in _levels():
		if only.is_empty() or only.has(level["file"]):
			failed = _build(level) != OK or failed
	quit(1 if failed else 0)


# --- The five levels --------------------------------------------------------

func _levels() -> Array[Dictionary]:
	return [
		{
			"file": "level_1_clock", "root": "Level1Clock", "script": "level_base",
			"title": "1  CLOCKWORK", "objective": "E: steal the diamond. Then run the machine.",
			"escape": "Find the keys. Don't stop for long.",
			"tints": [Color(0.72, 0.4, 0.95, 0.09), Color(0.35, 0.55, 1.0, 0.09)],
			"rooms": ["twin", "spokes", "corridor", "crossfire", "twin", "spokes", "corridor", "crossfire"],
			"keys": [3, 6],
			"props": {},
		},
		{
			"file": "level_2_shadows", "root": "Level2Shadows", "script": "level_base",
			"title": "2  SHADOWS", "objective": "E: steal the diamond. Walls are your friends.",
			"escape": "Hop between shadows, roll through beams.",
			"tints": [Color(0.25, 0.85, 0.75, 0.09), Color(0.3, 0.45, 0.9, 0.09)],
			"rooms": ["spokes", "sweepers", "spokes", "corridor", "grid", "spokes", "aim", "corridor"],
			"keys": [1, 3, 6],
			"props": {},
		},
		{
			"file": "level_3_flip", "root": "Level3Flip", "script": "level_flip",
			"title": "3  FLIP", "objective": "E: steal the diamond. All quiet... for now.",
			"escape": "EVERYTHING IS ON. SPACE rolls through light.",
			"tints": [Color(0.3, 0.55, 1.0, 0.08), Color(1.0, 0.75, 0.3, 0.09)],
			"rooms": ["bars", "ring", "sweepers", "aim", "grid", "spiral", "bars", "crossfire"],
			"keys": [1, 3, 6],
			"props": {"camera_boost": 1.7, "chaser_delay": 15.0},
		},
		{
			"file": "level_4_two_routes", "root": "Level4TwoRoutes", "script": "level_base",
			"title": "4  TWO ROUTES", "objective": "E: steal the diamond. Every room: two ways.",
			"escape": "Top: short and watched. Bottom: long, with beams.",
			"tints": [Color(0.35, 0.9, 0.45, 0.08), Color(0.95, 0.4, 0.7, 0.09)],
			"rooms": ["fork_camera", "fork_turret", "ring", "fork_camera", "fork_turret", "aim", "fork_camera", "fork_turret"],
			"keys": [3, 6],
			"props": {},
		},
		{
			"file": "level_5_caught", "root": "Level5Caught", "script": "level_caught",
			"title": "5  CAUGHT", "objective": "E: steal the diamond. Slip out to the east.",
			"escape": "Quietly now... into the gallery.",
			"tints": [Color(0.35, 0.5, 1.0, 0.09), Color(1.0, 0.55, 0.3, 0.09)],
			"rooms": ["gallery", "aim", "bars", "spiral", "twin", "sweepers", "ring", "crossfire"],
			"keys": [3, 4, 6],
			"props": {"chaser_after_theft": false, "chaser_speed": 34.0, "door_delay": 2.5},
		},
	]


# --- Room sections ----------------------------------------------------------

## walls: tile rects inside the room. items: [scene, name, position, properties].
## path: left doorway pocket -> right doorway pocket, as segments that each end
## in a place to wait. key: [key position, way there from the right pocket].
func _section(kind: String) -> Dictionary:
	match kind:
		"vault":
			return {
				"walls": [Rect2i(4, 5, 1, 4)],
				"items": [
					["camera", "SecurityCamera", Vector2(208, 104),
						{"rotation_speed": 70.0, "start_angle": 128.0, "cone_angle": 75.0, "cone_range": 168.0, "detection_cooldown": 1.5}],
					["case", "CaseNorth", Vector2(200, 44), {}],
					["case", "CaseSouth", Vector2(200, 188), {}],
				],
				"path": [[Vector2(52, 66), Vector2(100, 46), Vector2(150, 18), Vector2(250, 18), Vector2(310, 56), Vector2(360, 104)]],
			}
		"twin":
			return {
				"walls": [Rect2i(11, 0, 2, 4), Rect2i(11, 9, 2, 4)],
				"items": [
					["camera", "CameraA", Vector2(124, 60),
						{"rotation_speed": 70.0, "start_angle": 20.0, "cone_angle": 68.0, "cone_range": 72.0, "reaction_time": 0.25}],
					["camera", "CameraB", Vector2(260, 148),
						{"rotation_speed": -70.0, "start_angle": 200.0, "cone_angle": 68.0, "cone_range": 72.0, "reaction_time": 0.25}],
				],
				"path": [[Vector2(62, 136), Vector2(116, 120), Vector2(160, 104), Vector2(224, 96), Vector2(268, 92), Vector2(324, 72), Vector2(360, 104)]],
				"key": [Vector2(180, 108), [Vector2(324, 72), Vector2(268, 92), Vector2(224, 96)]],
			}
		"spokes":
			return {
				"walls": [Rect2i(7, 5, 1, 3), Rect2i(16, 5, 1, 3), Rect2i(11, 2, 2, 2), Rect2i(11, 9, 2, 2)],
				"items": [
					["camera", "Camera", Vector2(192, 104),
						{"rotation_speed": 90.0, "start_angle": 300.0, "cone_angle": 100.0, "cone_range": 128.0, "reaction_time": 0.25}],
					["laser", "GateTop", Vector2(150, 1), {"angle_degrees": 90.0, "length": 40.0, "on_time": 0.8, "off_time": 0.7}],
					["laser", "GateEnd", Vector2(304, 1), {"angle_degrees": 90.0, "length": 206.0, "on_time": 0.9, "off_time": 0.8, "phase_offset": 0.6}],
				],
				"path": [
					[Vector2(60, 104), Vector2(96, 104)],
					[Vector2(100, 56), Vector2(130, 24), Vector2(192, 16), Vector2(250, 24), Vector2(290, 60), Vector2(290, 104)],
					[Vector2(330, 104), Vector2(360, 104)],
				],
				"key": [Vector2(236, 192), [Vector2(330, 104), Vector2(290, 120), Vector2(280, 176)]],
			}
		"corridor":
			return {
				"walls": [Rect2i(7, 0, 1, 9), Rect2i(16, 4, 1, 9)],
				"items": [
					["camera", "CameraLeft", Vector2(72, 20),
						{"mode": 1, "rotation_speed": 55.0, "start_angle": 50.0, "sweep_from": 50.0, "sweep_to": 95.0, "cone_angle": 40.0, "cone_range": 120.0, "end_pause": 0.3}],
					["camera", "CameraMiddle", Vector2(192, 196),
						{"mode": 1, "rotation_speed": 60.0, "start_angle": 230.0, "sweep_from": 230.0, "sweep_to": 310.0, "cone_angle": 40.0, "cone_range": 150.0, "end_pause": 0.75}],
					["case", "CaseMiddle", Vector2(192, 112), {}],
					["camera", "CameraRight", Vector2(312, 188),
						{"mode": 1, "rotation_speed": -55.0, "start_angle": 270.0, "sweep_from": 230.0, "sweep_to": 275.0, "cone_angle": 40.0, "cone_range": 120.0, "end_pause": 0.3}],
					["laser", "GapLaser", Vector2(120, 145), {"angle_degrees": 90.0, "length": 62.0, "on_time": 0.9, "off_time": 0.7}],
					["laser", "TopLaser", Vector2(264, 1), {"angle_degrees": 90.0, "length": 62.0, "on_time": 0.9, "off_time": 0.7, "phase_offset": 0.8}],
				],
				"path": [
					[Vector2(60, 120), Vector2(84, 176), Vector2(138, 184)],
					[Vector2(150, 140), Vector2(164, 92), Vector2(192, 80)],
					[Vector2(220, 56), Vector2(248, 30), Vector2(290, 26)],
					[Vector2(320, 70), Vector2(360, 104)],
				],
				"key": [Vector2(232, 130), [Vector2(320, 70), Vector2(290, 28), Vector2(248, 32), Vector2(224, 66)]],
			}
		"crossfire":
			return {
				"walls": [Rect2i(7, 8, 1, 3), Rect2i(16, 8, 1, 3)],
				"items": [
					["camera", "Camera", Vector2(192, 26),
						{"mode": 1, "rotation_speed": 85.0, "start_angle": 30.0, "sweep_from": 30.0, "sweep_to": 150.0, "cone_angle": 55.0, "cone_range": 140.0, "end_pause": 0.2, "reaction_time": 0.25}],
					["turret", "Turret", Vector2(192, 170),
						{"bullet_count": 10, "fire_interval": 1.15, "rotation_step": 13.0, "pulse_speed": 78.0, "pulse_range": 130.0}],
					["case", "CaseMiddle", Vector2(192, 80), {}],
				],
				"path": [
					[Vector2(72, 104), Vector2(130, 100), Vector2(192, 96)],
					[Vector2(256, 100), Vector2(312, 104), Vector2(360, 104)],
				],
			}
		"sweepers":
			return {
				"walls": [Rect2i(8, 0, 1, 3), Rect2i(15, 10, 1, 3)],
				"items": [
					["moving", "SweeperA", Vector2(66, 1), {"angle_degrees": 90.0, "length": 206.0, "on_time": 1.0, "off_time": 0.0, "travel": Vector2(250, 0), "travel_time": 2.3}],
					["moving", "SweeperB", Vector2(318, 1), {"angle_degrees": 90.0, "length": 206.0, "on_time": 1.0, "off_time": 0.0, "travel": Vector2(-250, 0), "travel_time": 3.1}],
					["laser", "Middle", Vector2(192, 1), {"angle_degrees": 90.0, "length": 206.0, "on_time": 0.9, "off_time": 0.9}],
					["moving", "Floor", Vector2(64, 20), {"length": 56.0, "on_time": 1.0, "off_time": 0.0, "travel": Vector2(210, 170), "travel_time": 2.7}],
				],
				"path": [[Vector2(72, 104), Vector2(140, 100), Vector2(240, 108), Vector2(320, 104), Vector2(360, 104)]],
				"key": [Vector2(200, 24), [Vector2(320, 62), Vector2(260, 28)]],
			}
		"bars":
			var bars: Array = []
			for i in 5:
				bars.append(["laser", "Bar%d" % (i + 1), Vector2(80 + 56 * i, 1),
					{"angle_degrees": 90.0, "length": 206.0, "on_time": 1.15, "off_time": 0.7, "phase_offset": 0.37 * i, "warning_time": 0.3}])
			bars.append(["moving", "Scanner", Vector2(64, 24),
				{"length": 256.0, "on_time": 1.0, "off_time": 0.0, "travel": Vector2(0, 160), "travel_time": 2.4}])
			return {
				"walls": [],
				"items": bars,
				"path": [[Vector2(108, 104), Vector2(220, 104), Vector2(332, 104), Vector2(360, 104)]],
				"key": [Vector2(164, 44), [Vector2(304, 76), Vector2(220, 56)]],
			}
		"ring":
			return {
				"walls": [],
				"items": [
					["turret", "Turret", Vector2(192, 104),
						{"bullet_count": 12, "fire_interval": 1.1, "rotation_step": 11.0, "pulse_speed": 76.0, "pulse_range": 134.0}],
					["case", "CaseNorth", Vector2(120, 72), {}],
					["case", "CaseSouth", Vector2(264, 152), {}],
					["laser", "Gate", Vector2(328, 1), {"angle_degrees": 90.0, "length": 206.0, "on_time": 0.9, "off_time": 0.8}],
				],
				"path": [[Vector2(60, 80), Vector2(84, 40), Vector2(192, 26), Vector2(284, 44), Vector2(320, 100), Vector2(360, 104)]],
				"key": [Vector2(192, 184), [Vector2(320, 108), Vector2(284, 164), Vector2(236, 182)]],
			}
		"aim":
			return {
				"walls": [Rect2i(11, 5, 2, 3)],
				"items": [
					["turret", "TurretTop", Vector2(150, 24),
						{"pattern": 1, "bullet_count": 5, "fan_spread": 17.0, "fire_interval": 1.1, "pulse_speed": 118.0, "pulse_range": 110.0, "trigger_range": 105.0}],
					["turret", "TurretBottom", Vector2(234, 184),
						{"pattern": 1, "bullet_count": 5, "fan_spread": 17.0, "fire_interval": 1.25, "phase_offset": 0.5, "pulse_speed": 118.0, "pulse_range": 110.0, "trigger_range": 105.0}],
					["laser", "GateLeft", Vector2(68, 1), {"angle_degrees": 90.0, "length": 206.0, "on_time": 0.8, "off_time": 0.9}],
					["laser", "GateRight", Vector2(316, 1), {"angle_degrees": 90.0, "length": 206.0, "on_time": 0.8, "off_time": 0.9, "phase_offset": 0.7}],
				],
				"path": [[Vector2(52, 104), Vector2(96, 76), Vector2(150, 64), Vector2(216, 64), Vector2(250, 104), Vector2(300, 126), Vector2(360, 104)]],
				"key": [Vector2(112, 168), [Vector2(300, 126), Vector2(250, 104), Vector2(216, 64), Vector2(150, 68), Vector2(120, 110)]],
			}
		"spiral":
			return {
				"walls": [Rect2i(7, 0, 1, 3), Rect2i(16, 10, 1, 3)],
				"items": [
					["turret", "Spiral", Vector2(192, 104),
						{"bullet_count": 4, "fire_interval": 0.24, "rotation_step": 11.0, "pulse_speed": 72.0, "pulse_range": 134.0}],
					["laser", "GateLeft", Vector2(76, 49), {"angle_degrees": 90.0, "length": 158.0, "on_time": 0.8, "off_time": 0.8}],
				],
				"path": [[Vector2(62, 120), Vector2(100, 164), Vector2(192, 180), Vector2(244, 150), Vector2(290, 136), Vector2(330, 112), Vector2(360, 104)]],
				"key": [Vector2(192, 32), [Vector2(316, 62), Vector2(250, 34)]],
			}
		"grid":
			return {
				"walls": [],
				"items": [
					["laser", "Row1", Vector2(60, 56), {"length": 264.0, "on_time": 1.0, "off_time": 0.9}],
					["laser", "Row2", Vector2(60, 152), {"length": 264.0, "on_time": 1.0, "off_time": 0.9, "phase_offset": 0.95}],
					["laser", "Column1", Vector2(112, 1), {"angle_degrees": 90.0, "length": 206.0, "on_time": 0.95, "off_time": 0.85}],
					["laser", "Column2", Vector2(192, 1), {"angle_degrees": 90.0, "length": 206.0, "on_time": 0.95, "off_time": 0.85, "phase_offset": 0.6}],
					["laser", "Column3", Vector2(272, 1), {"angle_degrees": 90.0, "length": 206.0, "on_time": 0.95, "off_time": 0.85, "phase_offset": 1.2}],
					["turret", "Turret", Vector2(232, 104),
						{"bullet_count": 6, "fire_interval": 1.2, "rotation_step": 17.0, "pulse_speed": 66.0, "pulse_range": 96.0}],
				],
				"path": [[Vector2(80, 104), Vector2(150, 40), Vector2(196, 50), Vector2(232, 160), Vector2(296, 150), Vector2(332, 108), Vector2(360, 104)]],
				"key": [Vector2(150, 176), [Vector2(320, 132), Vector2(272, 178), Vector2(210, 180)]],
			}
		"fork_camera":
			return {
				"walls": [Rect2i(4, 5, 16, 3), Rect2i(8, 8, 1, 3), Rect2i(15, 10, 1, 3)],
				"items": [
					["camera", "CameraTop", Vector2(192, 20),
						{"mode": 1, "rotation_speed": 105.0, "start_angle": 20.0, "sweep_from": 12.0, "sweep_to": 168.0, "cone_angle": 55.0, "cone_range": 132.0, "end_pause": 0.25, "reaction_time": 0.25}],
					["laser", "TopGate", Vector2(284, 1), {"angle_degrees": 90.0, "length": 78.0, "on_time": 0.9, "off_time": 0.8}],
					["laser", "Bottom1", Vector2(104, 129), {"angle_degrees": 90.0, "length": 78.0, "on_time": 1.1, "off_time": 0.8}],
					["laser", "Bottom2", Vector2(216, 129), {"angle_degrees": 90.0, "length": 78.0, "on_time": 1.1, "off_time": 0.8, "phase_offset": 0.6}],
					["laser", "Bottom3", Vector2(300, 129), {"angle_degrees": 90.0, "length": 78.0, "on_time": 1.1, "off_time": 0.8, "phase_offset": 1.2}],
				],
				"path": [[Vector2(48, 60), Vector2(96, 56), Vector2(160, 56), Vector2(240, 56), Vector2(320, 58), Vector2(360, 104)]],
				"key": [Vector2(180, 168), [Vector2(332, 168), Vector2(270, 144), Vector2(232, 144)]],
			}
		"fork_turret":
			return {
				"walls": [Rect2i(4, 5, 16, 3)],
				"items": [
					["turret", "TurretTop", Vector2(192, 16),
						{"pattern": 1, "bullet_count": 4, "fan_spread": 20.0, "fire_interval": 0.9, "pulse_speed": 108.0, "pulse_range": 124.0, "trigger_range": 112.0}],
					["laser", "TopGate", Vector2(112, 1), {"angle_degrees": 90.0, "length": 78.0, "on_time": 0.9, "off_time": 0.8}],
					["moving", "BottomSweeper", Vector2(68, 129), {"angle_degrees": 90.0, "length": 78.0, "on_time": 1.0, "off_time": 0.0, "travel": Vector2(244, 0), "travel_time": 2.2}],
					["laser", "BottomStill", Vector2(192, 129), {"angle_degrees": 90.0, "length": 78.0, "on_time": 1.0, "off_time": 0.9}],
				],
				"path": [[Vector2(48, 60), Vector2(96, 52), Vector2(150, 64), Vector2(234, 64), Vector2(320, 56), Vector2(360, 104)]],
				"key": [Vector2(140, 170), [Vector2(332, 168), Vector2(250, 170)]],
			}
		"gallery":
			return {
				# The booth the inspector comes out of (top right).
				"walls": [Rect2i(16, 0, 1, 4), Rect2i(20, 0, 1, 4)],
				"items": [
					["camera", "TrapCamera", Vector2(230, 112),
						{"mode": 1, "rotation_speed": 12.0, "start_angle": 180.0, "sweep_from": 170.0, "sweep_to": 190.0, "cone_angle": 80.0, "cone_range": 172.0, "reaction_time": 0.15, "detection_cooldown": 6.0}],
					["door", "InspectorDoor", Vector2(272, 64), {"color_name": "yellow", "size_tiles": Vector2i(3, 2)}],
					["case", "CaseSouth", Vector2(150, 188), {}],
					["laser", "Gate", Vector2(300, 65), {"angle_degrees": 90.0, "length": 142.0, "on_time": 0.8, "off_time": 0.9}],
				],
				"markers": [["BoothSpawn", Vector2(296, 26)]],
				"path": [[Vector2(70, 140), Vector2(150, 150), Vector2(230, 176), Vector2(290, 150), Vector2(360, 104)]],
			}
	push_error("Unknown section: " + kind)
	return {}


# --- Building ---------------------------------------------------------------

## Room number 0..8 along the snake -> grid cell.
func _grid_cell(index: int) -> Vector2i:
	@warning_ignore("integer_division")
	var row: int = index / COLUMNS
	var column: int = index % COLUMNS
	return Vector2i(column if row % 2 == 0 else COLUMNS - 1 - column, row)


func _room_tile(cell: Vector2i) -> Vector2i:
	return Vector2i(1 + cell.x * (ROOM_TILES.x + 1), 2 + cell.y * (ROOM_TILES.y + 2))


## Room pixel -> world pixel.
func _world(cell: Vector2i, local: Vector2) -> Vector2:
	var x: float = ROOM.x - local.x if cell.y % 2 == 1 else local.x
	return Vector2(_room_tile(cell) * TILE) + Vector2(x, local.y)


func _mirrored_props(kind: String, props: Dictionary) -> Dictionary:
	var result: Dictionary = props.duplicate()
	if kind == "camera":
		result["start_angle"] = 180.0 - float(props.get("start_angle", 0.0))
		result["rotation_speed"] = -float(props.get("rotation_speed", 40.0))
		if props.has("sweep_from"):
			result["sweep_from"] = 180.0 - float(props["sweep_to"])
			result["sweep_to"] = 180.0 - float(props["sweep_from"])
	elif kind == "laser" or kind == "moving":
		var angle: float = 180.0 - float(props.get("angle_degrees", 0.0))
		result["angle_degrees"] = wrapf(angle, -180.0, 180.0) if angle != 180.0 else 180.0
		if props.has("travel"):
			var travel: Vector2 = props["travel"]
			result["travel"] = Vector2(-travel.x, travel.y)
	elif kind == "turret":
		result["start_angle"] = 180.0 - float(props.get("start_angle", 0.0))
		result["rotation_step"] = -float(props.get("rotation_step", 13.0))
	return result


func _build(level: Dictionary) -> Error:
	var level_root := Node2D.new()
	level_root.name = level["root"]
	level_root.set_script(load("res://scripts/levels/%s.gd" % level["script"]))
	level_root.set("level_title", level["title"])
	level_root.set("objective", level["objective"])
	level_root.set("escape_objective", level["escape"])
	var props: Dictionary = level["props"]
	for property: String in props:
		level_root.set(property, props[property])

	var tile_set := load("res://assets/world/world_tileset.tres") as TileSet
	var floor_layer := TileMapLayer.new()
	floor_layer.tile_set = tile_set
	_add(level_root, level_root, floor_layer, "Floor")

	var tint_script := load("res://scripts/world/floor_tint.gd") as Script
	var tints: Array = level["tints"]
	for index in COLUMNS * ROWS:
		var tint := Node2D.new()
		tint.set_script(tint_script)
		tint.set("floor_layer", floor_layer)
		var color: Color = tints[index % 2]
		color.a += 0.012 * (index % 3)
		tint.set("color", color)
		tint.set("region", Rect2i(_room_tile(_grid_cell(index)), ROOM_TILES + Vector2i(1, 2)))
		_add(level_root, level_root, tint, "Tint%d" % index)

	var world := Node2D.new()
	world.y_sort_enabled = true
	_add(level_root, level_root, world, "World")
	var walls := TileMapLayer.new()
	walls.tile_set = tile_set
	walls.y_sort_enabled = true
	walls.set_script(load("res://scripts/world/walls_layer.gd"))
	_add(level_root, world, walls, "Walls")

	var floor_cells: Dictionary[Vector2i, bool] = {}
	var solid_cells: Array[Vector2i] = []
	var route: Array[Dictionary] = []
	var rooms: Array = ["vault"]
	rooms.append_array(level["rooms"])
	var keys: Array = level["keys"]
	var key_number: int = 0

	for index in rooms.size():
		var cell: Vector2i = _grid_cell(index)
		var kind: String = rooms[index]
		var section: Dictionary = _section(kind)
		var mirrored: bool = cell.y % 2 == 1
		var origin: Vector2i = _room_tile(cell)
		for y in ROOM_TILES.y:
			for x in ROOM_TILES.x:
				floor_cells[origin + Vector2i(x, y)] = true
		for rect: Rect2i in section["walls"]:
			var x0: int = ROOM_TILES.x - rect.position.x - rect.size.x if mirrored else rect.position.x
			for y in rect.size.y:
				for x in rect.size.x:
					solid_cells.append(origin + Vector2i(x0 + x, rect.position.y + y))

		for item: Array in section["items"]:
			var type: String = item[0]
			var item_props: Dictionary = item[3]
			if mirrored:
				item_props = _mirrored_props(type, item_props)
			var position: Vector2 = _world(cell, item[2])
			# Footprints and doors have their origin on the left: mirror the whole box.
			if mirrored and type == "door":
				position.x -= Vector2i(item_props["size_tiles"]).x * TILE
			var item_name: String = item[1]
			if index > 0 and item_name != "TrapCamera" and item_name != "InspectorDoor":
				item_name = "R%d%s" % [index, item_name]
			_instance(level_root, world, type, item_name, position, item_props)
		for marker: Array in section.get("markers", []):
			var node := Marker2D.new()
			node.position = _world(cell, marker[1])
			_add(level_root, level_root, node, marker[0])

		# --- The way through this room. ---
		var segments: Array = section["path"]
		var previous: Vector2i = _grid_cell(index - 1) if index > 0 else cell
		for i in segments.size():
			var points: Array = segments[i].duplicate()
			if i == 0 and index > 0 and previous.x == cell.x:
				points.push_front(Vector2(24, 104))
			route.append(_leg(cell, points))

		var is_last: bool = index == rooms.size() - 1
		if is_last:
			_instance(level_root, world, "exit", "Exit", _world(cell, Vector2(360, 80)),
				{"size": Vector2(40, 48), "hint_offset": Vector2(-30, 0)})
			continue

		var next: Vector2i = _grid_cell(index + 1)
		var down: bool = next.x == cell.x
		if keys.has(index) and section.has("key"):
			var color: String = KEY_COLORS[key_number]
			key_number += 1
			var key_data: Array = section["key"]
			_instance(level_root, world, "key", "%sKey" % color.capitalize(), _world(cell, key_data[0]), {"color_name": color})
			var way: Array = key_data[1].duplicate()
			way.append(key_data[0])
			route.append(_leg(cell, way))
			var back: Array = way.duplicate()
			back.reverse()
			back.remove_at(0)
			back.append(Vector2(360, 104))
			route.append(_leg(cell, back))
			if down:
				route.append(_leg(cell, [Vector2(360, 198)], "door"))
				var left: int = 0 if mirrored else 21
				_instance(level_root, world, "door", "%sDoor" % color.capitalize(),
					Vector2((origin + Vector2i(left, ROOM_TILES.y + 2)) * TILE), {"color_name": color, "size_tiles": Vector2i(3, 2)})
			else:
				route.append(_leg(cell, [Vector2(374, 104)], "door"))
				var column: int = -1 if mirrored else ROOM_TILES.x
				_instance(level_root, world, "door", "%sDoor" % color.capitalize(),
					Vector2((origin + Vector2i(column, 8)) * TILE), {"color_name": color, "size_tiles": Vector2i(1, 3)})

		# --- The doorway to the next room. ---
		if down:
			var left: int = 0 if mirrored else 21
			for y in 2:
				for x in 3:
					floor_cells[origin + Vector2i(left + x, ROOM_TILES.y + y)] = true
			route.append(_leg(cell, [Vector2(360, 196), Vector2(360, 244), Vector2(360, 260)]))
		else:
			var column: int = -1 if mirrored else ROOM_TILES.x
			for y in range(5, 8):
				floor_cells[origin + Vector2i(column, y)] = true
			route.append(_leg(cell, [Vector2(384, 104), Vector2(424, 104)]))

	# Tiles: floor where asked, wall everywhere else.
	for cell: Vector2i in solid_cells:
		floor_cells.erase(cell)
	var size := Vector2i(1 + COLUMNS * (ROOM_TILES.x + 1), 2 + ROWS * (ROOM_TILES.y + 2))
	for y in size.y:
		for x in size.x:
			var cell := Vector2i(x, y)
			if floor_cells.has(cell):
				floor_layer.set_cell(cell, SOURCE_ID, Vector2i(0, 0))
			else:
				walls.set_cell(cell, SOURCE_ID, Vector2i(2, 0))
	walls.set("floor_layer", floor_layer)
	walls.call("retile")

	var start: Vector2i = _grid_cell(0)
	_instance(level_root, world, "diamond", "Diamond", _world(start, Vector2(22, 108)), {})
	var player: Node2D = _instance(level_root, world, "player", "Player", _world(start, Vector2(40, 108)), {})

	var spawn := Marker2D.new()
	spawn.position = _world(start, Vector2(24, 186))
	_add(level_root, level_root, spawn, "InspectorSpawn")

	var camera := Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.0
	camera.set_script(load("res://scripts/world/game_camera.gd"))
	camera.set("target", player)
	camera.set("bounds_layer", walls)
	_add(level_root, level_root, camera, "Camera")

	var light := CanvasModulate.new()
	light.set_script(load("res://scripts/levels/alert_light.gd"))
	light.set("alert_color", Color(1.0, 0.84, 0.86))
	light.set("pulse_color", Color(0.95, 0.7, 0.74))
	_add(level_root, level_root, light, "AlertLight")
	var alarm := AudioStreamPlayer.new()
	alarm.set_script(load("res://scripts/levels/placeholder_alarm.gd"))
	_add(level_root, level_root, alarm, "Alarm")

	_instance(level_root, level_root, "debug_hud", "DebugHud", null, {})
	_instance(level_root, level_root, "level_hud", "LevelHud", null, {})
	level_root.set_meta(ROUTE_META, route)

	var packed := PackedScene.new()
	var err: Error = packed.pack(level_root)
	var path: String = "res://scenes/levels/%s.tscn" % level["file"]
	if err == OK:
		err = ResourceSaver.save(packed, path)
	print("Saved %s (%s)" % [path, error_string(err)])
	level_root.free()
	return err


func _leg(cell: Vector2i, local_points: Array, action: String = "") -> Dictionary:
	var points := PackedVector2Array()
	for point: Vector2 in local_points:
		points.append(_world(cell, point))
	return {"points": points, "action": action, "room": cell}


func _add(level_root: Node, parent: Node, node: Node, node_name: String) -> void:
	node.name = node_name
	parent.add_child(node)
	node.owner = level_root


## position may be null for nodes without one (CanvasLayers).
func _instance(level_root: Node, parent: Node, type: String, node_name: String, position: Variant, props: Dictionary) -> Node2D:
	var node: Node = (load(SCENES[type]) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	_add(level_root, parent, node, node_name)
	if position != null:
		node.set("position", position)
	for property: String in props:
		node.set(property, props[property])
	return node as Node2D
