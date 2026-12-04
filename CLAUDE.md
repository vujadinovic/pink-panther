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
- Pixel setup: 16x16 tiles. Internal resolution **480x270**, stretch mode `viewport`, **integer** scaling,
  nearest filtering, 2D transform snapping. The default window is 1440x810 (3x).
- **Art:** everything is placeholder `_draw()` shapes in flat colors, **except the player**, who uses
  sprites in `assets/player/` (see "Player art"). Walls use two shades of one color: dark top, lighter front face.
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
| **C** | inspector AI + map | `scenes/inspector/`, `scripts/inspector/`, `scenes/world/` + `scripts/world/` (except `interactables/`), `assets/world/`, `tools/build_test_level.gd` |
| **D** | UI / sound / effects / testing | `scenes/ui/`, `scripts/ui/`, `tests/`, future `assets/ui/` and `assets/sfx/` |

Shared files: change them only after you tell the others, and keep the change small.

- `project.godot`: only ONE person edits it at a time (see the git rules).
- `scripts/autoload/events.gd`: anyone may **append** a signal. Never rename or remove a signal, and
  never change its arguments.
- `scripts/world/draw_util.gd` and `scripts/world/drop_shadow.gd`: shared helpers. Only add to them.
- `scenes/world/main.tscn` (the main scene: level + HUD) and `scenes/world/test_level.tscn` (the main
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

- Sprites: `assets/player/{idle,walk_a,walk_b}/<dir>.png`, 32x32, 8 directions
  (`east, south_east, south, south_west, west, north_west, north, north_east`), high top-down view.
  `idle` is used when standing; `walk_a` and `walk_b` alternate while walking (the step swaps on the
  sign of the player's walk wobble).
- `PlayerVisual` builds a `Sprite2D` child at runtime (the scene is unchanged). It picks the sprite from
  `look_dir`. Feet are on the node origin. `sprite_scale` (default 0.5) makes the 32 px frames tile-sized.
- Public API is unchanged from the old blob: `look_dir`, `wobble`, `invulnerable`, `flash()`. Hit flash and
  roll i-frame lightening use a small shader; blink and roll squash still work through `modulate` / `scale`
  on the Visual node.
- The source sprites came from the team's generated "Make me a pink panther" exports (Idle, Walking
  silently, second walk state). The frames are static rotations, with no per-direction walk cycles yet.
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

- `scenes/world/main.tscn` is the main scene: `Level` (the test level instance) and `DebugHud`.
- `scenes/world/test_level.tscn`:
  - `Floor` (TileMapLayer, not y-sorted, drawn first)
  - `World` (Node2D, y-sorted): `Walls` (TileMapLayer, y-sorted, `walls_layer.gd`), doors, traps,
    inspector, player
  - `Camera` (`game_camera.gd`: follows `target` with smoothing, limits fitted to the Walls tiles,
    shakes on hits)
- Tileset: `assets/world/world_tileset.tres`, atlas `placeholder_tiles.png`, source id 0.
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
- **Keep this file up to date:** when you change something that affects the game, its structure, an
  interface, or the "what exists" list below, update CLAUDE.md in the same commit.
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
- Input map: WASD + arrows to move, Space to dodge, E to interact, plus **R = restart** (debug and
  game-over use). Keys use physical keycodes, so the layout works on AZERTY/QWERTZ. There is no gamepad
  mapping yet.
- Hits use a 1 s post-hit grace (invulnerable, blinking). Without it, a laser would raise the alarm
  every frame. Every hit emits `player_spotted`.
- Laser hitbox: a 2 px line on the floor, under a beam drawn 6 px higher. The player hitbox is a radius-4
  circle at the feet. Both are smaller than the visuals, as in Gungeon.
- Physics interpolation is off and pixel snap is on. If camera jitter is a problem, enable
  `physics/common/physics_interpolation` and test.
- The inspector stub stands still in room B. Touching him ends the game (to test the game_lost flow).
- Doors keep keys (they do not consume them). A door opens with E when the player has the key.

## What exists and what is still a stub

- **Done:** project setup, autoloads, player movement and roll, Pink Panther sprites (8 directions, idle + 2 walk frames), test level (rooms A and B open, vault
  C behind the red door), pulsing laser template, HazardArea, red door stub, inspector stub
  (interface only), debug HUD, smoke test.
- **TODO A:** keys, diamond, exit zone, hide spot scenes and enter/exit animation, locked-door feedback.
- **TODO B:** sweeping cameras (emit `player_spotted`, react to `cameras_disabled`), turrets with
  light-pulse patterns.
- **TODO C:** inspector AI (chase/search; use `current_speed()` and `last_known_player_position`),
  the real map.
- **TODO D:** real HUD (alarm meter, keys), win/lose screens, SFX/VFX (use `player_dodged`,
  `beam_changed` and the Events signals), more tests.
