# Pink Heist: notes for every Claude Code instance and human on the team

45-hour game jam. Theme: remake / rework of an old classic.
Read this whole file before you change anything.

## The game

Top-down heist with Enter the Gungeon's 3/4 perspective and feel.

- **Player:** a pink, panther-like blob thief (no copyrighted likeness).
- **Inspector Clouseau** (a "Clouseau"-like NPC: grey/beige shape with a hat) is **dormant until the
  first detection**. Then he walks toward the player. **Every detection makes him clearly faster**
  (`speed_tiers`: 220 / 290 / 360 px/s at 1 / 2 / 3 detections; the player walks 380).
- **Guards** patrol. If Clouseau sees the player, guards within a radius also chase, for as long as
  Clouseau keeps line of sight.
- There are no bullets. The player dodges **lasers**, **sweeping security cameras** and **laser turrets**
  that fire slow light pulses in Gungeon-style bullet patterns. The dodge roll has i-frames.
- The player collects **colored keys** to open **colored doors** (one of them leads to the camera
  control room), steals the **diamond** and escapes.
- **3 detections** (`GameState.detections`, 0..3). One detection = a camera spots the player, a
  laser / signal hits them, or a guard sees them. Each one reveals the player's position and makes
  Clouseau faster. **The third one is final: LOCKDOWN.** Every guard now knows where the player is
  and chases them until the run ends. **Detections alone never lose the game.**
- A **guard or Clouseau touching the player = game_lost** (`&"caught"`). That is the only way to lose.
- **Extra life** pickup: detections - 1 (min 0). It slows Clouseau down again, but a lockdown stays.
- **Paint**: one shared resource `GameState.paint` (start value `start_paint`, refilled by paint cans).
  - **F near a paintable wall**: paint it pink and **blend** into it: hidden, cannot move; any movement
    input leaves the wall. A guard / Clouseau who **saw** the player blend still finds them.
  - **F near a camera**: paint its lens; the camera is blind for N seconds (`camera.blind(seconds)`).
  - **Q**: throw a paint ball. Where it lands it makes **noise** (guards investigate) and leaves a
    **puddle**; a guard / Clouseau stepping on it **slips** and is stunned for a moment.
- The player can **hide** in closets and under tables.
- **End-of-level rating**: 1-3 stars from time, detections and optional small **gems** collected
  (`Events.level_finished(stats)`).

## Tech

- **Godot 4.7.2 stable, standard build (not .NET)**, GDScript only, 2D. The command is `godot`.
- Renderer: **GL Compatibility** (runs on weak GPUs and allows a web export).
- Pixel setup: **Tiles and sprites are 64x64. 1 tile = 64 px. Express sizes in tiles in
  comments/exports where possible (e.g. vision range in tiles).** Internal resolution **1920x1080**,
  stretch mode `canvas_items`, aspect `keep`, default texture filter nearest, 2D transform snapping.
  The default window is 1440x810 (scaled to 0.75). The view shows 30 x 17 tiles.
- The game used 16 px tiles until the "scale 64" change: every px value was multiplied by 4, so it
  feels the same in tiles (walk 5.9 tiles/s, a roll covers 3.3 tiles). Old notes in px are 16 px based.
- **Placeholder art only:** draw everything with `_draw()` and simple shapes in flat colors. No external
  assets. At 64 px, give characters and props an outline (about 3 px), one shade and one highlight.
  Walls use two shades of one color: dark top, lighter front face (with brick joints).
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
| **A** | player + pickups + paint mechanics | `scenes/player/`, `scripts/player/`, `scenes/world/interactables/`, `scripts/world/interactables/` (doors, keys, diamond, exit, hide spots, extra life, gems, paint cans), paint: blend, paintable walls, paint ball, puddles (put new ones in `scenes/paint/` + `scripts/paint/`) |
| **B** | traps | `scenes/traps/`, `scripts/traps/` (lasers, cameras incl. `blind()`, turrets, light pulses, signal machines) |
| **C** | guards + inspector (AI), map | `scenes/guards/`, `scripts/guards/`, `scenes/inspector/`, `scripts/inspector/`; the map as before: `scenes/world/` + `scripts/world/` (except `interactables/`), `assets/world/`, `tools/build_test_level.gd` |
| **D** | UI / sound / effects / testing | `scenes/ui/`, `scripts/ui/`, `tests/`, future `assets/ui/` and `assets/sfx/` |

Shared files: change them only after you tell the others, and keep the change small.

- **Shared autoloads are FROZEN:** `scripts/autoload/events.gd` and `scripts/autoload/game_state.gd`.
  Nobody edits them in a parallel branch. If you need a signal, a variable or a helper, add a line to
  **"Pending autoload additions"** at the end of this file (what, why, who emits / reads it) and work
  around it until it is added in one small branch of its own. Never rename or remove a signal, never
  change its arguments.
- `project.godot`: only ONE person edits it at a time (see the git rules).
- `scripts/world/draw_util.gd` and `scripts/world/drop_shadow.gd`: shared helpers. Only add to them.
- `scenes/world/main.tscn` (the main scene: level + HUD) and `scenes/world/test_level.tscn` (the main
  level scene): only ONE person edits them at a time.

If you need something from another area, **do not edit their files**. Emit or listen to an `Events`
signal, or call a method from the **node groups contract** below. If the signal you need does not
exist, add it to "Pending autoload additions" and tell the team.

## Autoloads

### `Events`: the signal bus (`scripts/autoload/events.gd`)

There are two kinds of signals:

- **Fact** signals: the system where the thing happened emits them.
- **Derived** signals: GameState emits them.

GameState connects before any scene node. So when your handler for a fact signal runs, GameState is
already up to date.

| Signal | Emitted by | Meaning |
|---|---|---|
| `player_hit(hit_position: Vector2, source: Node)` | hazards (B), via `HazardArea` | A hazard hit the player: hit feedback (grace, blink, shake). Emit it **only if `player.is_hittable()`**. It does not count a detection by itself. |
| `player_detected(source: Node, detected_position: Vector2)` | `HazardArea` (B, right after `player_hit`), cameras (B), guards (C) | **One detection.** GameState adds 1 and emits `player_spotted`. Emitters need a cooldown so one sighting counts once. |
| `player_spotted(spotted_position: Vector2)` | GameState (on every hit), cameras (B) | The player's position was revealed. The inspector uses it as the last known position. |
| `player_dodged(direction: Vector2)` | player (A) | A roll started. Use it for SFX and VFX. |
| `player_hidden(hide_spot: Node)` / `player_unhidden` | player (A) | The player entered or left a hide spot. |
| `player_caught` | Clouseau, guards (C) | Touched the player. GameState then emits `game_lost(&"caught")`. |
| `player_reached_exit` | exit zone (A) | GameState then emits `game_won` if the player has the diamond. |
| `detections_changed(count: int)` | GameState | The detection count changed (0..3). |
| `alarm_changed(new_level: int)` | GameState | **DEPRECATED**: same number as `detections_changed`. |
| `lockdown_started` | GameState | **The third detection: the final stage.** Every guard hunts the player (they know where they are) until the run ends. Not a loss. |
| `extra_life_collected` | extra life pickup (A) | GameState removes one detection (min 0). |
| `paint_changed(amount: int)` | GameState | The paint amount changed (`add_paint` / `use_paint`). |
| `player_blended` / `player_unblended` | player (A) | Blended into / left a painted wall. GameState sets `is_player_hidden`. |
| `noise_made(noise_position: Vector2, radius: float)` | paint ball (A) | Guards / Clouseau within `radius` px call their own `on_noise(position)`. |
| `puddle_created(puddle_position: Vector2)` | paint ball (A) | A puddle exists. The puddle calls `slip(seconds)` on whoever steps on it. |
| `camera_blinded(camera: Node)` | camera (B), from `blind()` | A lens was painted. |
| `clouseau_activated` | Clouseau (C) | He woke up (first detection). |
| `clouseau_sees_player(player_position: Vector2)` | Clouseau (C) | He sees the player now. Guards within their radius join the chase. |
| `clouseau_lost_player` | Clouseau (C) | Line of sight lost. Guards that joined stop chasing. |
| `gem_collected` | gem pickup (A) | GameState counts the gem. |
| `level_finished(stats: Dictionary)` | GameState (with `game_won`) | `{"time", "detections", "gems", "paint", "won"}`. The UI (D) turns it into 1-3 stars. |
| `key_collected(color: StringName)` | key pickup (A) | GameState stores the key. |
| `door_opened(color: StringName)` | door (A) | A door opened. |
| `diamond_stolen` | diamond (A) | GameState sets `has_diamond`. |
| `cameras_disabled` | control room (A) | Security cameras (B) must switch off. GameState sets `are_cameras_disabled`. |
| `game_won` / `game_lost(reason: StringName)` | GameState | The run ended. The only lose reason is `&"caught"`. |
| `game_reset` | GameState.reset() | A new run started. |

Colors are StringNames from `KeyColors.ALL`: `&"red"`, `&"blue"`, `&"green"`, `&"yellow"`.
`KeyColors.get_color(name)` returns the draw color.

### `GameState` (`scripts/autoload/game_state.gd`, FROZEN)

- **Read-only for other areas:** `detections` (0..`MAX_DETECTIONS` = 3), `is_lockdown` (from the
  third detection to the end of the run), `detections_left()`, `paint`, `start_paint` (export, 3), `gems`,
  `level_time` (s; runs until the run ends, stops while paused), `collected_keys`, `has_diamond`,
  `is_player_hidden` (hide spot or blended), `are_cameras_disabled`, `is_game_over`, `has_key(color)`,
  `get_level_stats()`.
- Helpers: `add_detections(n)`, `remove_detections(n)` (min 0), `add_paint(n)`, `use_paint(n) -> bool`
  (false = not enough, nothing spent), `reset()` (detections 0, paint = start_paint, gems 0, timer 0),
  `restart_level()` (reset + reload scene; bound to **R**).
- **Deprecated** (kept so old code runs): `alarm_level` (= detections), `raise_alarm(n)`
  (= add_detections), `MAX_ALARM` (= MAX_DETECTIONS), `alarm_changed`.
- Do not set its variables from other areas. Emit the matching fact signal or use a helper.

## Player contract (`scenes/player/player.tscn`, class `Player`)

- It is in group `"player"`, on collision layer `player`, and its origin is at its **feet**.
- `is_hittable()` is false during roll i-frames, during the post-hit grace time (`hit_grace_time`, 1 s),
  while hidden, and after the game ends. **Every hazard must check it.** `HazardArea` already does.
- `is_invulnerable()`, `is_rolling()`, `is_hiding()` (hide spot) and **`is_hidden()`** (hide spot
  OR blended) are available too. `facing` is the last move direction. AI and cameras use `is_hidden()`.
- **Blending:** `blend_into(wall)` / `unblend()` / `is_blended()` / `get_blend_wall()`. Blended =
  hidden, not hittable, cannot move; any movement input calls `unblend()`. They emit `player_blended` /
  `player_unblended`.
- **Paint (F / Q):** `paint_action()` (F) paints the nearest `PaintableWall` (`scenes/paint/
  paintable_wall.tscn`; 1 paint the first time, free after) and blends in, or calls `blind(camera_blind_time)`
  on the nearest `"cameras"` node (1 paint). `throw_paint()` (Q) throws a `PaintBall` (1 paint) at the
  mouse (if it moved lately) or `facing`; it lands at `throw_range` or before a wall, emits `noise_made`
  and `puddle_created` and leaves a `PaintPuddle` that calls `slip()`.
  **Map (C):** put a `PaintableWall` on the front face of a horizontal wall: origin = bottom-left
  corner of the face, on the floor line, snapped to the grid; set `width_tiles`.
  **Local signals for SFX (D):** `Player.paint_used(kind)` / `paint_failed`, `PaintableWall.painted`,
  `PaintBall.landed`, `PaintPuddle.slipped`, `Pickup.taken` (paint can, gem, extra life).
  Test room without the other branches: `scenes/player/paint_test.tscn` (F6), or
  `godot --headless --fixed-fps 60 res://scenes/player/paint_test.tscn -- autotest`.
- **Interaction (E):** put an `Area2D` on layer `interactables` or `hide_spots`. The Area2D **or its
  parent** must implement `interact(player: Player)`. E calls it on the nearest one in reach (56 px,
  under a tile). See `door.tscn`.
- **Hiding (stub):** a hide spot's `interact(player)` calls `player.hide_in(self)`. Pressing E again
  calls `unhide()`. Both emit the Events signals.
- All tuning values are `@export` in the inspector: speed, acceleration, roll speed/duration/i-frame
  window/cooldown/input buffer/hop, squash and stretch, and grace time.

## Node groups contract

Find other systems through these groups and call only the methods listed here.

| Group | Who | Must expose |
|---|---|---|
| `"player"` | the player (A) | `is_hidden()`, `is_invulnerable()`, `is_hittable()`, `global_position` |
| `"guards"` | every guard (C, `scenes/guards/guard.tscn`) | `on_noise(position: Vector2)`, `slip(seconds: float)`, `is_hunting` (lockdown) |
| `"clouseau"` | the inspector (C; also in old group `"inspector"`) | `on_noise(position: Vector2)`, `slip(seconds: float)`, `current_speed()`, `is_active`, `speed_tiers` |
| `"cameras"` | security cameras (B) | `blind(seconds: float)` (emits `camera_blinded`), `is_blind()` |
| `"paintable_walls"` | wall spots the player can blend into (A) | an `Area2D` on layer `paintable_walls`; A defines the rest |
| `"pickups"` | keys, extra lives, gems, paint cans (A) | nothing yet (for counting, e.g. "gems in this level") |

- Noise: the thrower emits `Events.noise_made(position, radius)`. Guards and Clouseau listen and call
  their own `on_noise()` if they are within the radius (the stubs already do).
- Puddles: an `Area2D` on layer `puddles` with mask `inspector` + `guards`; it calls
  `slip(seconds)` on a body that enters and has the method.
- Painting a lens: F finds the nearest node in `"cameras"` in reach and calls `blind(seconds)`.
- Guards seeing the player emit `player_detected(self, position)` (with a cooldown). A blended
  player is hidden, unless that guard saw the blend happen.
- **Lockdown:** on `lockdown_started` every guard sets `is_hunting` and chases the player's real
  position (read it from the `"player"` group) until the run ends. Whether a hidden / blended player
  is still found during the lockdown is area C's call (default: not while hidden).

## Trap template rules (area B; read `scripts/traps/laser_trap.gd`)

Every trap must follow these rules:

1. It is **one standalone scene** in `scenes/traps/`. You drop it into any room and configure it **only
   through `@export` variables**. It has no NodePaths to level nodes, and the level does no setup for it.
2. It does damage **only through a `HazardArea` child** (`scripts/traps/hazard_area.gd`). The trap
   switches `HazardArea.active`. HazardArea checks the overlapping player every physics frame, and calls
   `is_hittable()` before it emits `Events.player_hit` and then `Events.player_detected` (one
   detection). A trap **never** changes GameState itself.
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
| 7 | `paintable_walls` | 64 | Paintable wall spots (A) |
| 8 | `signals` | 128 | Signal machine projectiles (B), if they need their own layer |
| 9 | `puddles` | 256 | Paint puddles (A; mask: inspector 4 + guards 512) |
| 10 | `guards` | 512 | Guard bodies (C; mask: world) |

The player, the inspector and the guards do not collide with each other. Catching is an Area2D
(`CatchArea`, mask player) on Clouseau and on every guard.

## World / map (area C)

- `scenes/world/main.tscn` is the main scene: `Level` (the test level instance) and `DebugHud`.
- `scenes/world/test_level.tscn`:
  - `Floor` (TileMapLayer, not y-sorted, drawn first)
  - `World` (Node2D, y-sorted): `Walls` (TileMapLayer, y-sorted, `walls_layer.gd`), doors, traps,
    inspector, player
  - `Camera` (`game_camera.gd`: follows `target` with smoothing, limits fitted to the Walls tiles,
    shakes on hits)
- Tileset: `assets/world/world_tileset.tres` (64x64 tiles), atlas `placeholder_tiles.png`, source id 0.
  The tiles are (0,0) floor A, (1,0) floor B, (2,0) wall top, (3,0) wall face, (0,1)/(1,1) floor
  with shadow. Both wall tiles have full-tile collision on `world`.
- **Painting walls:** paint any wall tile. `WallsLayer.retile()` picks a face where floor is below
  and a top elsewhere, and adds floor shadows under walls. It runs at game start. In the editor, click
  **"Retile walls"** in the Walls inspector, then save. Make horizontal walls **2 tiles thick**
  (top + face) and vertical walls 1 tile thick.
- Tools (run from the project folder):
  - `godot --headless --script res://tools/build_test_level.gd`: repaints the test level tiles from
    its ASCII layout. It keeps all the other nodes.
  - `tools/generate_tiles_png.gd`, then `--import`, then `tools/build_tileset.gd`: regenerate the
    placeholder atlas and the tileset (only if you change the tile colors).
- Tile data in a `.tscn` is one binary blob, so **two people cannot merge map edits**. Only one person
  (C) edits the map.

## Conventions

- File and folder names: **lowercase snake_case**: `laser_turret.gd`, `laser_turret.tscn`. Node
  names: PascalCase. `class_name`: PascalCase. Do not name an autoload's script with a `class_name`.
- Use static typing (`var speed: float = 10.0`, `-> void`). Tuning values are `@export` with a
  `##` doc comment.
- Commit the `*.uid` and `*.import` files that Godot generates. `.godot/` is ignored.
- Line endings: LF everywhere (enforced by `.gitattributes`). Use tabs in GDScript, as Godot does.
- Mark unfinished parts with `# TODO(A|B|C|D): ...`.

## Git rules

- **Only one person edits `project.godot` and the main level scene (`test_level.tscn` / `main.tscn`)
  at a time.** Say so in the team chat before you start, and say so again when you have merged.
- Make small commits. Use short-lived branches (`a/door-keys`, `b/turret`, ...). **Merge to main often**
  (pull/rebase main first).
- **main must always run without errors.** Run the verify commands above before you merge.
- **Never rewrite another area's files.** Communicate through `Events` signals. If an interface must
  change, add a new signal or function next to the old one. Do not change the old one.

## Decisions taken in the foundation (change them only with the team)

- The game name "Pink Heist" is a placeholder.
- Input map: WASD + arrows to move, Space to dodge, E to interact, **F = paint** (`paint`),
  **Q = throw** (`throw`), plus **R = restart** (debug and game-over use). Keys use physical keycodes, so the layout works on AZERTY/QWERTZ. There is no gamepad
  mapping yet.
- Hits use a 1 s post-hit grace (invulnerable, blinking). Without it, a laser would count a detection
  every frame. Every hit emits `player_spotted`.
- Laser hitbox: an 8 px line on the floor, under a beam drawn 24 px higher. The player hitbox is a
  radius-16 circle (a quarter tile) at the feet. Both are smaller than the visuals, as in Gungeon.
- 3 detections, the third = lockdown (every guard hunts until the run ends). Detections never lose
  the game; being touched does. Clouseau's speed is one tier per detection count
  (`speed_tiers` = 220, 220, 290, 360 px/s for 0..3; he sleeps at 0). An extra life lowers the
  count (and his speed) but does not end a lockdown.
- `HazardArea` emits `player_hit` (feedback) and then `player_detected` (the count). GameState counts
  only `player_detected`.
- The extra life pickup stays on the floor while the player has 0 detections (`only_when_needed`),
  so it is never wasted.
- Physics interpolation is off and pixel snap is on. If camera jitter is a problem, enable
  `physics/common/physics_interpolation` and test.
- The inspector stub stands still in room B (dormant until the first detection; no AI yet). Touching
  him ends the game. The guard stub (`scenes/guards/guard.tscn`) stands still too; it is not placed in
  any level yet.
- The level prototypes' `restart_on_lockdown` (old "3 hits = restart") is off by default: the third
  detection shows "LOCKDOWN!" instead.
- Doors keep keys (they do not consume them). A door opens with E when the player has the key.

## What exists and what is still a stub

- **Done:** project setup, autoloads (core mechanics contract), player movement and roll, blend stub,
  test level (rooms A and B open, vault C behind the red door, an extra life in room A), pulsing
  laser template, HazardArea, cameras with `blind()`, turrets, keys, diamond, exit, red door,
  extra life pickup, inspector stub (dormant, speed formula, `on_noise`, `slip`), guard stub, debug
  HUD (3 detection eyes that pulse in a lockdown, paint, gems, timer), smoke test, five level prototypes.
- **Done A (feature/paint-and-pickups):** F (paint a wall + blend, paint a lens), Q (paint ball: noise
  + puddle), paintable wall, paint can and gem pickups (shared `Pickup` base with bob and burst).
- **TODO A:** hide spot scenes, locked-door feedback, place paintable walls / cans / gems in levels (with C).
- **TODO B:** signal machines, lens paint splat on the camera, react to `cameras_disabled`.
- **TODO C:** Clouseau AI (dormant -> walk to the player, line of sight, `clouseau_sees_player` /
  `clouseau_lost_player`), guard AI (patrol, vision -> `player_detected`, join the chase, investigate
  noise, slip, **hunt the player during the lockdown**), "saw the player blend" rule, the real map.
- **TODO D:** 1-3 star rating screen from `level_finished`, real HUD, win/lose screens, SFX/VFX,
  more tests.

## Pending autoload additions

`events.gd` and `game_state.gd` are frozen. Write what you need here (one line each: name, arguments,
who emits / reads it, why). One person adds them all in a small branch and clears this list.

- (none yet)
