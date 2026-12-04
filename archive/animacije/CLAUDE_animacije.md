# Pink Heist: notes for every Claude Code instance and human on the team

45-hour game jam. Theme: remake / rework of an old classic.
Read this whole file before you change anything.

## The game

Top-down heist with Enter the Gungeon's 3/4 perspective and feel.

- **Player:** Pink Panther, a pink cartoon-panther thief. He sneaks around the map (Spy vs Spy style
  cat-and-mouse sneaking, seen from an Enter the Gungeon 3/4 view). He has real pixel-art sprites (see below).
- **Inspector** (a "Clouseau"-like NPC: grey/beige shape with a hat) chases the player in real time.
  If he touches the player, it is game over.
- There are no bullets. The player dodges **lasers**, **sweeping security cameras** and **laser turrets**
  that fire slow light pulses in Gungeon-style bullet patterns. The dodge roll has i-frames.
- The player collects **colored keys** to open **colored doors** (one of them leads to the camera
  control room), steals the **diamond** and escapes.
- **Alarm meter, 3 levels.** Each hit raises it by one, reveals the player's position to the inspector
  and makes him faster. At max alarm there is a **lockdown**.
- The player can **hide** in closets and under tables.

## Tech

- **Godot 4.7.2 stable, standard build (not .NET)**, GDScript only, 2D. The command is `godot`.
- Renderer: **GL Compatibility** (runs on weak GPUs and allows a web export).
- Pixel setup: 16-unit tiles (world units). Internal resolution **640x360**, stretch mode `viewport`, **integer**
  scaling, nearest filtering, 2D transform snapping. The default window is 1280x720 (2x).
- **Art scale (important):** the character art is 64x64, so all art is authored at **2 px per world unit**.
  `Camera` has `zoom = 2`, so 1 world unit = 2 screen px, and the screen shows 320x180 units (20x11 tiles).
  All gameplay numbers stay in world units (tile = 16, characters about 1.4 tiles tall, a wall face 2 tiles tall, a door 3 tiles tall, hitbox radius 4). Rules:
  - Tile art is **32x32 per tile** and the TileMapLayers (`Floor`, `Walls`) have `scale = 0.5` with a 32 px
    TileSet (cell = 16 units). Do not change that scale or the TileSet tile size separately.
  - Sprites are 64x64 shown at `sprite_scale = 0.35` (= about 22 units tall = 1.4 tiles, ~45 screen px; player and inspector use the same value). Origin = feet.
  - Code-drawn props (doors, lasers, ...): call `draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE / 2.0)` first
    and draw in 2x coordinates (see `door.gd` and `laser_trap.gd`, constant `HD`).
  - UI lives on a CanvasLayer in screen pixels of the 640x360 viewport (not affected by the camera zoom).
- **Art:** the player and the inspector use sprites (see "Player art"), the tiles are generated pixel art
  (`tools/generate_world_art.py`), the rest (doors, lasers, ...) is `_draw()` in flat colors drawn at 2x detail. Walls use two shades of one color: dark top, lighter front face.
- **One big world:** the whole level is ONE TileMapLayer world. Walls separate the rooms. There is no
  scene switching per room, and the camera follows the player.
- **Y-sorting:** everything that stands in the world goes under the `World` node (it has `y_sort_enabled`).
  Put **the node origin at the feet / base** of every character and prop.

### Run and verify (do this before every merge to main)

```bash
godot --headless --import                    # re-import after adding or changing assets
godot --headless --quit-after 600            # run the main scene for about 10 s: must print NO errors
godot --headless res://tests/smoke_test.tscn # gameplay smoke test: must end with "SMOKE TEST: PASS"
```

Strict mode: `cp tools/strict_warnings.cfg override.cfg`, run the two commands above, then delete
`override.cfg`. This turns every default GDScript warning into an error. `override.cfg` is git-ignored.

Note: `godot --check-only --script <file>` reports "Identifier not found: Events/GameState" because it
does not load autoloads. That is a false alarm. Use the real run instead.

## Folder structure and ownership

All file and folder names are **lowercase snake_case** (Linux is case-sensitive, Windows is not).

| Area | Person | Owns (only this person edits these) |
|---|---|---|
| **A** | player / keys / doors / alarm | `scenes/player/`, `scripts/player/`, `scenes/world/interactables/`, `scripts/world/interactables/` (doors, keys, diamond, exit, hide spots), `scripts/autoload/game_state.gd` |
| **B** | traps | `scenes/traps/`, `scripts/traps/` (lasers, cameras, turrets, light pulses) |
| **C** | inspector AI + map | `scenes/inspector/`, `scripts/inspector/`, `scenes/world/` + `scripts/world/` (except `interactables/`), `assets/world/`, `tools/build_jewelry_level.gd`, `tools/jewelry_art.py` |
| **D** | UI / sound / effects / testing | `scenes/ui/`, `scripts/ui/`, `tests/`, future `assets/ui/` and `assets/sfx/` |

Shared files: change them only after you tell the others, and keep the change small.

- `project.godot`: only ONE person edits it at a time (see the git rules).
- `scripts/autoload/events.gd`: anyone may **append** a signal. Never rename or remove a signal, and
  never change its arguments.
- `scripts/world/draw_util.gd` and `scripts/world/drop_shadow.gd`: shared helpers. Only add to them.
- `scenes/world/main.tscn` (the main scene: level + HUD) and `scenes/world/jewelry_store.tscn` (the main
  level scene): only ONE person edits them at a time.

If you need something from another area, **do not edit their files**. Emit or listen to an `Events`
signal. If the signal you need does not exist, append it to `events.gd` and tell the team.

## Autoloads

### `Events`: the signal bus (`scripts/autoload/events.gd`)

There are two kinds of signals:

- **Fact** signals: the system where the thing happened emits them.
- **Derived** signals: GameState emits them.

GameState connects before any scene node. So when your handler for a fact signal runs, GameState is
already up to date.

| Signal | Emitted by | Meaning |
|---|---|---|
| `player_hit(hit_position: Vector2, source: Node)` | hazards (B), via `HazardArea` | A hazard hit the player. Emit it **only if `player.is_hittable()`**. |
| `player_spotted(spotted_position: Vector2)` | GameState (on every hit), cameras (B) | The player's position was revealed. The inspector uses it as the last known position. |
| `player_dodged(direction: Vector2)` | player (A) | A roll started. Use it for SFX and VFX. |
| `player_hidden(hide_spot: Node)` / `player_unhidden` | player (A) | The player entered or left a hide spot. |
| `player_caught` | inspector (C) | The inspector touched the player. GameState then emits `game_lost(&"caught")`. |
| `player_reached_exit` | exit zone (A) | GameState then emits `game_won` if the player has the diamond. |
| `alarm_changed(new_level: int)` | GameState | The alarm level changed (0..3). |
| `lockdown_started` | GameState | The alarm reached `MAX_ALARM`. |
| `key_collected(color: StringName)` | key pickup (A) | GameState stores the key. |
| `door_opened(color: StringName)` | door (A) | A door opened. |
| `diamond_stolen` | diamond (A) | GameState sets `has_diamond`. |
| `cameras_disabled` | control room (A) | Security cameras (B) must switch off. GameState sets `are_cameras_disabled`. |
| `game_won` / `game_lost(reason: StringName)` | GameState | The run ended. |
| `game_reset` | GameState.reset() | A new run started. |

Colors are StringNames from `KeyColors.ALL`: `&"red"`, `&"blue"`, `&"green"`, `&"yellow"`.
`KeyColors.get_color(name)` returns the draw color.

### `GameState` (`scripts/autoload/game_state.gd`, owned by A)

- **Read-only for other areas:** `alarm_level`, `MAX_ALARM` (3), `is_lockdown`, `collected_keys`,
  `has_diamond`, `is_player_hidden`, `are_cameras_disabled`, `is_game_over`, `has_key(color)`.
- Methods: `raise_alarm(amount)`, `reset()`, and `restart_level()` (reset + reload scene; bound to **R**).
- Do not set its variables from other areas. Emit the matching fact signal instead.

## Player art (`scripts/player/player_visual.gd`, area A)

- **Walking:** `assets/player_64/walk/<dir>/0..8.png`: a real 9-frame walk cycle per direction (64x64), made by
  `python3 tools/convert_walk_gifs.py` from the GIFs in `art_source/walkinganimacije/` (sneak walk for the 6
  non-side directions, "pink panther walk" for east/west). Each GIF gets one fixed crop window (the walk bob is
  kept), feet on the bottom row, then Scale2x. The animation speed follows his REAL speed
  (`PlayerVisual.walk_cycle_distance`, 36 units per cycle, fed by `move_speed`), so the feet never slide. The cycle
  restarts at frame 0 when he starts moving. `art_source/` has a `.gdignore`.
- **Roll (SPACE / dodge roll):** `assets/player_64/roll/<dir>/0..15.png`: the panther curled into a ball
  (head, ears, paws, tail) that spins one full turn during the roll (16 frames, 22.5 degrees each; the spin starts fast and slows down with the roll's speed), in the roll direction (clockwise rolling
  right, counter-clockwise rolling left). The ball is drawn in code (clean pixel art, palette of the sprites) by
  `python3 tools/generate_roll_frames.py`; the face is visible rolling right/down/left and the back of the head
  rolling up. Hand-drawn 64x64 PNGs with the same names can replace them. `Player` feeds
  `PlayerVisual.roll_phase` (0..1 during the roll, -1 otherwise); there is no separate crouch or landing frame.
  The hop height is `roll_hop_height` (9). The node-scale squash exports (`roll_*_scale`) default to 1 so the
  sprite is not deformed.
- **Slide (the other half of SPACE):** every SPACE press is a 50/50 random choice (`Player.slide_chance`, 0.5)
  between the roll above and a slide. A slide uses the same speed, duration and i-frames, but he stays on the floor
  (no hop) and `assets/player_64/slide/<dir>/0..7.png` (8 frames: lowering, lying, sitting up) shows him lying on his back sliding feet first in the movement
  direction (his idle sprite of that direction tilted until it lies along the direction of travel; up/down slides are
  seen from above, so the front sprite is squashed, and flipped when sliding up). Generated by
  `python3 tools/generate_slide_frames.py`; hand-drawn 64x64 PNGs with the same names can replace them.
  `PlayerVisual.sliding` selects the frames. **Gameplay meaning:** a roll goes OVER things (`Player.is_hopping()`),
  a slide goes UNDER things (`Player.is_sliding()`). Obstacles that check this (low lasers, hurdles, ...) are
  not built yet: `# TODO(B|C)`. Both are `is_rolling()` and have the roll i-frames.
- Static sprites in use: `assets/player_64/idle/<dir>.png`, 64x64, made from the 32x32 originals in
  `assets/player/` with a Scale2x (EPX) pixel-art upscale (smooth diagonals, no new colors, no blur). To regenerate,
  run an EPX 2x upscale over `assets/player/*` into `assets/player_64/`. The 32x32 originals stay as the source.
- Sprites: `assets/player/{idle,walk_a,walk_b}/<dir>.png`, 32x32, 8 directions
  (`east, south_east, south, south_west, west, north_west, north, north_east`), high top-down view.
  `idle` is used when standing (the old `walk_a` / `walk_b` static frames are no longer used).
- `PlayerVisual` builds a `Sprite2D` child at runtime (the scene is unchanged). It picks the sprite from
  `look_dir`. Feet are on the node origin. `sprite_scale` (default 0.35) shows the 64 px frames about 22 units (1.4 tiles) tall. Walking speed is `max_speed` = 76
  (a calm sneak; the inspector's base speed is 55).
- **Idle breathing:** standing still alternates the idle frame and a breath frame (`assets/player_64/idle_b/`,
  `assets/inspector_64/idle_b/`: chest and head 1 px lower), made by `python3 tools/generate_idle_breath.py`.
  `idle_fps` / `idle_pattern` on the visuals set it (`idle_fps = 0` turns it off).
- While he hops in the roll, `Player` shrinks the `Shadow` (down to 65%) so the hop reads as a real jump.
- The inspector (`scripts/inspector/inspector_visual.gd`) works the same way, with `assets/inspector_64/` (made from
  `likovi/detektiv` by `tools/generate_world_art.py`). He faces his movement direction and plays an 8-frame walk
  cycle (`assets/inspector_64/walk/<dir>/0..7.png`, made by `python3 tools/generate_detective_walk.py`: feet step in
  turns, the coat hem sways, the body rises on the passing frames) whenever the parent body's `velocity` is not zero;
  The speed follows his real speed (`walk_cycle_distance`, 30 units per cycle), so the feet never slide. He now walks for real (see "Inspector AI"). The walk frames are script-made from the static sprites: hand-drawn 64x64 frames with the same names can replace them.
- Public API of `PlayerVisual`: `look_dir`, `move_speed`, `invulnerable`, `roll_phase`, `sliding`, `flash()`. Hit flash and
  roll i-frame lightening use a small shader; the hit blink works through `modulate` on the Visual node.
- The source sprites came from the team's generated "Make me a pink panther" exports (Idle, Walking
  silently, second walk state).
- Not run-tested yet when added (Godot was not available): run the verify commands after `--import`.

## Player contract (`scenes/player/player.tscn`, class `Player`)

- It is in group `"player"`, on collision layer `player`, and its origin is at its **feet**.
- `is_hittable()` is false during roll i-frames, during the post-hit grace time (`hit_grace_time`, 1 s),
  while hidden, and after the game ends. **Every hazard must check it.** `HazardArea` already does.
- `is_invulnerable()`, `is_rolling()` and `is_hiding()` are available too. `facing` is the last move direction.
- **Interaction (E):** put an `Area2D` on layer `interactables` or `hide_spots`. The Area2D **or its
  parent** must implement `interact(player: Player)`. E calls it on the nearest one in reach (14 px).
  See `door.tscn`.
- **Hiding (stub):** a hide spot's `interact(player)` calls `player.hide_in(self)`. Pressing E again
  calls `unhide()`. Both emit the Events signals.
- All tuning values are `@export` in the inspector: speed, acceleration, roll speed/duration/i-frame
  window/cooldown/input buffer/hop, squash and stretch, and grace time.

## Trap template rules (area B; read `scripts/traps/laser_trap.gd`)

Every trap must follow these rules:

1. It is **one standalone scene** in `scenes/traps/`. You drop it into any room and configure it **only
   through `@export` variables**. It has no NodePaths to level nodes, and the level does no setup for it.
2. It does damage **only through a `HazardArea` child** (`scripts/traps/hazard_area.gd`). The trap
   switches `HazardArea.active`. HazardArea checks the overlapping player every physics frame, and calls
   `is_hittable()` before it emits `Events.player_hit`. A trap **never** changes GameState itself.
   Projectiles (turret pulses) can carry their own `HazardArea` and free themselves on its local
   `hit_player` signal.
3. Collision: HazardArea sets layer `hazards` and mask `player` itself. Create shapes in code with
   `.new()` in `_ready()` if you resize them, so that instances do not share one resource.
4. Visuals: `_draw()` with flat colors, marked `@tool` so the trap shows in the editor. Guard runtime
   logic with `Engine.is_editor_hint()`. Give a **warning** before danger (Gungeon fairness).
5. Origin at the base, **on the floor**. Draw the thing `beam_height` px up for the 3/4 look, but keep
   the hitbox on the floor line. Do not rotate or scale the root node; use exports such as `angle_degrees`.
6. Timing uses a local clock and `phase_offset`, so several instances form patterns. Expose `enabled`
   so that cameras_disabled / lockdown logic can switch the trap.
7. For SFX, give the trap a local signal (for example `beam_changed(is_on)`). D connects to it.

The pulsing laser exports `length`, `angle_degrees`, `stop_at_walls`, `beam_height`, `on_time`,
`off_time`, `phase_offset`, `warning_time`, `enabled`, `beam_color` and `emitter_color`.

## Collision layers

| # | Name | Bit value | Who is on it |
|---|---|---|---|
| 1 | `world` | 1 | Wall tiles (TileSet physics layer 0), closed doors |
| 2 | `player` | 2 | Player body |
| 3 | `inspector` | 4 | Inspector body |
| 4 | `hazards` | 8 | HazardArea (mask: player) |
| 5 | `interactables` | 16 | Door/key/diamond interact zones (player InteractArea masks 16+32) |
| 6 | `hide_spots` | 32 | Closets and tables |

The player and the inspector do not collide with each other. Catching is an Area2D (`CatchArea`, mask player).

## World / map (area C)

The game is set in a **jewelry store**: `scenes/world/jewelry_store.tscn`, generated by
`tools/build_jewelry_level.gd` (the script is the source of truth: edit the layout data in it and re-run
`godot --headless --script res://tools/build_jewelry_level.gd`; all positions there are in tiles). The map is
about 100 x 80 tiles (1600 x 1280 world units).

```
 NW vault (steel)     N office (carpet)        NE ruby salon
   lasers, safes       2 cameras, lasers        key on a pedestal
        |                    |  red door             |
 W gem room  ------   ROUND DIAMOND HALL  ------  E pearl lounge
   detective patrols   (the "sphere": gold mosaic,    2 cameras
        |               DIAMOND in the exact middle)       |
 SW watch gallery --      LOBBY (start + exit)   -- SE necklace gallery
   laser lanes            1 camera, no lasers        laser lanes
```
- **8 rooms** (each with its own floor and wall theme) in a ring, joined by corridors, plus the round hall in
  the middle. The hall is reached only from the office through a corridor with the **red door**; the red key
  lies on the pedestal in the NE ruby salon. The player starts in the lobby (south), the **exit** is the green
  mat at the bottom of the lobby. There are 24 lasers, 13 cameras, 40 display cases, ~78 pickups.
- The hall's four lasers aim at the diamond's pedestal and take turns (one is always on).
- `main.tscn` = `Level` (the jewelry store) + `DebugHud`. The level scene:
  - `Floor` (TileMapLayer, not y-sorted, drawn first), `Walls` (TileMapLayer, NOT y-sorted: tiles never overhang a
    character, so walls are simply drawn under all characters; `walls_layer.gd`),
  - `World` (Node2D, y-sorted): props, pickups, doors, traps, inspector, player, exit,
  - `Camera` (`game_camera.gd`, zoom 2, smoothing, limits fitted to the Walls, shake on hits, zoom blip on pickups), `NavGrid` (`nav_grid.gd`).
- **Tile atlas** `assets/world/world_tiles.png` (32 px tiles, 8 x 16), tile set `world_tileset.tres`, source id 0.
  Generated by `tools/jewelry_art.py`. Floors: columns 0..3 = A, B, A with shadow, B with shadow, one ROW per
  floor type: 0 corridor stone, 1 lobby marble, 2 parquet, 3 black/cream checker, 4 vault steel plates,
  5 burgundy carpet, 6 ruby carpet with gold lattice, 7 teal tile, 8 pink marble, 9 hall mosaic, 10 gold.
  Walls: columns 4/5/6 = top / upper face / lower face, one ROW per style: 0 brick, 1 wood panels, 2 steel
  (hazard stripe), 3 cream stone with gold trim. Only wall tiles have collision (layer `world`).
- **Walls are generated around the floors** by the builder (a wall cell = non-floor cell with floor within 2 cells
  sideways, 2 below or 3 above), in the style of the nearest floor. `WallsLayer.retile()` (at game start) turns them into
  top / upper face / lower face (a face is **2 tiles tall**, so a horizontal wall is **3 tiles thick**), keeps the
  style row, and switches floors under walls to their shadow tile. Doors in such a wall are 3 tiles tall.
- **Props** (`scenes/world/prop.tscn`, class `Prop`, `kind` = display_case, counter, safe, pedestal, table, plant, sofa,
  art in `assets/props/props.png`): origin = floor point (bottom center), a small footprint blocks the player and the
  inspector (`Prop.KINDS`), `top_height()` says where items lie on it.
- Tools (run from the project folder):
  - `python3 tools/generate_world_art.py` (tiles, props, items, camera, exit mat, inspector sprites), then
    `godot --headless --import`, then `godot --headless --script res://tools/build_tileset.gd`, then
    `godot --headless --script res://tools/build_jewelry_level.gd`.
- Tile data in a `.tscn` is one binary blob, so **two people cannot merge map edits**. Only one person
  (C) edits the map, through the builder script.

## Pickups and loot (area A)

- `scenes/items/pickup.tscn`, class `Pickup`, art `assets/items/items.png`. Stand next to it and **press E** to collect it
  (it is an interactable: its Area2D is on layer `interactables` and has `interact(player)`; walking over it does nothing).
  A small "E" key cap floats above an item while the player is in reach (it shows on every item in reach; E takes the nearest).
- **Pickup feedback:** on E the loot / key signal is emitted at once (score is instant), and the item plays a purely
  visual animation: it pops up and grows, then flies in an arc into the player's chest while shrinking and fading
  (`z_index` 10 so it is drawn over him). A `CPUParticles2D` sparkle burst (12 particles, 24 for the diamond, in the
  item's color from `Pickup.COLORS`) goes off at the item and a smaller one (8) where it lands; the bursts are children
  of the level and free themselves. `GameCamera` listens to `loot_collected` / `key_collected` and does a small zoom
  "blip" (`blip(amount)`; `pickup_blip_min` 0.025 for the cheapest item up to `pickup_blip_max` 0.09 for the diamond,
  settling at `blip_decay`).
  Kinds and worth: gold_bar $500, ruby $300, emerald $250, sapphire $250, pearls $200, coins $100, watch $200,
  ring $350, key_red (no loot; emits `key_collected(&"red")`), diamond $5000 (emits `diamond_stolen` and loot).
- Loot emits `Events.loot_collected(kind, value)`; GameState keeps `loot_value` and `loot_count`; the HUD shows them
  and the win message shows the total. Items lie on top of furniture (`height` export) and also on the floor.
- The diamond is in the exact middle of the round hall (deepest point), on a pedestal.

## Security cameras (area B)

- `scenes/traps/security_camera.tscn`, class `SecurityCamera`. It follows the trap template rules: one standalone
  scene, only `@export`s (`center_angle_degrees`, `sweep_degrees`, `sweep_speed`, `phase_offset`, `view_distance`,
  `fov_degrees`, `detect_time`, `report_interval`, `enabled`). Origin = the floor point under the camera.
- It sweeps a view cone over the floor. If the player stays in the cone (in range, line of sight not blocked by
  walls or furniture, not hiding) for `detect_time` s, it emits `Events.player_spotted(position)` (and again every
  `report_interval` s while he stays in view). It does not hurt anybody (no alarm) but it wakes up the inspector.
  It stops while `GameState.are_cameras_disabled`. The cone turns red while it sees him.

## Inspector AI (area C)

- `Inspector` has three states: **PATROL** (walks `patrol_points` in a loop, slowly), **CHASE**, **SEARCH**.
  The first `Events.player_spotted` (a laser hit or a camera) switches him to **CHASE**: he runs after the player's real
  position at `current_speed()` (55 + 12 per alarm level), re-planning every 0.3 s. If the player is hiding he goes
  to the last known position and **SEARCH**es for 4 s, then patrols again (lockdown: he always knows where the
  player is). Touching the player ends the game (not while hiding, except in lockdown).
- Pathfinding: `NavGrid` (group `nav_grid`) is an `AStarGrid2D` on the 16 unit grid, built once from the Floor and
  Walls layers. Closed doors and the footprints of props are solid. Opening a door unblocks it
  (`door_opened`). `find_path(from, to)` returns world positions.

## Optimizations

Goal: the game must run fast on weak hardware (integrated GPUs, old laptops, web export). Measured on the dev
machine (Intel UHD 620, GL Compatibility, vsync off) with `godot --path . --disable-vsync -s res://tools/measure_perf.gd`
(needs a display; run it before and after any change that could cost performance).

**Current numbers** (whole jewelry store, 728 nodes): 260-430 FPS uncapped (the game is capped at 60), 3.6-4.7 ms
process and 0.7-2.7 ms physics per frame, 21-30 draw calls, ~600-700 canvas items on screen, 41 MB static memory,
11 MB texture memory, ~190 ms to load and build the level. So there is a large reserve even on weak hardware.

**What we do (and why):**
- **Compatibility renderer, 640x360 viewport, integer scaling.** The game renders 230k pixels and scales them up: fill
  rate (the usual bottleneck on integrated GPUs) stays tiny. See [GPU optimization](https://docs.godotengine.org/en/stable/tutorials/optimization/gpu_optimization.html).
- **Tiles in 2 TileMapLayers from ONE atlas texture** (`world_tiles.png`, 16 KB): Godot batches them into few draw calls
  (24-30 for the whole screen). The map is 4300 floor + 2000 wall cells but only the ones on screen are drawn. Tile
  collisions exist only on the wall layer; the floor layer has none.
- **Walls are not y-sorted** (they never overhang a character), so the 2000 wall cells are not part of the y-sort.
  In a quick A/B test the difference was within measurement noise on this machine (300 vs 330 FPS), but it is free
  and keeps the sort list small (only ~700 nodes, all in `World`).
- **Sleeping far from the screen.** `LaserTrap`, `SecurityCamera` and `Pickup` add a `VisibleOnScreenEnabler2D`, so
  their `_process` / `_physics_process` stop when they are off screen (nobody is spotted there anyway; the
  inspector's catch area works independently). In headless mode (tests, no screen) they stay always on.
  The measured gain in the hall was also within noise: the main cost per node is small, but with 78 pickups, 24 lasers
  and 13 cameras it keeps the cost flat when the map grows.
- **Throttled raycasts and AI.** The laser's wall-clip raycast runs only on the first 10 frames and then twice a
  second (walls do not move; doors are the only change). The inspector re-plans his A* path every 0.3 s, not every
  frame; the camera's line-of-sight ray runs only when the player is already inside its range and view angle.
- **AStarGrid2D**, built once (about 100 x 80 cells), not a NavigationServer mesh: cheap queries, no baking.
- **Lasers redraw only while the beam is on or warning** (`queue_redraw()`); pickups redraw while on screen (bobbing and glint) and sleep off screen.
- **Small textures:** sprites are 64x64 PNGs, items and props are single atlases (2 KB each); filter NEAREST, no mipmaps.
  Player sprites are loaded once into arrays in `_ready` (no loading while playing).
- **Physics:** only the player, inspector and walls/props are physical bodies (about 2 active bodies, ~1 collision
  pair). Hazards, pickups and the exit are `Area2D`s with a tiny layer / mask. Pickups/lasers monitor only the player layer.

**Research notes (what the Godot community and docs say, and how it applies):**
- Big TileMapLayers are cheap to draw (only the visible quadrants are submitted), but changing cells at runtime and
  very large layers cost CPU: keep the map static and generated ahead of time (our builder script does this),
  never `set_cell` in a loop at runtime, and split a huge map into several layers/chunks if it grows past a few thousand
  tiles per axis. See [Very large TileMapLayer](https://forum.godotengine.org/t/very-large-tilemaplayer/133269),
  [quadrant size vs chunks](https://forum.godotengine.org/t/tilemap-quadrant-zize-vs-chunks-performance/3425) and
  [4-5 ms lag on set_cell](https://forum.godotengine.org/t/large-2d-tilemap-causes-4-5ms-lag-on-setcell-invocation/126593).
  Our level paints its tiles in the builder, not at runtime, except the one `WallsLayer.retile()` pass at start
  (about 2000 cells, part of the ~190 ms load).
- For 2D the GPU is mostly limited by draw calls and overdraw, not triangles: use few textures (atlases), avoid
  many separate materials / shaders (only the player and inspector use the flash shader, one shared material each),
  and avoid large transparent overlays. See the [GPU optimization docs](https://docs.godotengine.org/en/stable/tutorials/optimization/gpu_optimization.html).
- Not researched / not measured: web export (HTML5) and mobile. If we export to the web: use the single-threaded
  export, keep the texture memory low (11 MB now), and re-run `measure_perf.gd` equivalents in the browser.

**Rules for new content (keep it fast):**
1. New traps / pickups / enemies: add a `VisibleOnScreenEnabler2D` (or a timer) so they sleep off screen, and never
   run raycasts or pathfinding every frame; use a timer of 0.2-0.5 s.
2. Do not add per-frame `get_nodes_in_group` loops, string building or `load()` calls in `_process` / `_physics_process`.
3. Put new art into the existing atlases (or one more atlas), not into many small files; keep NEAREST filtering.
4. Do not use `Light2D`, `CanvasItem` shaders on big areas, or `GPUParticles2D` with many particles; prefer
   `draw_*` calls or a few sprites. Particles: `CPUParticles2D` with < 50 particles.
5. Do not make the map layers y-sorted; only characters and props are in the y-sorted `World`.
6. After a big content change run `tools/measure_perf.gd` and the smoke test and compare with the numbers above.

## Conventions

- File and folder names: **lowercase snake_case**: `laser_turret.gd`, `laser_turret.tscn`. Node
  names: PascalCase. `class_name`: PascalCase. Do not name an autoload's script with a `class_name`.
- Use static typing (`var speed: float = 10.0`, `-> void`). Tuning values are `@export` with a
  `##` doc comment.
- Commit the `*.uid` and `*.import` files that Godot generates. `.godot/` is ignored.
- **Keep this file up to date:** when you change something that affects the game, its structure, an
  interface, or the "what exists" list below, update CLAUDE.md in the same commit.
- Line endings: LF everywhere (enforced by `.gitattributes`). Use tabs in GDScript, as Godot does.
- Mark unfinished parts with `# TODO(A|B|C|D): ...`.

## Git rules

- **Only one person edits `project.godot` and the main level scene (`jewelry_store.tscn` / `main.tscn`)
  at a time.** Say so in the team chat before you start, and say so again when you have merged.
- Make small commits. Use short-lived branches (`a/door-keys`, `b/turret`, ...). **Merge to main often**
  (pull/rebase main first).
- **main must always run without errors.** Run the verify commands above before you merge.
- **Never rewrite another area's files.** Communicate through `Events` signals. If an interface must
  change, add a new signal or function next to the old one. Do not change the old one.

## Decisions taken in the foundation (change them only with the team)

- The game name "Pink Heist" is a placeholder.
- Input map: WASD + arrows to move, Space to dodge, E to interact, plus **R = restart** (debug and
  game-over use). Keys use physical keycodes, so the layout works on AZERTY/QWERTZ. There is no gamepad
  mapping yet.
- Hits use a 1 s post-hit grace (invulnerable, blinking). Without it, a laser would raise the alarm
  every frame. Every hit emits `player_spotted`.
- Laser hitbox: a 2 px line on the floor, under a beam drawn 6 px higher. The player hitbox is a radius-4
  circle at the feet. Both are smaller than the visuals, as in Gungeon.
- Physics interpolation is off and pixel snap is on. If camera jitter is a problem, enable
  `physics/common/physics_interpolation` and test.
- Touching the inspector ends the game.
- Doors keep keys (they do not consume them). A door opens with E when the player has the key.

## What exists and what is still a stub

- **Done:** project setup, autoloads, the player (movement, 50/50 roll or slide, all sprites and animations), the
  64x64 art style, the jewelry store map (8 rooms, corridors, round diamond hall, ~13 tile and 7 furniture types),
  pickups (loot, red key, diamond), exit, lasers, sweeping security cameras, inspector AI (patrol, chase, search,
  A* pathfinding), colored door (red), debug HUD with the loot, smoke test (plays the whole game flow).
- **TODO A:** hide spot scenes and enter/exit animation (closets, under tables), locked-door feedback, more key
  colors. Roll goes OVER things, slide goes UNDER things (`Player.is_hopping()` / `is_sliding()`): obstacles
  that check this are not built yet.
- **TODO B:** laser turrets with light-pulse patterns, the camera control room (`cameras_disabled`), low lasers
  to slide under and hurdles to roll over.
- **TODO C:** patrol routes for more inspectors/guards (`likovi/cuvar` sprites exist), chasing through doors.
- **TODO D:** real HUD (alarm meter, keys), win/lose screens, SFX/VFX (use `player_dodged`,
  `beam_changed` and the Events signals), more tests.
