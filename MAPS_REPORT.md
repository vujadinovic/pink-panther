# Map generation report (branch `feature/map-generation`)

Started from `main` at `3838fa4` (2026-12-07). All work is in the worktree `.worktrees/map-generation`.

## Phase 0: how maps work in this repo today

- **Engine:** Godot 4.7.2 stable (standard build, GDScript only), 2D, GL Compatibility. 1 tile = 64 px; the camera
  shows about 30 x 17 tiles.
- **Map build:** maps are ASCII layouts (`tools/map_layout.txt` for the standard map, `tools/maps/<id>.txt` for the
  rest) that `tools/build_map.gd` (a `SceneTree` script run with `godot --headless --script`) turns into a generated
  scene: `scenes/world/map.tscn` (standard) or `scenes/world/maps/<id>.tscn`. The scene has the script `Map`:
  `Floor` (TileMapLayer) and `World/Walls` (TileMapLayer with `WallsLayer`, which picks the dark wall top or the light
  wall face from the cell below) use `assets/world/world_tileset.tres`. It also instances `Door`s
  (`scenes/world/door.tscn`), `ExitZone`s, the `Diamond`, `LaserBarrier`s and `SecurityCamera`s, a `MuseumDecor` node
  (decoration only, no collision) and `Spawns/PantherSpawn` and `Spawns/ClouseauSpawn` markers. The output is
  deterministic (`_stabilize_ids`).
- **Legend:** `#` wall, `.` floor, `D` door (a 4-connected rectangle = one door), `P`/`C` spawns, `0`-`9` exits
  (a rectangle each, ids without gaps), `$` diamond, `h`/`v` laser beam (a run of cells), `n s e w` security camera
  (looking up / down / right / left), ` ` nothing.
- **Tile rules the art needs** (they come from the existing generators; the builder does not check them): walls with
  floor above and below must be at least 2 tiles tall (3/4 view: dark top + light face), floor gaps at least 2 tiles
  wide, doors 2x2 in horizontal walls and 1x2 or 1x3 in vertical walls (1 thick).
- **Choosing a map:** `MapCatalog` (`scripts/world/map_catalog.gd`) lists `scenes/world/map.tscn` plus **every
  `.tscn` in `scenes/world/maps/` by itself** (the id is the file name). The menus' Map picker and the series
  rotation use it. `Match` swaps its `Map` child for the chosen map before entering the tree. Over the network the
  host sends the map id (`Net._load_match` -> `_rpc_load_match(map_id)`), and the client loads the same scene.
  **So the hook that loads or chooses a map already exists: a new map only needs its `.tscn` in that folder.** No
  gameplay or network code has to change.
- **Spawns, diamond, exits:** one `P`, one `C`, one `$`. Exits 0-3: in Random mode (the default) one of the 4 becomes
  active when the diamond is taken, and only the Panther knows which. The big maps' convention: the Panther top-left,
  Clouseau bottom-left, the diamond in a vault on the far right; exit 0 = the Panther's corner, 1 = Clouseau's corner,
  2/3 = top and bottom middle.
- **Doors:** they open for anyone within 1 tile and close 1 s after the last one leaves. A closed door blocks sight
  (physics layer 1, like walls).
- **Hiding spots:** **the game has no hiding-spot object.** Hiding comes from the fog of war: each player sees only
  their line of sight within 8 tiles; walls and closed doors block it. So a "hiding spot" in this work is a geometric
  thing: a floor nook that is out of sight of the main routes (measured by the validator, optionally marked `H`).
- **Numbers that shape maps:**
  - Panther 342 px/s = 5.34 tiles/s, carrying 0.85x = 4.54 tiles/s; Clouseau 324 px/s = 5.06 tiles/s.
  - Roll: about 4.6 tiles in 0.4 s, 1 s cooldown (both).
  - Match 240 s, countdown 3 s. Sight 8 tiles (circle). Catch reach 0.56 tile.
  - DiamondGuard: Clouseau cannot get within 2 tiles of the diamond until 5 s after it is taken.
  - Panther: Scissors (2.5 s), Paint Spill (7.5 s; a 4-tile-long triangle, 3 tiles wide at the end, clipped by walls;
    Clouseau slips for 1.5 s), Painted Door (25 s; the Panther paints on an adjacent wall and comes out of a random
    wall face (a floor cell under a wall, with floor below) at least 2 tiles farther from the goal than Clouseau and at
    least 5 tiles from him).
  - Clouseau: Speed Up (+40 % for 2.1 s, 10 s), Lasso (8-tile straight throw, stopped by walls, 10 s), Blackout (5 s:
    the Panther sees 2 tiles, Clouseau 12; 30 s). The Net (6 tiles) is in the code, but not in the loadout.
  - Keys are **I / O / P** (local Clouseau `,` `.` `/`), not 1/2/3 as the task text says.
- **Existing tools:** `tools/analyze_map.gd` (distances and door chokepoints), `tools/generate_*` (museum, small maps,
  winding maps), map tests (`tests/{museum,small_maps,winding_maps}_test`, `tests/maps_abilities/` on ALL maps) and a
  **bot-vs-bot soak test** (`tests/soak/soak_test.tscn`; it prints a winner and time per match) that the validator can
  use as an optional balance hook.
- **Networking and levels:** levels are not streamed; both computers load the same `.tscn` from their own copy of
  the game, so both need the same build.

## Phase 1: rules

`maps/MAP_RULES.md`: game numbers and what they mean for layout, the `.map` format and legend, hard rules (the
validator fails a map on them), scored design rules (routes and chokes, pacing, fairness, hiding spots, variety,
abilities), placement rules for spawns, the diamond and exits, and good/bad examples.

Baseline: the validator on the 8 existing maps (before this work):

| Map | Score | Result | Why |
|---|---|---|---|
| standard | 77.6 | FAIL | 2 of 4 exits have only one route from the diamond; 1-tile squeezes next to its pillars |
| arena / crossroads / gallery | 68.9 / 74.1 / 66.7 | pass | short (about 10 s to the diamond), almost no hiding spots, uniform |
| museum | 80.7 | pass | the best old map; long straight corridors (4 lasso alleys) |
| serpent_gallery / sculpture_garden / grand_atrium | 62.4 / 60.3 / 72.4 | FAIL | each spawn room has a single 3-wide exit corridor: Clouseau can camp it |

## Phase 2: format and importer

- Format: `maps/<id>.map` = `key: value` header, `---`, then the grid (legend in `maps/MAP_RULES.md`; the old legend
  plus `H` for an intended hiding spot). A file without `---` is read as a bare grid, so the old
  `tools/maps/*.txt` layouts work everywhere too.
- Importer: `tools/maps/import_map.gd` (a headless `SceneTree` script). It **extends `tools/build_map.gd`** and
  only replaces the file reader, so it uses the existing tileset (`assets/world/world_tileset.tres`), `WallsLayer`,
  `door.tscn`, `exit_zone.tscn`, `diamond.tscn`, `LaserBarrier`, `SecurityCamera`, `MuseumDecor` and the spawn markers,
  exactly like every existing map. Output: `scenes/world/maps/<id>.tscn` (`standard` goes to `scenes/world/map.tscn`).
- Proof: `maps/standard.map` (the converted standard map) imports **byte-identical** to the committed
  `scenes/world/map.tscn`, and the 7 other existing layouts (`tools/maps/*.txt`) import byte-identical to their
  committed scenes.
- Selection hook: none needed. `MapCatalog` lists every scene in `scenes/world/maps/`, so the menus' Map picker
  (with its preview), the series rotation and the network map id all work for a new map with no code change.
