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

## Phase 3: validator and preview

`tools/maps/validate.py` (Python 3 + numpy; scipy and Pillow are used when present) checks every map file, prints a
report, writes `maps/previews/<id>.png` and exits 1 if any map fails.

- **Hard checks (errors):** grid shape and symbols, size 40-140 x 20-60, one `P` / `C` / `$`, exits 0..N-1 as
  rectangles, closed border, no 1-tall walls, doors set in walls with floor on both sides (no door into a wall),
  no sealed pockets (BFS from the Panther's spawn), every key point reachable, room around spawns and the diamond, the
  diamond's keep-out ring does not cut the map, exact symmetry when the header says `mirror: yes`.
- **Metrics:** walking distances (8 directions, no corner cutting, like `tools/analyze_map.gd`) converted to seconds
  with the real speeds: Panther -> diamond, Clouseau -> diamond and their ratio, carry time to every exit and the
  spread, the fastest heist, spawn gap and line of sight. **Distinct routes** for spawn -> diamond, diamond -> every
  exit and Clouseau -> diamond (a route counts if it stays 2+ tiles away from the earlier ones and is at most 2x
  longer). **Choke points:** cells on the shortest path where a 2.5-tile disk (a camping Clouseau) cuts the path.
  **Hiding spots:** groups of 4+ cells seen from at most 12 % of the nearby route cells (vectorised 8-tile line of
  sight, doors block it), with their spread over the three thirds. Openness mix, corner density (squareness), hall
  count and size spread, lasso alleys, Painted Door wall faces per third, narrow share of the routes.
- **Score:** pacing 20 + fairness 15 + routes 25 + hiding 10 + variety 20 + abilities 10 = 100. **Pass** = no error,
  score >= 60, 2+ routes to the diamond and 2+ routes to at least 3 exits.
- **Preview:** walls (with their 3/4 faces), floor, doors, exits, spawns, diamond, lasers and cameras; overlays for the
  routes (pink = Panther, green = to the exits, blue = Clouseau), choke points (red boxes) and hiding spots (teal),
  and the metrics under the map.
- **Optional balance hook:** `--soak N` plays N bot-vs-bot matches on the built map with the repo's soak test
  (`tests/soak/soak_test.tscn`) and adds Panther wins, mean end time and violations to the report. The validator works
  without it.

## Phase 4: generator

`tools/maps/generate.py` (seeded: the same archetype and seed always give the same grid). One candidate:

1. **Archetype parameters:** size, room count and sizes, a weighted mix of room shapes, corridor widths and styles,
   loop share, doors, niches, hazards, mirror probability. Archetypes: `maze`, `halls`, `linear`, `loops`, `gardens`.
2. **Rooms:** the Panther's start room (top-left), Clouseau's (bottom-left), a vault on the right (a walled chamber
   with 2-4 openings, a ring, or an open dais with 4 pillars), then rooms scattered at random with a rock gap.
   Shapes: rectangle, octagon, ellipse, L, cross, ring around a solid core, pillared hall, blob, sheared diagonal
   gallery. Big rooms get cover (statue, hedges, display cases).
3. **Links:** the Gabriel graph of the room centres, its minimum spanning tree, plus extra edges for loops (longer
   loops preferred); spawn rooms get 2 links and the vault 3. Corridors 2-5 wide as an L, a Z, a stair-stepped
   diagonal or a curve.
4. **Fix-ups:** straight narrow corridors of 14+ tiles get a pillar bulge; bent hiding niches are carved off rooms;
   the tile rules are enforced (1-tall walls opened, notches thickened toward the middle row, 1-wide slits filled,
   crumbs removed, pockets sealed); mirror maps copy the top half to the bottom.
5. **Markers:** spawn cells chosen for a fair race (Clouseau/Panther time about 1.12), exit 0 near the Panther, 1 near
   Clouseau, 2 and 3 chosen for a fair carry-time spread and spacing. **Route repair:** while a key pair has only one
   route, a curved bypass leaves the shortest path at 1/4 and rejoins it at 3/4, bowing 8-15 tiles out; it is kept
   only if it adds a route. Then doors at room entrances, lasers across corridors, cameras looking into halls.
6. Candidates that still break a tile rule or are not exact mirrors are dropped.

Run used here: `python3 tools/maps/generate.py --batch 10 --out-dir maps/candidates --keep 10 --per-archetype 2`:
**50 seeds -> 43 candidates -> 32 pass**. The kept top 10 (the best 2 per archetype, so all five characters are
represented) are in `maps/candidates/top/` with their previews; `maps/candidates/summary.json` lists all 43.

| Kept candidate | Score | Kept candidate | Score |
|---|---|---|---|
| halls_9 | 87.7 | loops_9 | 85.6 |
| linear_9 | 87.6 | gardens_7 | 84.3 |
| maze_7 | 86.0 | maze_8 | 84.3 |
| halls_10 | 85.9 | loops_6 | 82.9 |
| linear_5 | 85.7 | gardens_10 | 80.2 |

Note: these 10 came from commit `6c58e8f`. The curation found that the mirror candidates were not exact mirrors (the
notch fix-up always thickened downward); the generator was fixed in `07d11ed` (mirror-safe fix-up, and a candidate
that is not an exact mirror is dropped). With the fix the same seeds give slightly different grids, so to
reproduce the kept candidates exactly, check out `6c58e8f`.

## Phase 5: curation

I looked at every top-10 preview. Picks, one per character:
- `maze_7`: a real maze.
- `halls_9`: open pillared halls, mirrored.
- `linear_9`: the clearest two-lane run of the two linear candidates.
- `loops_9`: big solid cores with corridors round them.
- `gardens_10`: round and organic, but jagged.
- `maze_8`: a mirrored door maze, a sixth map as a spare.

Passed over: `halls_10`, `linear_5`, `gardens_7` and `loops_6` repeat a picked character with less clarity.

Six polishing subagents (Sonnet, one map each, with `maps/MAP_RULES.md`, the validator and the acceptance rule "PASS
and no more than 1 point lower") worked in parallel. I re-validated every result and looked at every preview.

## Phase 6: verification

- `godot --headless --import`: OK. The only errors are the 2 pre-existing `.tex` files in `docs/ab_test/`.
- The importer reproduces all 8 existing map scenes byte for byte, and `maps/standard.map` gives
  `scenes/world/map.tscn` unchanged (the rebuild left it untouched in git).
- All 6 new maps PASS the validator (`standard` still fails it, as before this work: it is the original map, kept
  unchanged).
- New test `tests/generated_maps_test.tscn`: **GENERATED MAPS TEST: PASS** (7 maps: every cell of each scene
  against its `.map` file, spawns, diamond, exits, doors, hazards, the map list, and a match per map: walk off the
  spawn, take the diamond, escape). At exit Godot warns about audio streams still playing (the music and the victory
  jingle): engine teardown, not a map problem.
- The repo's tests, all **PASS**: 10 s main run (0 errors), smoke, series, museum, small maps, winding maps, both
  menu designs, paywall, player profile, anim preview, ABIL-C, the three ABIL-P tests, diamond guard and end animation.
- **Soak** (bot vs bot, 3 matches on each new map): **SOAK TEST: PASS**, 0 engine errors and 0 invariant violations.
  10 Panther and 8 Clouseau wins; heists end after 30-55 s. One early catch (`rose_garden`, 8 s): in that bot mode
  Clouseau walks straight to the diamond and on a mirror map his path meets the Panther's. The bots do not avoid each
  other, so it is a bot artefact, not a balance result.

## The final maps

All six pass the validator, are built into `scenes/world/maps/<id>.tscn` and show up in the menus' Map picker and the
series rotation. Times are walking times at the real speeds.

| Map | Score | Character | Size | P -> $ | C/P | Carry mean / spread | Hiding (L/M/R) | Doors / lasers / cams |
|---|---|---|---|---|---|---|---|---|
| `pillar_halls` | 90.2 | open halls: a few big pillared halls joined by short wide passages (mirror) | 106x49 | 18.0 s | 1.06 | 17.0 s / 1.58 | 6/4/4 | 4 / 4 / 6 |
| `ocean_liner` | 88.6 | long linear heist: two lanes of rooms run the length of a 130-wide map to a far vault | 130x31 | 21.9 s | 1.06 | 22.0 s / 1.51 | 3/3/4 | 9 / 5 / 4 |
| `rose_garden` | 86.8 | sculpture gardens: round lawns and blob courtyards linked by winding paths (mirror) | 102x47 | 17.2 s | 1.05 | 16.2 s / 1.60 | 5/4/4 | 6 / 4 / 2 |
| `grand_casino` | 86.7 | loop-heavy: corridors wrap around big solid cores, so every chase can circle | 101x47 | 16.3 s | 1.12 | 15.7 s / 1.79 | 2/3/4 | 9 / 3 / 2 |
| `velvet_labyrinth` | 86.0 | tight maze: small rooms of many shapes, narrow corridors, doors and niches | 97x47 | 14.9 s | 1.27 | 16.1 s / 1.65 | 3/3/2 | 23 / 4 / 2 |
| `mirror_maze` | 85.8 | mirrored labyrinth: a symmetric warren of small rooms behind many doors (mirror) | 95x45 | 15.6 s | 1.06 | 14.4 s / 1.64 | 7/8/2 | 24 / 2 / 2 |

Every map has 2+ distinct routes from the Panther's spawn to the diamond and from the diamond to every exit, no
choke points, no lasso alleys, and a corner density of 0.32-0.39 (old maps: 0.19-0.31; the standard map 0.21).

Previews (in the worktree): `maps/previews/pillar_halls.png`, `maps/previews/ocean_liner.png`,
`maps/previews/rose_garden.png`, `maps/previews/grand_casino.png`, `maps/previews/velvet_labyrinth.png`,
`maps/previews/mirror_maze.png` (and `maps/previews/standard.png` for comparison).

![pillar_halls](maps/previews/pillar_halls.png)
![ocean_liner](maps/previews/ocean_liner.png)
![rose_garden](maps/previews/rose_garden.png)
![grand_casino](maps/previews/grand_casino.png)
![velvet_labyrinth](maps/previews/velvet_labyrinth.png)
![mirror_maze](maps/previews/mirror_maze.png)

Polish per map (the `polish:` line in each file's header has the details):
- `pillar_halls`: made an exact mirror, a wall bulge and a pillar give 4 hiding nooks by the vault, spikes removed.
- `ocean_liner`: 5 bent hiding niches (left, middle, right).
- `rose_garden`: 22 jagged cells smoothed (corner density 0.47 -> 0.39), 2 hiding niches by the vault, exact mirror.
- `grand_casino`: a tunnel and an octagon hall through the big core (a dead end became a loop), a hook niche and two
  pillars by the vault, jags removed.
- `velvet_labyrinth`: two short loops in a dead-end corner, the east lane opened into a loop round the vault door,
  a niche, a laser on the east approach to the vault.
- `mirror_maze`: made an exact mirror, a hidden closet by the vault, a pillar in the west hall, chamfered blocks and
  vault corners.

## How to use it

All commands from the repo root (the worktree here). Python 3 with numpy (scipy and Pillow optional but used).

```bash
# 1. Generate candidates (seeded; all archetypes, best 2 per archetype into maps/candidates/top/)
python3 tools/maps/generate.py --batch 10 --out-dir maps/candidates --keep 10 --per-archetype 2
#    one map:  python3 tools/maps/generate.py --archetype loops --seed 9 --out maps/candidates/loops_9.map

# 2. Pick one, give it an id (the id becomes the menu name: rose_garden -> "Rose Garden"), polish it by hand
cp maps/candidates/top/loops_9.map maps/my_map.map

# 3. Validate (PASS needed; preview in maps/previews/my_map.png; add --soak 3 for bot matches after step 4)
python3 tools/maps/validate.py maps/my_map.map

# 4. Import into the game (-> scenes/world/maps/my_map.tscn, then godot --import)
sh tools/maps/build_maps.sh maps/my_map.map
#    or directly: godot --headless --script res://tools/maps/import_map.gd -- map=res://maps/my_map.map

# 5. Test
godot --headless res://tests/generated_maps_test.tscn                    # GENERATED MAPS TEST: PASS
godot --headless --fixed-fps 60 res://tests/maps_abilities/maps_abilities_test.tscn -- maps=my_map
```

**Selecting a map in the game:** start the game (`godot`), and in the main menu use the **Map** picker (the arrows
next to the map preview) to choose e.g. "Rose Garden", then LOCAL GAME or HOST. In a series the later rounds pick
random maps, the new ones included. Over the network the host's choice is sent to the client (both need this
build). A test or script can set `MapCatalog.selected_id = "rose_garden"` before loading `scenes/match/match.tscn`.
To remove a map from the game, delete its `scenes/world/maps/<id>.tscn` (and `.map`).

## Assumptions

- The task text describes the game in a few ways that do not match the code. I followed the code:
  - Ability keys are I / O / P, not 1/2/3.
  - Clouseau's abilities are all finished: Speed Up, Lasso, Blackout (the Net is in the code but not in the loadout).
  - The Panther's paint is a triangle, not a semicircle.
  - The Painted Door puts the Panther behind Clouseau, not at "the other end of the map".
  - There are 4 random exits, not one exit.
- **Hiding spots** do not exist as objects in the game; I treated them as geometry (out of sight of the routes under
  the fog of war) and added an optional `H` marker that imports as floor.
- "The current map" = the standard map (`tools/map_layout.txt`). I converted it to `maps/standard.map` and left the
  other 7 old layouts in `tools/maps/*.txt` (the validator and importer read them as they are).
- The importer is a headless build script, not a runtime loader: the game already loads maps as scenes through
  `MapCatalog`, so a generated `.tscn` needs no code hook and works over the network unchanged.
- The new maps keep the big-map conventions (Panther top-left, Clouseau bottom-left, diamond on the right, exits
  0 = Panther side, 1 = Clouseau side, 2/3 = upper/lower middle).
- A second route may be up to 2x longer than the shortest (1.75x first; 2x still makes a usable chase loop).
- I added the new maps to the game (they join the series rotation). I did not remove or change any old map.
- I updated `CLAUDE.md` (map table, pipeline paragraph, test list) and `scenes/world/maps/README.md`, because the
  project's own rules say a structural change updates them in the same change.

## Unfinished, known issues, ideas

- **`tests/maps_abilities/maps_abilities_test.tscn` fails on the new maps** (seed 4242: 1 bad Paint Spill sample in
  `pillar_halls` and 1 in `rose_garden`; seed 1: 3 on new maps; seed 2: 1). The Paint Spill triangle
  (`PaintSpillAbility._build_triangle`, 32 clip rays) can cut across a wall corner when the Panther faces along a
  stair-stepped diagonal wall, so the paint overlaps the wall corner by 8-15 px (the test allows 6). It is **not
  caused by the maps' rules**: the old `serpent_gallery` fails the same way with seed 1 (old maps pass with seeds 4242
  and 2). The new maps have more diagonal walls (that was the "less squarey" request), so they hit it more often.
  It is only visual (paint over a wall corner where nobody can stand). Fixing it means changing ABIL-P code, which
  this task ruled out. Two possible fixes, for the ABIL-P owner:
  - more clip rays (64), or clip the polygon against the wall cells;
  - or relax the test to tolerate a corner overlap of about 16 px.
  Everything else in that test passes on the new maps: the keep-out ring, hazards, Painted Door spots and jumps,
  the Lasso, spawns and exits.
- `standard.map` fails the validator (2 exits with one route): it is the original map, kept unchanged on purpose.
  Easy fix if wanted: one bypass corridor in the bottom row of rooms.
- The bot soak only checks crashes and invariants; real balance needs playtests. A cheap next step: run
  `validate.py --soak 10` on each map and log Panther win rates per map in the A/B telemetry.
- Generator ideas:
  - an archetype mixer (one half maze, the other halls);
  - "set pieces" (a gallery with display cases, a security office overlooking a hall through a window, which
    needs a see-through wall the engine does not have yet);
  - place lasers and cameras on the diamond -> exit routes from the route analysis instead of at random;
  - a 180-degree rotation symmetry mode as a third fairness option.
- The validator does not model doors closing (it treats doors as always open for walking, always closed for sight)
  or the Blackout. Hiding is measured against the shortest routes only.
- Old layouts in `tools/maps/*.txt` are not converted to `.map` (not needed: both formats work everywhere).

## Files added or changed

- `maps/`:
  - `MAP_RULES.md`;
  - 7 `.map` files (`standard` + the 6 new ones);
  - `previews/` (PNG, `.gdignore`);
  - `candidates/top/` (the kept top 10 + PNG) and `candidates/summary.json`.
- `tools/maps/`:
  - `maplib.py` (format, distances, line of sight);
  - `validate.py`;
  - `generate.py`;
  - `import_map.gd`;
  - `build_maps.sh`.
- `scenes/world/maps/{velvet_labyrinth,pillar_halls,ocean_liner,grand_casino,rose_garden,mirror_maze}.tscn`
  (generated).
- `tests/generated_maps_test.{gd,tscn}`.
- Docs: `MAPS_REPORT.md`, `CLAUDE.md` (map table, pipeline, test list), `scenes/world/maps/README.md`.
- **No gameplay, network, ability or character code changed**. Checked with
  `git diff --name-only 3838fa4`: besides the paths above, nothing is touched. `scenes/world/map.tscn` is
  byte-identical. The main working directory is still on `main` at `3838fa4` with the same `git status` as at the
  start. The only change outside the worktree is the line `.worktrees/` in `.git/info/exclude`. Nothing was pushed.

## Commits on `feature/map-generation`

`b5da6fc` pipeline (rules, format, importer, validator), `6c58e8f` generator + candidates, `07d11ed` curated maps
+ mirror fix + test, `1be41ae` built scenes + docs, then this report.

## Round 2 (2026-12-07): a theme per map, and five spacious maps

Request: give every new map its own wall skin and props, not the gallery / hotel look everywhere (the rose
garden should have roses), then generate 5 more maps with much more spacious parts for outplay potential, each
with its own theme.

### Theme system (no change for maps without a theme)

- **Tiles:** `tools/maps/themes/theme_tiles.py` (numpy + Pillow) draws a seamless 4x2 atlas per theme
  (`assets/world/themes/<theme>_tiles.png`; floor A/B, wall top, wall face, floor shadows; the same layout as the
  museum atlas, so `WallsLayer` works unchanged). `tools/maps/themes/build_theme_tilesets.gd` makes
  `<theme>_tileset.tres` with the same tiles and collision as `world_tileset.tres`.
- **Props:** `scripts/world/theme_art.gd` (`ThemeArt`) draws 5 props per theme in the 5 places
  `MuseumDecor` already uses: the big wall piece, the small wall piece, the piece against the wall, and side
  pieces A and B. It also draws **flat floor decals** (rugs, snow drifts, oil stains, petals, confetti ...) on
  open floor: a new `DecorItem.Kind.FLOOR_DECAL`, all of a map in one `DecorItem` (`ThemeFloorDecor`) under
  `Map/FloorDecals`, so that costs one draw call. Everything goes through the `DecorItem` `_d_*` recorder
  (one draw call per row of props, as before). Decoration only: no collision, no gameplay change.
- **Hook:** a `theme: <name>` header line. `tools/maps/import_map.gd` swaps the Floor and Walls tile sets,
  sets `MuseumDecor.theme` (and a denser side-prop rate for garden, greenhouse, warehouse, funhouse and pagoda)
  and gives the doors the theme's colour. `DecorItem.theme` / `MuseumDecor.theme` default to empty: the 8 old
  maps and `scenes/world/map.tscn` are byte-for-byte unchanged.

| Theme | Floor | Walls | Props (big wall / small wall / against the wall / side A / side B) + floor decals |
|---|---|---|---|
| temple | sandstone slabs | sandstone blocks, carved cornice | hieroglyph reliefs / torches / altar with a gold bowl or jar / black cat statue / brazier; sand drifts, cracks |
| liner | teak deck planks | cream steel with rivets, brass rail, mahogany | portholes / brass lamps / deck bench / life ring / luggage; rope coils, deck hatches |
| garden | lawn with daisies | hedges with roses | rose trellis / basket of roses / stone bench / rose bush in a pot / iron lamp post; stepping stones, flowers |
| casino | red patterned carpet | green felt with gold damask, wood | marquee sign with bulbs / red lamp / card table with chips / slot machine / palm in a brass urn; cards and chips |
| theater | herringbone parquet | red velvet curtain, gold valance | show posters with masks / twin red lamps / velvet bench / dress form with a gown / brass post and rope; red carpet, petals |
| funhouse | black and cream checker | red and white stripes, bulb bar | wobbly mirror / balloons / popcorn cart / balloon bunch / high striker; confetti |
| greenhouse | terracotta tiles | glass panes over plants, white frames, brick base | ivy with flowers / hanging fern / potting bench / monstera / cactus; puddles, leaves |
| ice | frosted ice with cracks | ice blocks, snow cap, icicles | snowflake reliefs / blue crystal lamp / ice counter with a swan / snowman / ice crystals; snow drifts |
| warehouse | concrete | corrugated metal, rust, hazard stripes | factory window / cage lamp / pallet of crates / oil drums / crate tower; oil stains, floor markings |
| library | green carpet | bookshelves | antique map / green banker's lamp / reading desk / globe / book piles; rugs, loose pages |
| pagoda | tatami | shoji screens | hanging scrolls / red paper lantern / tea table / bonsai / stone lantern; stepping stones, cherry petals |

Themes of the first six maps; two were renamed to fit (`long_gallery` -> **`ocean_liner`**, `ring_wing` ->
**`grand_casino`**): `pillar_halls` temple, `ocean_liner` liner, `rose_garden` garden, `grand_casino` casino,
`velvet_labyrinth` theater, `mirror_maze` funhouse.

### New archetype `arenas` and five new maps

`generate.py --archetype arenas`: 4-6 very big rooms (22-32 x 14-20 tiles), mostly the new **`arena`** shape (a
rect, octagon or ellipse with 5-9 islands of cover 2-4 tiles across, 4+ tiles apart, square or round, so a chase
can circle an island and break line of sight), wide links (3-5 tiles), few doors, an open vault dais.
40 seeds -> 32 candidates, top 12 kept in `maps/candidates/top_arenas/` (with previews). Picked 5 of
different shapes:

| Map | Score | Theme | Character | Size | Biggest hall (cells) | P -> $ | C/P | Carry mean / spread |
|---|---|---|---|---|---|---|---|---|
| `grand_library` | 93.6 | library | a huge reading hall wraps around a solid core of stacks (mirror) | 102x45 | 842 | 17.3 s | 1.06 | 16.7 s / 1.50 |
| `ice_palace` | 88.8 | ice | round frozen caverns with ice pillars, long sight lines | 106x47 | 368 | 16.1 s | 1.11 | 15.3 s / 1.79 |
| `moon_pagoda` | 88.0 | pagoda | two symmetric courtyards with islands around a central hall (mirror) | 107x47 | 1082 | 17.8 s | 1.06 | 16.9 s / 1.53 |
| `glasshouse` | 87.7 | greenhouse | wide organic halls full of planter islands | 109x51 | 367 | 17.3 s | 1.12 | 17.0 s / 1.52 |
| `harbor_warehouse` | 85.7 | warehouse | big open storage halls with crate stacks | 112x47 | 338 | 19.5 s | 1.01 | 18.0 s / 1.60 |

For comparison the biggest hall of the first six maps is 22-214 cells, of the standard map 63. Openness entropy
of the arenas 0.71-0.87 (the first six 0.51-0.67). The cost: fewer hiding spots (2-10 per map), which is the
nature of open arenas; the islands give the line-of-sight breaks instead.

Previews: `maps/previews/<id>.png`; in-game screenshots with `tools/maps/themes/theme_shots.tscn` (command in
`CLAUDE.md`).

### Verification (round 2)

- All 12 map files pass the validator except `standard` (unchanged, as before); `GENERATED MAPS TEST: PASS`
  for all 12 (cells, markers, doors, hazards, a short match each).
- The repo's tests **PASS**: 10 s main run (0 errors), smoke, series, museum, small maps, winding maps, both
  menus, paywall, player profile, anim preview, ABIL-C, the three ABIL-P tests, diamond guard, end animation,
  juice. **`DECOR BATCH TEST: PASS`** (real renderer: the themed props drawn batched and shape by shape give the
  same picture on every map, so the new art goes through the recorder correctly).
- Strict mode (`tools/strict_warnings.cfg`): clean after two small fixes. One was in the new code (an integer
  division). The other was already on `main`: the parameter `width` of `DecorItem._d_line` / `_d_polyline`
  shadowed the field `width`, so `decor_item.gd` did not compile in strict mode. It is renamed `line_width`
  (same behaviour).
- Soak, 3 bot matches on each new arena map: `SOAK TEST: PASS`, 0 engine errors. One very early catch
  (`harbor_warehouse`, 4.6 s, the bot mode where Clouseau walks straight to the diamond): on an open map the two
  straight paths can cross. That is a legitimate interception, not a bug.
- `maps_abilities_test` on the 7 new or renamed maps: everything passes except **1 Paint Spill sample on
  `moon_pagoda`**. It is the same known problem as in round 1 (the 32-ray paint triangle cuts a corner of a
  stair-stepped wall; the old `serpent_gallery` fails the same way with seed 1), in ABIL-P code, which I did not
  change.
- `scenes/world/map.tscn` and the 8 old map scenes are unchanged. The main working directory was not touched.
