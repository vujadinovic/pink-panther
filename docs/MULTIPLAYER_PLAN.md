# Pink Heist MP: foundation plan (1v1 Panther vs Clouseau)

> **Status (2026-12-04): phases 1-9 are done and on `main`.** Teammates and their agents: read `CLAUDE.md`, then
> only your part of section 6 (contract) and section 7 (brief). Everything below that is addressed to "the
> implementer" (sections 1-5, "do not implement networking", the branch name) applied to the foundation only.

This plan is for **one implementer (a Sonnet instance) working alone, phase by phase, with no other
context**. Read the whole file once before you start. Then do the phases **in order**. Commit after
every phase. Do not start a phase before the previous one meets its acceptance criteria.

- Godot **4.7.2 stable, standard build** (not .NET), GDScript only. The command is `godot`.
- **1 tile = 64 px.** Sizes in this plan are in px of the 64 px scale. Comments say the size in tiles.
- Work on branch **`feature/mp-foundation`** (it already exists and holds this file).
- **Do not implement networking** (no ENet, no RPC, no MultiplayerSpawner/Synchronizer). Build only the
  structure and the hooks in section 6. Two teammates build networking after this foundation is on main.
- The plan wins over the current `CLAUDE.md` until Phase 9 rewrites `CLAUDE.md`.
- If a step fails and the plan does not say what to do, choose the smallest fix that keeps the
  contracts in section 6 unchanged, and write it in `docs/MULTIPLAYER_PLAN_NOTES.md` (create it).

Contents:

1. Current repo state and what changes
2. Target folder structure and the archive
3. Phases (Phase 1 to Phase 9)
4. Map spec
5. New CLAUDE.md content
6. Contracts for the next phase (NET-1, NET-2, ABIL-P, ABIL-C)
7. Ready-to-paste prompts
8. Decisions and risks

---

## 1. Current repo state (2026-12-04) and what changes

### 1.1 Branches

| Branch | Where | Content |
|---|---|---|
| `main` (= `origin/main`, `8fb97c6`) | pushed | The **16 px foundation** (`a7ddcec`: 480x270 viewport, `Events` + `GameState` autoloads, player, laser trap, inspector stub, colored door, test level) plus three "Add files via upload" commits from a teammate: `likovi/` (raw 8-direction PNGs: `cuvar` = guard, `detektiv`, `pink panther`, `pink panther koji hoda`, `pink panther koji drzi lupu`), `Pink Panther Theme Song.mp3` (2.7 MB), `README.md` and `obezbedjenje izgled i animacije/` (an inspector visual script with `class_name InspectorVisual` and 4-frame inspector PNGs, 32 px world scale). |
| `origin/animacije` (`c9f6934`) | pushed | The **animation branch**. Built on main at `29556ca` (before the README/mp3/obezbedjenje uploads). See 1.2. |
| `levels/first-level-prototypes` -> `contract/scale-64-and-lives` -> `contract/core-mechanics` -> `feature/paint-and-pickups` | **local only, not pushed, not merged** | One linear chain (43 commits on top of `a7ddcec`). The **64 px scale** (1920x1080, `canvas_items`, every px value x4), five level prototypes, traps (laser, moving laser, turret + light pulses, security camera with `blind()`), guard stub, inspector stub with speed tiers, keys/diamond/exit/extra life/gems/paint cans, paint (F blend into a painted wall, paint a lens; Q paint ball with noise and puddle), detections (3, the third = lockdown), debug HUD, smoke test, level prototype test. `feature/paint-and-pickups` contains the whole chain. |
| `levels/first-level-prototypes-agy` | local, other worktree | Experiment. Not used. |

**Important:** the 64 px project setup (tileset, project settings, player tuning) exists only on the
local chain. `main` and `origin/animacije` are still 16 px based. This plan merges the chain first (Phase 1,
step 1) so the foundation is 64 px, then merges `origin/animacije`. The chain branches exist only on this
computer: **run this plan on this computer** (or push `feature/paint-and-pickups` first).

### 1.2 What `origin/animacije` contains (diff against main: 879 files, +21 534 / -456)

Art (all 64x64 frames, origin at the feet = bottom row 63, 8 directions named `east, south_east,
south, south_west, west, north_west, north, north_east`):

| Path | Frames |
|---|---|
| `assets/player_64/idle/<dir>.png` | Panther idle, 1 per direction |
| `assets/player_64/idle_b/<dir>.png` | Panther breath-in frame (idle breathing) |
| `assets/player_64/walk/<dir>/0..8.png` | Panther walk, 9 frames |
| `assets/player_64/roll/<dir>/0..15.png` | Panther roll (curled ball, one full spin), 16 frames |
| `assets/player_64/slide/<dir>/0..7.png` | Panther slide (lying, feet first), 8 frames |
| `assets/player/{idle,walk_a,walk_b}/<dir>.png` | 32x32 originals (source of the Scale2x upscale) |
| `assets/inspector_64/<dir>.png` | Clouseau idle |
| `assets/inspector_64/idle_b/<dir>.png` | Clouseau breath-in frame |
| `assets/inspector_64/walk/<dir>/0..7.png` | Clouseau walk, 8 frames |
| `assets/world/world_tiles.png`, `assets/items/items.png`, `assets/props/*.png` | Jewelry store art (32 px per 16-unit tile). Not used by this plan; kept for a later art pass. |
| `art_source/walkinganimacije/*.gif` (+ `art_source/.gdignore`) | Source GIFs of the walk cycle |
| `tools/*.py` | Art generators: `convert_walk_gifs.py`, `generate_detective_walk.py`, `generate_idle_breath.py`, `generate_roll_frames.py`, `generate_slide_frames.py`, `generate_world_art.py`, `jewelry_art.py`. They write into `assets/player_64/`, `assets/inspector_64/`, `assets/world/` ... **Keep these asset paths** so the tools keep working. |

Code (16 px world, camera zoom 2, sprites drawn at `sprite_scale = 0.35`):

- `scripts/player/player_visual.gd` (`class_name PlayerVisual`): Sprite2D built at runtime, flash shader,
  API `look_dir`, `move_speed`, `invulnerable`, `roll_phase` (0..1, -1 = none), `sliding`, `flash()`.
  Walk speed follows the real speed (`walk_cycle_distance` 36 units per 9 frames), idle breathing
  (`idle_fps` 2.5, `idle_pattern` [0,0,0,1,1,0]), walk hysteresis 12 / 6 units/s.
- `scripts/inspector/inspector_visual.gd` (no class_name): same idea, 8 walk frames, reads the parent
  body's `velocity` itself, `walk_cycle_distance` 30, hysteresis 6 / 3.
- `scripts/player/player.gd`: roll or slide on SPACE (50/50, `slide_chance`), 16 px tuning (speed 76).
- `scripts/inspector/inspector.gd`: chase AI on `scripts/world/nav_grid.gd` (`class_name NavGrid`).
- Jewelry store level: `scenes/world/jewelry_store.tscn`, `tools/build_jewelry_level.gd`,
  `scripts/world/prop.gd` (`Prop`), `scripts/items/pickup.gd` (`Pickup`, loot), `scripts/traps/security_camera.gd`
  (`SecurityCamera`), `scripts/world/interactables/exit_zone.gd` (`ExitZone`), `tools/measure_perf.gd`.
- Changes to `events.gd` (`loot_collected`), `game_state.gd` (loot), `walls_layer.gd` (3-tile walls, style rows),
  `game_camera.gd` (zoom 2, zoom blip), `door.gd`, `laser_trap.gd`, `debug_hud`, `smoke_test.gd`,
  `build_tileset.gd` (32 px atlas), `project.godot` (640x360 viewport), `CLAUDE.md`.
- Deletes `tools/build_test_level.gd`, `tools/generate_tiles_png.gd`, `scenes/world/test_level.tscn`,
  `assets/world/placeholder_tiles.png`.

### 1.3 Expected merge conflicts

A trial merge (main + chain, then `origin/animacije`) gave exactly these 23 conflicts:

| Kind | Paths |
|---|---|
| content (UU) | `CLAUDE.md`, `assets/world/world_tileset.tres`, `project.godot`, `scenes/inspector/inspector.tscn`, `scenes/ui/debug_hud.tscn`, `scripts/autoload/game_state.gd`, `scripts/inspector/inspector.gd`, `scripts/inspector/inspector_visual.gd`, `scripts/player/player.gd`, `scripts/player/player_visual.gd`, `scripts/traps/laser_trap.gd`, `scripts/ui/debug_hud.gd`, `scripts/world/game_camera.gd`, `scripts/world/interactables/door.gd`, `scripts/world/walls_layer.gd`, `tests/smoke_test.gd`, `tools/build_tileset.gd` |
| add/add (AA) | `scenes/traps/security_camera.tscn`, `scripts/traps/security_camera.gd`, `scripts/traps/security_camera.gd.uid` |
| modify/delete (UD) | `assets/world/placeholder_tiles.png`, `scenes/world/test_level.tscn`, `tools/generate_tiles_png.gd` |

Silent problems that are **not** reported as conflicts (the recipe in Phase 1 handles them):

- `scenes/world/main.tscn` and `scenes/player/player.tscn` merge cleanly but take animacije's 16 px values
  (main points to `jewelry_store.tscn`, shadow radii 8).
- `tools/build_test_level.gd` is deleted cleanly.
- `scripts/autoload/events.gd` gets `loot_collected` cleanly, but the chain's `game_state.gd` lacks loot.
- Duplicate `class_name Pickup` (`scripts/items/pickup.gd` vs `scripts/world/interactables/pickup.gd`): a
  parse error at startup unless animacije's file is archived.

Resolution rule: **the 64 px chain wins every file that both sides have. Animacije contributes only new
files. Its art and art tools stay where they are; its Godot gameplay files go to `archive/animacije/`.**

### 1.4 What changes

Single-player stealth game -> **1v1 local/LAN game: Pink Panther vs Inspector Clouseau**.

- Kept and adapted: movement, the 64 px tileset, `WallsLayer.retile()`, `GameCamera`, `DrawUtil`, drop
  shadow, the Panther and Clouseau animations, doors (now automatic, no keys).
- Removed from the active game (moved to `archive/`, not deleted): traps, guards, NPC inspector AI, paint,
  pickups, keys, detections, lockdown, rating, level prototypes, old HUDs, old tests, the `Events` and
  `GameState` autoloads.
- New: `MatchState` (authoritative match state), `LocalView` (whose camera/fog is shown), stub autoloads
  `Net` and `NetSync`, input components, the `Character` base, 3 ability slots, a generated long map,
  fog of war, match HUD.

---

## 2. Target folder structure

```
archive/                           .gdignore: Godot ignores it. Old code, read-only reference.
  README.md                        what is in here and which ideas to reuse
  scenes/ scripts/ tests/ tools/   the old single-player game, same relative paths as before
  animacije/                       Godot files of the animacije branch (16 px jewelry store) + its CLAUDE.md
art_source/                        .gdignore. Raw art: walkinganimacije/, likovi/, inspector_upload/, audio/
assets/
  player_64/ inspector_64/ player/ Panther and Clouseau frames (paths kept for tools/*.py)
  world/placeholder_tiles.png      64 px placeholder atlas (in use)
  world/world_tileset.tres         64 px tileset (in use)
  world/world_tiles.png, items/, props/   jewelry art (not used yet)
docs/MULTIPLAYER_PLAN.md
scenes/
  main.tscn                        boot scene (run/main_scene)
  characters/panther.tscn, clouseau.tscn, anim_preview.tscn, character_test.tscn
  world/map.tscn                   GENERATED by tools/build_map.gd, never edit by hand
  world/door.tscn, exit_zone.tscn, diamond.tscn
  match/match.tscn
  ui/match_hud.tscn, ability_slot_view.tscn
  abilities/panther/dash.tscn, panther_loadout.tres
  abilities/clouseau/reveal.tscn, clouseau_loadout.tres
scripts/
  main.gd
  autoload/match_state.gd, local_view.gd, net.gd (stub), net_sync.gd (stub)
  characters/character.gd, panther.gd, clouseau.gd, roles.gd, character_input.gd,
             local_keyboard_input.gd, scripted_input.gd, panther_visual.gd, clouseau_visual.gd,
             carry_icon.gd, anim_preview.gd, character_test.gd
  abilities/ability.gd, ability_slots.gd, ability_loadout.gd
  abilities/panther/dash_ability.gd
  abilities/clouseau/reveal_ability.gd
  match/match.gd, match_types.gd
  vision/vision.gd, fog_of_war.gd
  world/map.gd, door.gd, exit_zone.gd, diamond.gd, walls_layer.gd, game_camera.gd, draw_util.gd, drop_shadow.gd
  ui/match_hud.gd, ability_slot_view.gd
tests/smoke_test.tscn, smoke_test.gd
tools/build_map.gd, map_layout.txt, setup_project.gd, build_tileset.gd, generate_tiles_png.gd,
      strict_warnings.cfg, *.py (art tools from animacije)
```

### 2.1 Files that move to `archive/` (Phase 2), keeping their relative path

| From | Why |
|---|---|
| `scripts/autoload/events.gd`, `game_state.gd` (+ `.uid`) | replaced by `MatchState` |
| `scenes/player/`, `scripts/player/` (player, paint hint, paint test room, `player_visual.gd`) | replaced by `scenes/characters/` |
| `scenes/inspector/`, `scripts/inspector/` | NPC inspector; Clouseau is a player now |
| `scenes/guards/`, `scripts/guards/` | no guards |
| `scenes/traps/`, `scripts/traps/` | no traps |
| `scenes/paint/`, `scripts/paint/` | paint; idea source for Panther abilities |
| `scenes/world/interactables/`, `scripts/world/interactables/` | keys, colored door, diamond, exit, pickups |
| `scenes/world/props/`, `scripts/world/props/`, `scripts/world/floor_tint.gd` | props of the old levels |
| `scenes/world/main.tscn`, `scenes/world/test_level.tscn` | old main scene and test level |
| `scenes/levels/`, `scripts/levels/` | level prototypes |
| `scenes/ui/`, `scripts/ui/` (all files present at Phase 2) | old HUDs, level select |
| `tests/` (all files present at Phase 2) | old smoke test, level prototype test |
| `tools/build_test_level.gd`, `tools/build_level_prototypes.gd` | old level builders |

Stay active: `assets/**`, `scripts/world/draw_util.gd`, `drop_shadow.gd`, `walls_layer.gd`,
`game_camera.gd`, `tools/build_tileset.gd`, `tools/generate_tiles_png.gd`, `tools/strict_warnings.cfg`,
`tools/*.py`, `icon.svg`, dot files, `CLAUDE.md`, `docs/`.

---

## 3. Phases

### Standard verification (referred to as **VERIFY** below)

Run from the project folder. Every command must succeed.

```bash
godot --headless --import 2>&1 | grep -E "ERROR|SCRIPT ERROR" && echo "IMPORT: ERRORS" || echo "IMPORT: OK"
godot --headless --quit-after 600 2>&1 | grep -E "ERROR|WARNING" && echo "RUN: ERRORS" || echo "RUN: OK"
godot --headless res://tests/smoke_test.tscn 2>&1 | tail -n 5     # last line: SMOKE TEST: PASS
# strict mode
cp tools/strict_warnings.cfg override.cfg
godot --headless --quit-after 600 2>&1 | grep -E "ERROR|WARNING" && echo "STRICT RUN: ERRORS" || echo "STRICT RUN: OK"
godot --headless res://tests/smoke_test.tscn 2>&1 | tail -n 3      # SMOKE TEST: PASS
rm override.cfg
```

`IMPORT: OK`, `RUN: OK`, `STRICT RUN: OK` and `SMOKE TEST: PASS` twice are required. Fix every error
before you commit. If a WARNING line comes from the engine itself (no `res://` path in it, for example an
audio driver message), write it in `docs/MULTIPLAYER_PLAN_NOTES.md` and ignore it. `godot --check-only` gives false "Identifier not found" errors for autoloads: do not use it.

Code rules for every phase: static typing everywhere, tabs, `@export` tuning values with a `##` doc
comment (say the size in tiles), `class_name` in PascalCase (never on an autoload script), file names in
snake_case, origin of every character and standing prop at its feet/base, `@tool` + `_draw()` for code-drawn
things, `# TODO(NET-1|NET-2|ABIL-P|ABIL-C|LEAD): ...` for open points.

---

### Phase 1: merge the animation branch, wire the animations into new character scenes

Goal: the 64 px chain and `origin/animacije` are merged; the old game still runs; new `Panther` and
`Clouseau` scenes show every animation that exists (Panther idle, breathing, walk, roll, slide; Clouseau
idle, breathing, walk).

**1.1 Merge the 64 px chain** (no conflicts expected):

```bash
git checkout feature/mp-foundation
git branch --list feature/paint-and-pickups          # must print the branch; if not, STOP and ask the lead
git merge --no-ff feature/paint-and-pickups -m "Merge the 64 px single-player chain (base for the archive)"
```

Run the old checks (the chain's own smoke test must still pass):
`godot --headless --import`, `godot --headless --quit-after 600` (no errors),
`godot --headless res://tests/smoke_test.tscn` (SMOKE TEST: PASS). If this fails, STOP and report.

**1.2 Merge `origin/animacije` with the resolution recipe:**

```bash
git fetch origin
git merge --no-ff --no-commit origin/animacije       # 23 conflicts are expected (section 1.3)

# a) Everything that exists on our side keeps our (64 px) version. This also resolves all conflicts.
git checkout HEAD -- .

# b) Keep animacije's one useful .gitignore line.
grep -qx '__pycache__/' .gitignore || printf '__pycache__/\n' >> .gitignore

# c) Archive animacije's Godot gameplay files. New files move; files that exist on our side are copied.
mkdir -p archive/animacije && touch archive/.gdignore
for f in $(git diff --name-only --diff-filter=A HEAD...origin/animacije -- scenes scripts \
           tools/build_jewelry_level.gd tools/build_jewelry_level.gd.uid tools/measure_perf.gd tools/measure_perf.gd.uid); do
  mkdir -p "archive/animacije/$(dirname "$f")"
  if git cat-file -e "HEAD:$f" 2>/dev/null; then
    git show "origin/animacije:$f" > "archive/animacije/$f"
  else
    git mv "$f" "archive/animacije/$f"
  fi
done

# d) Reference copies of animacije's versions of shared files (for later ideas).
for f in CLAUDE.md project.godot scripts/autoload/events.gd scripts/autoload/game_state.gd \
         scripts/player/player.gd scripts/player/player_visual.gd scripts/inspector/inspector.gd \
         scripts/inspector/inspector_visual.gd scripts/world/walls_layer.gd scripts/world/game_camera.gd \
         scripts/world/interactables/door.gd scripts/traps/laser_trap.gd tests/smoke_test.gd \
         tools/build_tileset.gd assets/world/world_tileset.tres; do
  mkdir -p "archive/animacije/$(dirname "$f")"
  git show "origin/animacije:$f" > "archive/animacije/$f"
done
mv archive/animacije/CLAUDE.md archive/animacije/CLAUDE_animacije.md

git add -A
git diff --name-only --diff-filter=U                 # must print nothing
```

Then run `godot --headless --import`, the old main run and the old smoke test as in 1.1. They must pass
(the old game is unchanged; animacije only added art). Commit:
`git commit -m "Merge origin/animacije: Panther and Clouseau animation frames and art tools; gameplay archived"`.

**1.3 Move the raw uploads out of the import** (their folder names have spaces and one has a second
`InspectorVisual` class):

```bash
mkdir -p art_source/audio
git mv likovi art_source/likovi
git mv "obezbedjenje izgled i animacije" art_source/inspector_upload
git mv README.md art_source/inspector_upload/README_root_copy.md
git mv "Pink Panther Theme Song.mp3" art_source/audio/pink_panther_theme_song.mp3
git ls-files 'art_source/*.import' | xargs -r git rm -q
git commit -m "Raw art uploads to art_source (not imported)"
```

**1.4 Create `scripts/characters/panther_visual.gd`** from `git show origin/animacije:scripts/player/player_visual.gd`
with these changes:

- `class_name PantherVisual` (not `PlayerVisual`: the old one still exists until Phase 2).
- 64 px world: `sprite_scale` default **1.4** (64 px frame -> 90 px, about 1.4 tiles), `walk_cycle_distance`
  default **144.0**, walk hysteresis `move_speed > (24.0 if _walking else 48.0)`.
- Replace `roll_phase` and `sliding` by a generic pair (setters call `_update_frame()`):
  `var anim: StringName = &""` (`&""` = normal idle/walk, `&"roll"`, `&"slide"`; unknown names = normal)
  and `var anim_phase: float = -1.0` (0..1 while `anim` plays). Roll uses the same eased spin as before.
- Add `@export var roll_hop_height: float = 36.0` (0.56 tile): during `&"roll"` the sprite rises by
  `sin(anim_phase * PI) * roll_hop_height` (sprite position offset, the node origin stays at the feet).
- Keep `look_dir`, `move_speed`, `invulnerable`, `flash()`, the shader, idle breathing.
- Add `func get_current_texture() -> Texture2D` (returns the sprite texture; used by tests).

**1.5 Create `scripts/characters/clouseau_visual.gd`** from `git show origin/animacije:scripts/inspector/inspector_visual.gd`:

- `@tool`, `class_name ClouseauVisual`, `extends Node2D`.
- **Do not read the parent's velocity.** Same API as PantherVisual: `look_dir: Vector2`,
  `move_speed: float`, `anim: StringName`, `anim_phase: float` (Clouseau has no special frames yet:
  any `anim` shows the normal frames), `flash(duration := 0.12)` (copy PantherVisual's shader),
  `get_current_texture()`. Animation runs in `_process` like PantherVisual.
- `sprite_scale` **1.4**, `walk_cycle_distance` **120.0**, hysteresis `move_speed > (12.0 if _walking else 24.0)`.
- Frame paths stay `res://assets/inspector_64/...`.

**1.6 Create the skeleton `Character` base and the two scenes.** In this phase `character.gd` only feeds
the visual. Phase 3 completes it without changing these fields.

`scripts/characters/character.gd`:

```gdscript
class_name Character
extends CharacterBody2D
## Base of Panther and Clouseau. Origin = feet. (Phase 1 skeleton; Phase 3 adds movement.)

## Role of this character: &"panther" or &"clouseau" (see Roles).
@export var role: StringName = &""
## Last non-zero move direction (normalized). Synced over the network later.
var facing: Vector2 = Vector2.DOWN
## Current speed in px/s. Drives the walk animation. Synced over the network later.
var move_speed: float = 0.0
## Special animation (&"" = normal, &"roll", &"slide", ...). Synced over the network later.
var anim: StringName = &""
## Progress of `anim`, 0..1 (-1 = none). Synced over the network later.
var anim_phase: float = -1.0

@onready var _visual: Node2D = $Visual


func _process(_delta: float) -> void:
	_apply_visual()


func get_visual() -> Node2D:
	return _visual


func _apply_visual() -> void:
	_visual.set("look_dir", facing)
	_visual.set("move_speed", move_speed)
	_visual.set("anim", anim)
	_visual.set("anim_phase", anim_phase)
```

`scripts/characters/panther.gd`: `class_name Panther extends Character`, `_init()` sets `role = &"panther"`.
`scripts/characters/clouseau.gd`: `class_name Clouseau extends Character`, `_init()` sets `role = &"clouseau"`.

`scenes/characters/panther.tscn`:

```
Panther (CharacterBody2D, panther.gd)  groups ["characters", "panther"]
    collision_layer = 2, collision_mask = 1, motion_mode = 1 (floating)
├─ Shadow (Node2D, scripts/world/drop_shadow.gd)   radii = Vector2(30, 12)
├─ Visual (Node2D, scripts/characters/panther_visual.gd)
└─ CollisionShape2D   position (0, -12), CircleShape2D radius 16 (a quarter tile)
```

`scenes/characters/clouseau.tscn`: the same with `clouseau.gd`, `clouseau_visual.gd`, groups
`["characters", "clouseau"]`, `collision_layer = 4`, `collision_mask = 1`, shadow radii `Vector2(30, 12)`.

**1.7 Animation preview** `scenes/characters/anim_preview.tscn` (root `AnimPreview` Node2D,
`scripts/characters/anim_preview.gd`, children: a `Camera2D` at (0,0), one Panther at (-160, 0), one
Clouseau at (160, 0)). The script draws a dark floor rect (`_draw`, 1200x700 centered) and loops:

1. 0-4 s: both walk a circle of radius 160 px around their start point at 300 px/s (set `position`,
   `facing` = tangent, `move_speed` = 300). Every direction shows.
2. 4-5 s: stand still (`move_speed` 0): idle + breathing.
3. 5-5.32 s: Panther `anim = &"roll"`, `anim_phase` 0 -> 1 while moving 213 px right; then `anim = &""`.
4. 5.5-5.82 s: Panther `anim = &"slide"`, the same back to the left.
5. Repeat.

With `-- autotest` in `OS.get_cmdline_user_args()`, it runs 7 s, then checks and prints:
Panther showed >= 6 different textures, Clouseau >= 6, a Panther texture path containing `/roll/` and one
containing `/slide/` appeared (`get_current_texture().resource_path`). Print `ANIM PREVIEW: PASS` or
`ANIM PREVIEW: FAIL <reason>` and `get_tree().quit(0 or 1)`.

**Acceptance Phase 1:**

- `git log --oneline -4` shows the two merges and the art_source commit; `git diff --name-only --diff-filter=U` is empty.
- `ls archive/.gdignore archive/animacije/scripts/items/pickup.gd archive/animacije/CLAUDE_animacije.md` succeed.
- `godot --headless --import` without errors; `godot --headless --quit-after 600` (still the OLD game) without
  errors; `godot --headless res://tests/smoke_test.tscn` prints `SMOKE TEST: PASS` (old test).
- `godot --headless --fixed-fps 60 res://scenes/characters/anim_preview.tscn -- autotest` prints `ANIM PREVIEW: PASS`.
- Optional visual check (x11 + no vsync, see the screenshot note in section 8):
  `godot --display-driver x11 --disable-vsync res://scenes/characters/anim_preview.tscn`.
- Commit: `Characters: Panther and Clouseau scenes with all animations, preview scene`.

---

### Phase 2: clean slate

Goal: the old game is in `archive/`. The project has the new autoloads (stubs), new input map, new layers
and a boot scene. The main scene runs the animation preview for now.

**2.1 Archive** every path in section 2.1 with `git mv` to `archive/<same path>` (keep each `.uid` and
`.import` with its file). Keep `scenes/autoload/.gitkeep` out of it: delete `scenes/autoload/`.
Write `archive/README.md`: one paragraph per folder saying what it was and which ideas the ability people
may reuse (paint blend `archive/scripts/player/player.gd` `blend_into()` + `archive/scripts/paint/`;
paint ball noise/puddle; hide spots; roll/slide `archive/animacije/scripts/player/player.gd`; camera
vision cone `archive/scripts/traps/security_camera.gd`; lasers/turrets `archive/scripts/traps/`; chase AI and grid
pathfinding `archive/animacije/scripts/inspector/inspector.gd` + `archive/animacije/scripts/world/nav_grid.gd`;
guard stub). State clearly: **nothing in archive/ is loaded; copy code out of it, never reference it.**

**2.2 Edit the kept world scripts** so nothing references `Events`, `GameState`, `KeyColors` or archived classes:

- `scripts/world/game_camera.gd`: delete the `Events.player_hit` connection and `_on_player_hit`.
  Keep `target`, `bounds_layer`, `shake()`. (Phase 5 adds LocalView following.)
- `walls_layer.gd`, `draw_util.gd`, `drop_shadow.gd`: unchanged (check with grep).

**2.3 Shared types.** `scripts/characters/roles.gd`:

```gdscript
class_name Roles
extends RefCounted
## The two player roles. Use these constants, never string literals.

const PANTHER: StringName = &"panther"
const CLOUSEAU: StringName = &"clouseau"
const ALL: Array[StringName] = [PANTHER, CLOUSEAU]


static func other(role: StringName) -> StringName:
	return CLOUSEAU if role == PANTHER else PANTHER


static func display_name(role: StringName) -> String:
	return "Pink Panther" if role == PANTHER else "Inspector Clouseau"
```

`scripts/match/match_types.gd`:

```gdscript
class_name MatchTypes
extends RefCounted
## Enums and constants shared by MatchState, Match, HUD and network code.

enum Phase { IDLE, COUNTDOWN, PLAYING, ENDED }
enum ExitMode { FIXED, RANDOM }

const REASON_CAUGHT: StringName = &"caught"        ## Clouseau touched the Panther.
const REASON_TIME_UP: StringName = &"time_up"      ## The match timer ran out.
const REASON_ESCAPED: StringName = &"escaped"      ## The Panther reached the active exit with the diamond.
const REASON_DISCONNECT: StringName = &"disconnect" ## The other peer left (NET-1).

## Effect parameter keys understood by the foundation (see MatchState.request_effect).
const PARAM_SPEED_MULT: StringName = &"speed_mult"   ## float, multiplies max speed
const PARAM_ROOTED: StringName = &"rooted"           ## bool, cannot move
const PARAM_SILENCED: StringName = &"silenced"       ## bool, cannot use abilities
const PARAM_REVEALED: StringName = &"revealed"       ## bool, visible to the opponent through walls
const PARAM_INVISIBLE: StringName = &"invisible"     ## bool, hidden from the opponent even in sight
const PARAM_UNCATCHABLE: StringName = &"uncatchable" ## bool, a touch does not catch
```

**2.4 Stub autoloads** (no `class_name`; each starts with a `##` comment naming its owner):

- `scripts/autoload/match_state.gd`: `extends Node` + `## Filled in Phase 5.`
- `scripts/autoload/local_view.gd`: `extends Node` + `## Filled in Phase 5.`
- `scripts/autoload/net.gd` (owner NET-1 later):

```gdscript
extends Node
## Network session (owner: NET-1). Foundation stub: local mode only, no networking.

## True while a LAN session (host or client) is running.
func is_networked() -> bool:
	return false


## The scene main.gd opens at startup. NET-1 returns its menu scene here.
func get_start_scene_path() -> String:
	return "res://scenes/characters/anim_preview.tscn"


## The role this computer plays in a network session; &"" in local mode (both roles on one PC).
func get_local_role() -> StringName:
	return &""
```

- `scripts/autoload/net_sync.gd` (owner NET-2 later): `extends Node` + `## Game sync (owner: NET-2). Foundation stub: empty.`

**2.5 `tools/setup_project.gd`** (idempotent; run with `godot --headless --script res://tools/setup_project.gd`).
It edits `ProjectSettings` and calls `ProjectSettings.save()`:

- Autoloads: remove `autoload/Events` and `autoload/GameState` (`set_setting(key, null)`); set, in this order,
  `autoload/MatchState = "*res://scripts/autoload/match_state.gd"`, `autoload/LocalView = "*res://scripts/autoload/local_view.gd"`,
  `autoload/Net = "*res://scripts/autoload/net.gd"`, `autoload/NetSync = "*res://scripts/autoload/net_sync.gd"`.
- `application/run/main_scene = "res://scenes/main.tscn"`, `application/config/name = "Pink Heist MP"`.
- Layer names `layer_names/2d_physics/layer_N`: 1 `world`, 2 `panther`, 3 `clouseau`, 4 `triggers`,
  5 `ability_objects`; set layers 6..10 to `null`.
- Input: remove `move_left`, `move_right`, `move_up`, `move_down`, `dodge`, `interact`, `paint`, `throw`.
  Create these actions (InputEventKey with **`physical_keycode`**, `deadzone` 0.2):

| Action | Keys | Action | Keys |
|---|---|---|---|
| `p1_move_left` | `KEY_A` | `p2_move_left` | `KEY_LEFT` |
| `p1_move_right` | `KEY_D` | `p2_move_right` | `KEY_RIGHT` |
| `p1_move_up` | `KEY_W` | `p2_move_up` | `KEY_UP` |
| `p1_move_down` | `KEY_S` | `p2_move_down` | `KEY_DOWN` |
| `p1_ability_1` | `KEY_1` | `p2_ability_1` | `KEY_COMMA`, `KEY_KP_1` |
| `p1_ability_2` | `KEY_2` | `p2_ability_2` | `KEY_PERIOD`, `KEY_KP_2` |
| `p1_ability_3` | `KEY_3` | `p2_ability_3` | `KEY_SLASH`, `KEY_KP_3` |
| `switch_view` | `KEY_TAB` | `restart` | `KEY_R` |

Print `setup_project: OK` and `quit(0)`; on a save error print it and `quit(1)`. Keep display, rendering and
physics settings as they are (1920x1080, `canvas_items`, GL Compatibility, snap). After running it, check
`git diff project.godot`: only autoload, main scene, name, layer and input lines may change. If Godot
reorders other lines, that is fine; if it drops display/rendering settings, restore them by hand.

**2.6 Boot scene.** `scenes/main.tscn` = one `Node` named `Main` with `scripts/main.gd`:

```gdscript
extends Node
## Boot: opens the scene Net chooses (local match, or NET-1's menu later).

func _ready() -> void:
	get_tree().change_scene_to_file.call_deferred(Net.get_start_scene_path())
```

**2.7 New smoke test** `tests/smoke_test.tscn` (root `Node` with `tests/smoke_test.gd`). Structure used by
all later phases:

```gdscript
extends Node
## Foundation smoke test. Run: godot --headless res://tests/smoke_test.tscn

var _failures: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_boot()
	# Later phases add: await _test_characters(), _test_map(), _test_match(), _test_objectives(),
	# _test_abilities(), _test_fog(), _test_network_hooks()
	if _failures.is_empty():
		print("SMOKE TEST: PASS")
		get_tree().quit(0)
	else:
		for f in _failures:
			print("  FAIL: ", f)
		print("SMOKE TEST: FAIL (%d)" % _failures.size())
		get_tree().quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
```

`_test_boot()`: the four autoloads exist (`get_node_or_null("/root/MatchState")` etc.), `Net.is_networked()`
is false, `ProjectSettings.get_global_class_list()` has **no** class named `Player`, `PlayerVisual`,
`Inspector`, `PaintableWall`, `HazardArea`, `KeyColors` (all archived), every input action from 2.5 exists
(`InputMap.has_action`) and the old actions (`dodge`, `paint`, `throw`, `interact`) do not.

**Acceptance Phase 2:**

- `rm -rf .godot` (stale class cache), then **VERIFY**.
- `grep -rnE "Events\.|GameState\.|KeyColors" scripts scenes tests tools --include=*.gd --include=*.tscn` prints nothing.
- `godot --headless --fixed-fps 60 res://scenes/characters/anim_preview.tscn -- autotest` still passes.
- Commit: `Clean slate: archive the single-player game, new autoload stubs, input map and layers`.

---

### Phase 3: input components and the Character base

Goal: each character reads a small input component. Both characters move on one keyboard in a test room.

**3.1 `scripts/characters/character_input.gd`** (frozen API):

```gdscript
class_name CharacterInput
extends Node
## Where a character gets its intent from. This base gives no input (remote characters).
## Subclasses: LocalKeyboardInput (keys), ScriptedInput (tests, bots); NET-2 may add a network one.

## An ability key was pressed (slot 0..2). The character connects it to request_ability().
signal ability_pressed(slot: int)


## Desired move direction, length 0..1.
func get_move_vector() -> Vector2:
	return Vector2.ZERO


## Key label for a slot, for the HUD ("1", ",", ...). "" if none.
func get_slot_key_label(_slot: int) -> String:
	return ""
```

**3.2 `scripts/characters/local_keyboard_input.gd`**: `class_name LocalKeyboardInput extends CharacterInput`.

- `@export_enum("p1", "p2", "any") var action_set: String = "p1"` (`any` = both sets; used on a network peer).
- `@export var enabled: bool = true`
- `get_move_vector()`: `Input.get_vector(prefix + "move_left", ...right, ...up, ...down)`; for `any` add both
  and `limit_length(1.0)`; zero when not enabled.
- `_physics_process`: for slot 0..2, if `Input.is_action_just_pressed(prefix + "ability_%d" % (slot + 1))`
  (either set for `any`), emit `ability_pressed(slot)`.
- `get_slot_key_label(slot)`: the first InputEventKey of the action ->
  `OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(ev.physical_keycode))`
  (for `any` use the p1 set).

**3.3 `scripts/characters/scripted_input.gd`**: `class_name ScriptedInput extends CharacterInput` with
`var move: Vector2 = Vector2.ZERO` (returned by `get_move_vector()`) and `func press(slot: int) -> void`
(emits `ability_pressed`). Used by tests and the preview.

**3.4 Complete `scripts/characters/character.gd`** (keep the Phase 1 fields). Final API (frozen after the foundation):

```gdscript
class_name Character
extends CharacterBody2D

## Emitted after set_input() replaced the input component.
signal input_changed(new_input: CharacterInput)

@export var role: StringName = &""
@export_group("Movement")
## Top speed (px/s). Panther 380 = 5.9 tiles/s; Clouseau 360.
@export var max_speed: float = 380.0
## Acceleration toward the input direction (px/s²).
@export var acceleration: float = 5600.0
## Deceleration with no input (px/s²).
@export var friction: float = 6400.0
@export_group("Vision")
## Sight radius in tiles (fog of war and seeing the opponent). 8 tiles = 512 px.
@export var vision_radius_tiles: float = 8.0

var facing: Vector2 = Vector2.DOWN
var move_speed: float = 0.0
var anim: StringName = &""
var anim_phase: float = -1.0
## Network peer that controls this character (1 = host / local). Set before add_child.
var peer_id: int = 1
## Optional: if valid, request_ability(slot) calls ability_router.call(self, slot) instead of
## execute_ability(slot). NET-2 can route ability requests through the host with it.
var ability_router: Callable = Callable()
## The current input component (child named "Controls" by default).
var input: CharacterInput

func _enter_tree() -> void            # set_multiplayer_authority(peer_id)
func _ready() -> void                 # add_to_group("characters") and add_to_group(role); input = $Controls; connect input.ability_pressed -> request_ability
func is_locally_controlled() -> bool  # is_multiplayer_authority()
func set_input(new_input: CharacterInput) -> void   # frees the old Controls child, adds new_input named "Controls", reconnects, emits input_changed
func get_move_input() -> Vector2      # last move vector read this frame (zero for remote)
func request_ability(slot: int) -> bool   # THE single entry point (see 3.5)
func execute_ability(slot: int) -> bool   # runs the ability on this peer (owner); used by request_ability and routers
func get_abilities() -> AbilitySlots      # $Abilities or null (Phase 7)
func get_vision_radius() -> float         # vision_radius_tiles * 64.0
func start_forced_move(from_velocity: Vector2, to_velocity: Vector2, duration: float, anim_name: StringName = &"") -> void
func is_forced_moving() -> bool
func add_speed_modifier(id: StringName, multiplier: float, duration: float) -> void   # local self-buff (owner only)
func play_action_anim(anim_name: StringName, duration: float) -> void                 # anim without movement
func get_visual() -> Node2D
static func find(tree: SceneTree, find_role: StringName) -> Character    # first node in group find_role
```

Behaviour:

- `_physics_process(delta)`:
  - Not locally controlled: do not move; only `_apply_visual()` (position and the four anim fields are
    synced by NET-2 later). Return.
  - Read `var dir: Vector2 = input.get_move_vector() if input != null else Vector2.ZERO`; store it for
    `get_move_input()`.
  - If `not MatchState.can_move(role)`: cancel a forced move, `dir = Vector2.ZERO`.
  - Forced move active: `velocity = from.lerp(to, t)` with `t = elapsed / duration`,
    `anim_phase = t`; at the end `anim = &""`, `anim_phase = -1`.
  - Else: `target = dir * max_speed * MatchState.get_speed_multiplier(role) * _local_speed_multiplier()`;
    `velocity = velocity.move_toward(target, (acceleration if dir != Vector2.ZERO else friction) * delta)`.
  - `move_and_slide()`. `facing` = `velocity.normalized()` when `velocity.length() > 24.0` (forced moves use
    their direction); `move_speed = velocity.length()`. Advance `play_action_anim` timers.
  - `_apply_visual()` (move it from `_process` to `_physics_process`; delete the Phase 1 `_process`).
- Speed modifiers: Dictionary `id -> {mult, left}`; ticks down; product of all.
- `request_ability(slot)`: return false if `slot` not in 0..2 or not `is_locally_controlled()`.
  If `ability_router.is_valid()`: `return ability_router.call(self, slot)`. Else `return execute_ability(slot)`.
- `execute_ability(slot)`: return false if `not MatchState.can_act(role)` or `get_abilities() == null`;
  else `return get_abilities().try_activate(slot)`.

`panther.gd` / `clouseau.gd`: defaults only. Panther `max_speed` 380. Clouseau `max_speed` 360.

**3.5 Scenes:** add to both character scenes a child `Controls` (Node, `local_keyboard_input.gd`):
Panther `action_set = "p1"`, Clouseau `action_set = "p2"`.

**3.6 Test room** `scenes/characters/character_test.tscn` (root Node2D `character_test.gd`): a 20x12 tile
room drawn with `_draw` (floor color) and four `StaticBody2D` walls (layer 1) around it, plus 2 small wall
blocks inside; a Panther and a Clouseau; a `Camera2D` (zoom 0.75) centered on the room. Playable by hand:
WASD and the arrows move the two characters at once.

**3.7 Update `anim_preview.gd`**: drive both characters through `ScriptedInput` (`character.set_input(ScriptedInput.new())`
then set `.move` around the circle; roll/slide through `start_forced_move(dir * 840, dir * 320, 0.32, &"roll")`
and `&"slide"`). The autotest still checks the same things.

**3.8 Smoke test** `_test_characters()`: instance `character_test.tscn`; replace both inputs with
`ScriptedInput`; Panther `move = Vector2.RIGHT` for 30 physics frames -> moved right by > 120 px and
`facing.x > 0.9`; Clouseau with `Vector2.ZERO` did not move; `Panther.is_locally_controlled()` is true;
a forced move of 0.32 s covers 150..260 px; `Character.find(get_tree(), Roles.CLOUSEAU)` returns the
Clouseau; a wall stops the Panther (`move` into a wall for 60 frames: x stays below the wall's x).
Free the scene at the end.

**Acceptance Phase 3:** **VERIFY**; anim preview autotest passes; by hand: `godot res://scenes/characters/character_test.tscn`,
WASD moves the Panther, arrows move Clouseau, both animate. Commit: `Characters: input components, Character base, test room`.

---

### Phase 4: the map generator, doors, exits and the diamond

Goal: `tools/build_map.gd` turns `tools/map_layout.txt` (section 4) into `scenes/world/map.tscn`.
Doors open by themselves.

**4.1 `scripts/world/door.gd`** (new, `@tool`, `class_name Door extends StaticBody2D`):

```
Door (StaticBody2D, door.gd)  collision_layer = 1 (world), collision_mask = 0
├─ CollisionShape2D        (RectangleShape2D created in _ready with .new())
└─ Sensor (Area2D)         collision_layer = 0, collision_mask = 6 (panther + clouseau), monitorable = false
   └─ CollisionShape2D     (RectangleShape2D created in _ready)
```

Exports: `size_tiles: Vector2i = Vector2i(2, 2)` (redraw + reshape on set); `door_color: Color = Color("7a4e2d")`;
`sensor_margin_tiles: float = 1.0` (the sensor = door rect grown by this on every side);
`close_delay: float = 1.0` (s with nobody in the sensor before it closes); `open_time: float = 0.15` (s, visual
slide); `starts_open: bool = false`; `auto_open: bool = true`.
Signals: `opened`, `closed`. API: `var is_open: bool`, `open()`, `close()`.
Origin = **bottom-left corner** of the door rect on the grid (like the old door). Rect = `Rect2(0, -h, w, h)`.

Logic (`_physics_process`, not in the editor): if `auto_open`: someone in the sensor -> open now; nobody for
`close_delay` -> close. Opening disables the body shape (`set_deferred("disabled", true)`), closing enables it.
Door state is **local on every peer** (it follows from the synced character positions).
Draw: closed = like the old door (dark top rows, front face on the bottom tile row, a panel per tile) in
`door_color`, no keyhole; open = a 8 px threshold strip; animate with `_open_amount` 0..1 over `open_time`
(the panel shrinks upward). Works for 2x2 doors (horizontal walls) and 1x2 doors (vertical walls).

**4.2 `scripts/world/exit_zone.gd`** (`@tool`, `class_name ExitZone extends Area2D`), scene `scenes/world/exit_zone.tscn`:

```
ExitZone (Area2D, exit_zone.gd)  collision_layer = 8 (triggers), collision_mask = 2 (panther), monitorable = false
└─ CollisionShape2D (RectangleShape2D created in _ready)
```

Exports: `exit_id: int = 0`, `size_tiles: Vector2i = Vector2i(2, 2)`. Origin = bottom-left corner. Lies flat on
the floor (it lives under `FloorDecals`, not under the y-sorted `World`).
Logic (`_physics_process`): if `MatchState.phase == PLAYING` and a body in group `panther` overlaps ->
`MatchState.report_exit_touched(Roles.PANTHER, exit_id)` (MatchState ignores it unless this peer is the
authority and the rules match).
Draw (redraw on `LocalView.view_role_changed`, `MatchState.active_exit_changed`, `MatchState.phase_changed`):
let `known: int = MatchState.get_active_exit_for(LocalView.view_role)`.

| Case | Look |
|---|---|
| FIXED mode and `exit_id != fixed_exit_id` | nothing (not drawn, not active) |
| FIXED mode and `exit_id == fixed_exit_id` | green mat with "EXIT"; brighter + pulsing once the diamond is taken |
| RANDOM mode and `known == exit_id` | green pulsing mat with "EXIT" and an arrow-up glyph |
| RANDOM mode otherwise | neutral grey hatch with a "?" (the viewer cannot tell which one is real) |

MatchState and LocalView are still stubs in Phase 4. So in Phase 4 the exit always draws the neutral hatch
and has no logic; Phase 6 adds the trigger logic, the table above and the signal connections. The same goes
for the diamond (4.3).

**4.3 `scripts/world/diamond.gd`** (`@tool`, `class_name Diamond extends Node2D`), scene `scenes/world/diamond.tscn`:

```
Diamond (Node2D, diamond.gd)    origin = base of the pedestal
├─ Shadow (drop_shadow.gd)      radii (36, 12)
└─ PickupArea (Area2D)          layer 8 (triggers), mask 2 (panther), monitorable = false
   └─ CollisionShape2D          CircleShape2D radius 40, position (0, -16)
```

Draw: a stone pedestal (64 wide, 40 tall, top + front face, outline 3 px) and on it a cyan diamond
(about 28x24 px) that bobs 4 px and sparkles. Exports `bob_height: float = 4.0`, `gem_color: Color = Color("7fe8ff")`.
When `MatchState.diamond_holder != &""` the gem is not drawn (Phase 6 logic: every physics frame, if
`MatchState.phase == PLAYING`, the holder is empty and a `panther` body overlaps -> `MatchState.report_diamond_touched(Roles.PANTHER)`).

**4.4 `scripts/world/map.gd`** (`class_name Map extends Node2D`): the root script of the generated map.

```gdscript
const TILE: int = 64
func get_spawn_position(spawn_role: StringName) -> Vector2   # Spawns/PantherSpawn or Spawns/ClouseauSpawn global_position
func get_exits() -> Array[ExitZone]                          # children of FloorDecals/Exits
func get_exit(exit_id: int) -> ExitZone                      # null if none
func get_exit_ids() -> Array[int]                            # sorted
func get_diamond() -> Diamond                                # World/Diamond
func get_characters_root() -> Node2D                         # World/Characters
func get_ability_objects_root() -> Node2D                    # World/AbilityObjects
func get_walls() -> WallsLayer                               # World/Walls
func get_doors() -> Array[Door]                              # children of World/Doors
```

**4.5 `tools/build_map.gd`** (`extends SceneTree`; run `godot --headless --script res://tools/build_map.gd`).
It reads `res://tools/map_layout.txt` (section 4) and **builds `scenes/world/map.tscn` from scratch** each time
(the map scene is generated; nobody edits it by hand). Generated tree:

```
Map (Node2D, map.gd)
├─ Floor (TileMapLayer)            tile_set = world_tileset.tres, not y-sorted
├─ FloorDecals (Node2D)            not y-sorted: things that lie flat on the floor
│  └─ Exits (Node2D)               ExitZone instances "Exit0", "Exit1", ...
├─ World (Node2D)                  y_sort_enabled = true
│  ├─ Walls (TileMapLayer)         walls_layer.gd, y_sort_enabled = true, floor_layer = ../../Floor
│  ├─ Doors (Node2D)               y_sort_enabled = true; Door instances "Door00", "Door01", ...
│  ├─ Diamond (diamond.tscn)
│  ├─ AbilityObjects (Node2D)      y_sort_enabled = true (ability-made objects go here)
│  └─ Characters (Node2D)          y_sort_enabled = true (characters are spawned here)
└─ Spawns (Node2D)
   ├─ PantherSpawn (Marker2D)
   └─ ClouseauSpawn (Marker2D)
```

Rules:

- Every non-space character except `#` gets a floor tile `(0, 0)` on `Floor`. `#` gets `(2, 0)` on `Walls`.
  Then `walls.floor_layer = floor`, `walls.retile()` (as `archive/tools/build_test_level.gd` did).
- `D` cells: group 4-connected `D` cells; each group must be a rectangle (else `push_error` + `quit(1)`).
  One `Door` per group: `size_tiles` = group size, `position = Vector2(min_x * 64, (max_y + 1) * 64)`.
  Name doors `Door00`, `Door01`, ... in row-major order of their top-left cell (so the output is stable).
- Digits `0`-`9`: group by digit (each digit = one rectangle) -> `ExitZone` with `exit_id` = digit,
  same position rule. Exit ids must be 0..N-1 without gaps.
- `P` / `C`: exactly one each -> Marker2D at `Vector2((x + 0.5) * 64, (y + 0.5) * 64)`.
- `$`: exactly one -> Diamond at `Vector2((x + 0.5) * 64, (y + 1) * 64 - 8)`.
- Set `owner = root` on every created node (and instance roots; use
  `PackedScene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)` for door/exit/diamond so they stay instances).
- Pack and save to `res://scenes/world/map.tscn`. Print `build_map: 116x27, 23 doors, 4 exits -> OK`.

**4.6 Smoke test** `_test_map()`: load and instance `map.tscn`; `get_exit_ids() == [0, 1, 2, 3]`; 23 doors;
spawns exist; the Panther spawn is in the top half (`y < 10 * 64`) and the Clouseau spawn in the bottom half
(`y > 17 * 64`) with `abs(dx) < 64`; the diamond `x > 101 * 64`; `Walls.get_cell_source_id(Vector2i(0, 0)) != -1`.
Door test: take the door whose rect covers cells x 7-8, y 10-11 (T1's corridor door); place a Panther (with
ScriptedInput) at cell (8, 7) inside T1 and walk it down (`move = Vector2.DOWN`) for 40 frames -> `is_open`
and the Panther is below y = 10 * 64; walk it on down into the corridor and away for 60 frames, wait
`close_delay` + 20 frames -> closed. Free everything.

**Acceptance Phase 4:** run the generator twice (the second run gives an identical file:
`git diff --stat scenes/world/map.tscn` empty after the second run); **VERIFY**; by hand open
`scenes/world/map.tscn` in the editor: walls have faces, doors sit in the gaps.
Commit: `Map: generated long map from an ASCII layout, automatic doors, exits, diamond`.

---

### Phase 5: MatchState, LocalView, the match scene, camera and Tab

Goal: the main scene starts a local match. Both characters spawn, the camera follows the viewed one,
Tab switches the view.

**5.1 `scripts/autoload/match_state.gd`** (frozen after the foundation). Authoritative state. Every
change happens through the functions below. On a non-authority peer the `report_*` functions do nothing
(the authority sees the same overlap) and `request_*` functions emit `request_forwarded` instead.

```gdscript
extends Node
## Authoritative match state (diamond holder, active exit, catch, win/lose, timer, effects).
## One place, clear signals. Local mode: this peer is the authority. Network: NET-2 makes the host
## the authority, forwards requests (request_forwarded) and replicates snapshots.

signal match_registered(match_node: Node)
signal phase_changed(new_phase: int)                       # MatchTypes.Phase
signal diamond_holder_changed(holder_role: StringName)     # &"" = on the pedestal
signal active_exit_changed(exit_id: int)                   # -1 = none
signal match_ended(winner_role: StringName, reason: StringName)
signal effect_started(target_role: StringName, effect_id: StringName, duration: float, params: Dictionary)
signal effect_ended(target_role: StringName, effect_id: StringName)
## Authority only: a synced field changed (not emitted for the timer ticking). NET-2 sends a snapshot.
signal snapshot_changed
## Non-authority only: a request must go to the authority. NET-2 sends it and the host calls
## handle_forwarded_request(method, args).
signal request_forwarded(method: StringName, args: Array)

var is_authority: bool = true
var phase: int = MatchTypes.Phase.IDLE
var settings: Dictionary = {}
var time_left: float = 0.0
var countdown_left: float = 0.0
var match_time: float = 0.0        # s since PLAYING started; effect end times use it
var diamond_holder: StringName = &""
var active_exit_id: int = -1
var winner: StringName = &""
var end_reason: StringName = &""
var effects: Dictionary = {}       # role -> { effect_id: { "ends_at": float, "params": Dictionary } }

func register_match(match_node: Node) -> void      # stores it, emits match_registered
func get_match() -> Node
func setup(new_settings: Dictionary) -> void       # store settings (defaults below), reset state, phase IDLE
func reset() -> void                               # state back to defaults, keeps settings, phase IDLE
func start_countdown() -> void                     # authority: COUNTDOWN (PLAYING at once if countdown <= 0)
func is_playing() -> bool
func can_move(role: StringName) -> bool            # phase IDLE or PLAYING, and not rooted
func can_act(role: StringName) -> bool             # phase IDLE or PLAYING, and not silenced
func get_speed_multiplier(role: StringName) -> float   # carry multiplier (Panther holding) * product of speed_mult
func has_effect(role: StringName, effect_id: StringName) -> bool
func get_effect_time_left(role: StringName, effect_id: StringName) -> float
func get_effects(role: StringName) -> Dictionary
func get_effect_flag(role: StringName, flag: StringName) -> bool   # any active effect has params[flag] == true
func is_revealed(role: StringName) -> bool         # flag revealed
func is_invisible(role: StringName) -> bool        # flag invisible
func is_catchable(role: StringName) -> bool        # not flag uncatchable
func get_active_exit_for(role: StringName) -> int  # see below
func report_diamond_touched(role: StringName) -> void
func report_exit_touched(role: StringName, exit_id: int) -> void
func report_catch() -> void
func request_effect(target_role: StringName, effect_id: StringName, duration: float, params: Dictionary = {}) -> void
func request_end(winner_role: StringName, reason: StringName) -> void
func get_snapshot(for_role: StringName = &"") -> Dictionary
func apply_snapshot(snapshot: Dictionary) -> void
func handle_forwarded_request(method: StringName, args: Array) -> void
```

Settings keys and defaults (`setup()` fills missing keys): `"duration": 240.0`, `"countdown": 3.0`,
`"carry_speed_multiplier": 0.85`, `"exit_mode": MatchTypes.ExitMode.RANDOM`, `"fixed_exit_id": 0`,
`"exit_ids": [0]`, `"rng_seed": 0` (0 = randomize).

Rules (authority only, all inside MatchState):

- `start_countdown()`: `time_left = duration`, `countdown_left = countdown`, phase COUNTDOWN (or PLAYING).
- `_process(delta)` on **every** peer: COUNTDOWN: `countdown_left -= delta`; at <= 0 the authority sets
  PLAYING. PLAYING: `match_time += delta`, `time_left = maxf(time_left - delta, 0)`, expired effects are removed
  (`effect_ended`). Authority: `time_left == 0` -> end `(CLOUSEAU, REASON_TIME_UP)`. Non-authority peers only
  extrapolate; the next snapshot corrects them.
- `report_diamond_touched(PANTHER)`: PLAYING and holder empty -> holder = PANTHER (`diamond_holder_changed`);
  active exit = `fixed_exit_id` (FIXED) or a random id from `exit_ids` (RANDOM, `RandomNumberGenerator` seeded
  from `rng_seed`, or `randomize()` if 0) -> `active_exit_changed`.
- `report_exit_touched(PANTHER, id)`: PLAYING, holder == PANTHER, `id == active_exit_id` -> end `(PANTHER, REASON_ESCAPED)`.
- `report_catch()`: PLAYING and `is_catchable(PANTHER)` -> end `(CLOUSEAU, REASON_CAUGHT)`.
- `request_effect(...)`: non-authority -> `request_forwarded.emit(&"request_effect", [target_role, effect_id, duration, params])`.
  Authority, phase IDLE or PLAYING: store/refresh `{ends_at = match_time + duration, params}`, emit `effect_started`.
- `request_end(...)`: non-authority -> forward; authority -> end (if not ENDED).
- Ending: `winner`, `end_reason`, phase ENDED, `match_ended`. Every authority change emits `snapshot_changed`.
- `get_active_exit_for(role)`: FIXED mode -> `active_exit_id` for everyone (the fixed exit is no secret);
  RANDOM -> the real id for PANTHER or when phase is ENDED, `-1` for CLOUSEAU.
- `get_snapshot(for_role)`: all synced vars + settings as a Dictionary. If `for_role == CLOUSEAU`, RANDOM mode
  and not ENDED: `active_exit_id = -1` in the copy (the secret never reaches Clouseau's peer).
- `apply_snapshot(s)`: sets every field; emits each change signal whose value changed (phase, holder, exit,
  end, effects started/ended). Never emits `snapshot_changed`.
- `handle_forwarded_request(method, args)`: authority only; whitelist `request_effect`, `request_end`; `callv`.

**5.2 `scripts/autoload/local_view.gd`** (frozen):

```gdscript
extends Node
## Whose camera, fog and HUD this computer shows. Not synced: every peer has its own.

signal view_role_changed(role: StringName)

var view_role: StringName = Roles.PANTHER
## Local mode: Tab switches the view. NET-2 sets false on a network peer.
var allow_switch: bool = true

func set_view_role(role: StringName) -> void        # emits view_role_changed if it changed
func toggle_view() -> void                          # Roles.other(view_role)
func get_view_character() -> Character              # Character.find(get_tree(), view_role)
func get_opponent_role() -> StringName              # Roles.other(view_role)
func _unhandled_input(event: InputEvent) -> void    # allow_switch and event.is_action_pressed("switch_view") -> toggle_view()
```

**5.3 `scripts/match/match.gd`** (`class_name Match extends Node2D`) and `scenes/match/match.tscn`:

```
Match (Node2D, match.gd)    group "match"
├─ Map (instance scenes/world/map.tscn)
├─ Fog (Node2D)             placeholder in this phase; Phase 8 gives it fog_of_war.gd
├─ ViewCamera (Camera2D, game_camera.gd)   bounds_layer = Map/World/Walls
└─ Hud (instance scenes/ui/match_hud.tscn)  (Phase 6; add the node then)
```

```gdscript
signal character_spawned(character: Character)

@export_group("Rules")
## Match length (s). Clouseau wins when it runs out.
@export var match_duration: float = 240.0
## "3, 2, 1" before the match (s). 0 = start at once.
@export var countdown_time: float = 3.0
## Panther speed while carrying the diamond (x max speed).
@export var carry_speed_multiplier: float = 0.85
## Fixed: the only exit is the one in the Panther's spawn room. Random: one of all exits, picked when the diamond is taken.
@export_enum("Fixed (Panther spawn room)", "Random") var exit_mode: int = MatchTypes.ExitMode.RANDOM
## Exit id used in Fixed mode (exit 0 is in the Panther spawn room).
@export var fixed_exit_id: int = 0
## Random seed for the exit pick (0 = random every match).
@export var rng_seed: int = 0
@export_group("Local mode")
## Spawn both characters and start at once (one computer). Ignored while Net.is_networked().
@export var auto_start_local: bool = true
## Whose view the local match starts with.
@export_enum("panther", "clouseau") var start_view_role: String = "panther"
@export_group("Scenes")
@export var panther_scene: PackedScene = preload("res://scenes/characters/panther.tscn")
@export var clouseau_scene: PackedScene = preload("res://scenes/characters/clouseau.tscn")

var characters: Dictionary = {}   # role -> Character

func build_settings() -> Dictionary                         # the settings dictionary (exit_ids from the map)
func build_character(role: StringName, peer_id: int = 1) -> Character   # instance, name "Panther"/"Clouseau", peer_id, position = spawn; not added
func spawn_character(role: StringName, peer_id: int = 1) -> Character   # build + add to map Characters root
func get_character(role: StringName) -> Character
func get_map() -> Map
func start_match() -> void                                  # MatchState.start_countdown()
```

`_ready()`: add to group `match`; `MatchState.setup(build_settings())`; connect
`get_map().get_characters_root().child_entered_tree` -> if the child is a `Character`: store it in
`characters` and emit `character_spawned` (this also fires for nodes a MultiplayerSpawner adds later);
`MatchState.register_match(self)`. If `auto_start_local and not Net.is_networked()`: spawn both (peer 1),
`LocalView.allow_switch = true`, `LocalView.set_view_role(StringName(start_view_role))`, `start_match()`.
`_unhandled_input`: action `restart` and not networked -> `MatchState.reset()` and
`get_tree().reload_current_scene()`.

**5.4 Camera** (`scripts/world/game_camera.gd`): add `@export var follow_local_view: bool = true`. If set,
`target = LocalView.get_view_character()` on `LocalView.view_role_changed` and every `_process` while the
target is null (characters spawn after the camera's `_ready`). Keep smoothing (a Tab switch pans smoothly).
Zoom 1: the view shows 30x17 tiles.

**5.5** `Net.get_start_scene_path()` now returns `"res://scenes/match/match.tscn"`.

**5.6 Smoke test** `_test_match()`: instance `match.tscn` with `countdown_time = 0.0`, add it, wait 5 frames:
both characters exist under the map's Characters root, Panther at the Panther spawn, `MatchState.phase == PLAYING`,
`LocalView.view_role == panther`, the camera target is the Panther. `LocalView.toggle_view()` -> camera target
is Clouseau. Both remain locally controlled. `MatchState.time_left` decreases. Free the match;
`MatchState.reset()`; `LocalView.set_view_role(Roles.PANTHER)`.

**Acceptance Phase 5:** **VERIFY** (the main run now runs the match for 10 s); by hand:
`godot` -> WASD moves the Panther, arrows move Clouseau, Tab switches the camera, R restarts.
Commit: `Match: MatchState, LocalView, match scene with local spawning, camera and Tab view switch`.

---

### Phase 6: objectives, catch, timer, win/lose and the HUD

**6.1** Add the MatchState logic to `Diamond` and `ExitZone` (4.2, 4.3).

**6.2 Catch:** `clouseau.tscn` gets

```
CatchArea (Area2D)   collision_layer = 0, collision_mask = 2 (panther), monitorable = false
└─ CollisionShape2D  CircleShape2D radius 36 (0.56 tile), position (0, -12)
```

`clouseau.gd`: `@export var catch_radius: float = 36.0` (applied to a `.new()` shape in `_ready`); every
physics frame, if `MatchState.phase == PLAYING` and a `panther` body overlaps -> `MatchState.report_catch()`.

**6.3 Carry icon:** `panther.tscn` gets `CarryIcon` (Node2D, `scripts/characters/carry_icon.gd`, position (0, -112)):
draws a small diamond (20x18) with outline; `visible = MatchState.diamond_holder == Roles.PANTHER`
(update on `diamond_holder_changed`). It is a child of the Panther, so the fog hides it with him.

**6.4 HUD** `scenes/ui/match_hud.tscn` (`scripts/ui/match_hud.gd`):

```
MatchHud (CanvasLayer, layer = 10)
└─ Root (Control, full rect, mouse_filter = ignore)
   ├─ TimerLabel (Label)      top center, font size 56, "4:00"; red under 30 s
   ├─ StatusLabel (Label)     under the timer, font 32: active effects on the viewed role ("REVEALED")
   ├─ ViewLabel (Label)       top left, font 32: "PINK PANTHER  [Tab: switch]" (hint only if LocalView.allow_switch)
   ├─ DiamondLabel (Label)    top right, font 32: "Diamond: in the vault" / "DIAMOND STOLEN!"
   ├─ CenterLabel (Label)     center, font 96: "3" "2" "1" "GO!" (GO for 0.8 s), and the end text
   ├─ HintLabel (Label)       under CenterLabel, font 32: "R: play again" (local mode, after the end)
   ├─ ExitPointer (Control)   full rect, draws an arrow at the screen edge (6.5)
   └─ AbilityBar (HBoxContainer)  bottom center (Phase 7 fills it)
```

End texts: escaped -> "THE PINK PANTHER ESCAPED WITH THE DIAMOND!"; caught -> "CLOUSEAU CAUGHT THE PANTHER!";
time_up -> "TIME UP: CLOUSEAU WINS!"; disconnect -> "THE OTHER PLAYER LEFT". Both views see the diamond status.

**6.5 Exit pointer:** only if the viewed role is the Panther and `MatchState.get_active_exit_for(PANTHER) >= 0`
and the exit's center is off screen: a 40 px green triangle at the screen edge pointing at it
(convert with `get_viewport().get_canvas_transform()`).

**6.6 Smoke test** `_test_objectives()` (each case uses a fresh match with `countdown_time = 0`):

1. FIXED mode: teleport the Panther onto the diamond (set `global_position`), wait 3 frames -> holder PANTHER,
   `active_exit_id == 0`, speed multiplier 0.85 for the Panther. Teleport onto exit 1 -> no end.
   Onto exit 0 -> phase ENDED, winner PANTHER, reason escaped.
2. RANDOM mode with `rng_seed = 7`: take the diamond -> `active_exit_id` in `[0, 1, 2, 3]`;
   `get_active_exit_for(CLOUSEAU) == -1`; `get_active_exit_for(PANTHER) == active_exit_id`.
3. Catch: teleport Clouseau onto the Panther -> winner CLOUSEAU, reason caught. Characters cannot move after the end.
4. Timer: `match_duration = 0.5` -> after 50 frames winner CLOUSEAU, reason time_up.

**Acceptance Phase 6:** **VERIFY**; play one local match by hand in each exit mode (set `exit_mode` on the
Match node in the editor). Commit: `Match rules: diamond, exits (fixed/random), catch, timer, HUD`.

---

### Phase 7: ability slots, two placeholder abilities, cooldown HUD

**7.1 `scripts/abilities/ability.gd`** (frozen API):

```gdscript
class_name Ability
extends Node2D
## One ability in a slot. Runs on the peer that controls the character (the owner).
## Override _activate(), and optionally can_activate(), _on_remote_activated(), get_hud_text().
## A Node2D so it can draw effects at the character's feet.

signal activated

@export var ability_id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
## Seconds before it can be used again.
@export var cooldown: float = 3.0
## Slot color in the HUD (placeholder icon).
@export var hud_color: Color = Color.WHITE
## Optional HUD icon (64x64).
@export var icon: Texture2D

var character: Character
var slot: int = -1

func setup(owner_character: Character, slot_index: int) -> void   # called by AbilitySlots
func is_ready() -> bool                    # cooldown over
func get_cooldown_left() -> float
func get_cooldown_ratio() -> float         # 1 = just used, 0 = ready
func try_activate() -> bool                # is_ready() and can_activate() -> start cooldown, _activate(), emit activated
func can_activate() -> bool                # virtual, default true
func _activate() -> void                   # virtual: the effect (owner peer)
func _on_remote_activated() -> void        # virtual: visuals only, on the other peers (NET-2 calls via AbilitySlots.play_remote)
func get_hud_text() -> String              # virtual, default "" (extra line under the slot)
func spawn_world_object(scene_path: String, world_position: Vector2, data: Dictionary = {}) -> Node2D
	# instance scene_path under Map.get_ability_objects_root(), call setup(data) if it has it,
	# and emit character.get_abilities().world_object_spawned(slot, scene_path, world_position, data)
```

The cooldown ticks in `_physics_process`.

**7.2 `scripts/abilities/ability_slots.gd`** (frozen API):

```gdscript
class_name AbilitySlots
extends Node2D
## The 3 ability slots of a character (child "Abilities" of the character).

const SLOT_COUNT: int = 3

## Owner peer: an ability started. NET-2 sends it to the other peers, which call play_remote(slot).
signal ability_activated(slot: int, ability_id: StringName)
## Owner peer: a press failed (cooldown, can_activate false, empty slot). For HUD flash / SFX.
signal ability_failed(slot: int)
## Owner peer: an ability made a world object. NET-2 sends it; other peers call spawn_world_object_remote().
signal world_object_spawned(slot: int, scene_path: String, world_position: Vector2, data: Dictionary)

@export var loadout: AbilityLoadout

func get_character() -> Character
func get_ability(slot: int) -> Ability                 # null for an empty slot
func try_activate(slot: int) -> bool                   # called by Character.execute_ability
func play_remote(slot: int) -> void                    # ability._on_remote_activated()
func spawn_world_object_remote(scene_path: String, world_position: Vector2, data: Dictionary) -> Node2D
func get_cooldown_left(slot: int) -> float
func get_cooldown_ratio(slot: int) -> float
```

`_ready()`: instance `loadout.slots[i]` (a PackedScene whose root is an `Ability`) as children, `setup(character, i)`.

**7.3 `scripts/abilities/ability_loadout.gd`**: `class_name AbilityLoadout extends Resource` with
`@export var slots: Array[PackedScene] = [null, null, null]`.
Files: `scenes/abilities/panther/panther_loadout.tres` (slot 0 = `dash.tscn`, others empty) and
`scenes/abilities/clouseau/clouseau_loadout.tres` (slot 0 = `reveal.tscn`). Both character scenes get a child
`Abilities` (Node2D, `ability_slots.gd`) with their loadout.

**7.4 Placeholders:**

- `scripts/abilities/panther/dash_ability.gd` (`class_name DashAbility extends Ability`), scene
  `scenes/abilities/panther/dash.tscn`: `ability_id = &"dash"`, `display_name = "Dash"`, `cooldown = 3.0`,
  `hud_color = Color("ff6fb5")`. Exports `start_speed: float = 840.0`, `end_speed: float = 320.0`,
  `duration: float = 0.32` (covers about 3.3 tiles), `slide_chance: float = 0.5`.
  `can_activate()`: not `character.is_forced_moving()`. `_activate()`: direction = `character.get_move_input()`
  normalized or `character.facing`; `character.start_forced_move(dir * start_speed, dir * end_speed, duration,
  &"slide" if randf() < slide_chance else &"roll")`. Proves self-effects and wires the roll and slide animations.
- `scripts/abilities/clouseau/reveal_ability.gd` (`class_name RevealAbility extends Ability`), scene
  `scenes/abilities/clouseau/reveal.tscn`: `ability_id = &"reveal"`, `display_name = "Magnifier"`,
  `cooldown = 12.0`, `hud_color = Color("e8d27a")`, `@export var reveal_time: float = 2.0`.
  `_activate()`: `MatchState.request_effect(Roles.PANTHER, &"revealed", reveal_time, {MatchTypes.PARAM_REVEALED: true})`,
  `character.get_visual().call("flash")`, and draw an expanding ring (radius 0 -> 512 over 0.4 s) at the feet.
  Proves the "affect the other player through MatchState" path.

**7.5 HUD slots:** `scenes/ui/ability_slot_view.tscn` (Control 112x112, `ability_slot_view.gd`): draws a dark box,
the ability color (or icon), a dark overlay from the top proportional to the cooldown ratio, the seconds left,
the key label (from the viewed character's input `get_slot_key_label(slot)`) in the corner, `display_name`
under the box and `get_hud_text()`. Empty slot: a dim box with "-". Flash red on `ability_failed`.
`match_hud.gd` builds 3 of them in `AbilityBar` for `LocalView.get_view_character()` and rebuilds on
`view_role_changed` (local mode shows 1/2/3 for the Panther and , . / for Clouseau).

**7.6 Smoke test** `_test_abilities()`: fresh match, countdown 0, ScriptedInput on both.
Panther `press(0)` -> it moves >= 150 px within 25 frames and `anim` was `roll` or `slide`; second press at once ->
returns false via `request_ability(0)` (cooldown) and `get_cooldown_ratio(0) > 0.5`. After 3.1 s it works again.
Empty slot 1 -> `request_ability(1) == false`. Clouseau `request_ability(0)` -> `MatchState.has_effect(PANTHER, &"revealed")`
and `is_revealed(PANTHER)`; after 2.1 s not revealed. `MatchState.request_effect(CLOUSEAU, &"slow", 1.0, {"speed_mult": 0.5})`
-> Clouseau's top speed halves. `{"rooted": true}` -> Clouseau cannot move. `{"silenced": true}` on Clouseau ->
`request_ability(0)` false.

**Acceptance Phase 7:** **VERIFY**; by hand: 1 dashes the Panther (roll or slide animation), comma reveals
the Panther, the HUD shows the cooldowns for the viewed character, Tab switches the bar.
Commit: `Abilities: 3 slots, loadouts, Dash and Magnifier placeholders, cooldown HUD`.

---

### Phase 8: fog of war and opponent visibility

**8.1 `scripts/vision/vision.gd`** (`class_name Vision extends RefCounted`, static helpers):

```gdscript
const WORLD_MASK: int = 1
## Target points checked for line of sight: feet and body center (px above the feet).
const TARGET_OFFSETS: Array[Vector2] = [Vector2.ZERO, Vector2(0, -40)]

static func has_line_of_sight(space: PhysicsDirectSpaceState2D, from: Vector2, to: Vector2) -> bool
	# intersect_ray(PhysicsRayQueryParameters2D.create(from, to, WORLD_MASK)) is empty
static func can_see(viewer: Character, target: Character) -> bool
	# 1. MatchState.phase == ENDED -> true
	# 2. MatchState.is_revealed(target.role) -> true
	# 3. MatchState.is_invisible(target.role) -> false
	# 4. distance > viewer.get_vision_radius() -> false
	# 5. line of sight from viewer feet + (0, -8) to any target point -> true, else false
```

Walls and closed doors are on layer 1, so both block sight. Sight is a **360 degree circle**, not a cone.

**8.2 `scripts/vision/fog_of_war.gd`** (`class_name FogOfWar extends Node2D`) on `Match/Fog`, `z_index = 100`:

```
Fog (Node2D, fog_of_war.gd)
└─ Mask (Polygon2D)   invert_enabled = true, invert_border = 2400, color = fog_color
```

Exports: `fog_color: Color = Color(0.03, 0.0, 0.06, 0.9)` (the map stays faintly readable outside sight);
`ray_count: int = 240`; `wall_reveal_px: float = 56.0` (a ray that hits a wall goes on this far so the wall's
face shows); `enabled: bool = true`; `reveal_all_when_ended: bool = true`.

Every physics frame:

- viewer = `LocalView.get_view_character()`. None -> `Mask.polygon` = a tiny triangle far away (all dark).
- Disabled (export false, or `-- nofog` in `OS.get_cmdline_user_args()`), or ENDED with `reveal_all_when_ended`
  -> `Mask.visible = false`; else visible.
- Visibility polygon: from the viewer's feet, `ray_count` rays evenly around the circle with length
  `viewer.get_vision_radius()`, mask 1. Hit -> point = hit + dir * `wall_reveal_px` (capped at the radius);
  no hit -> the circle point. `Mask.polygon` = the points (global coords; Fog is at the origin).
- Opponent visibility: for every node in group `characters`: the viewer -> `visible = true`; others ->
  `visible = Vision.can_see(viewer, other)`.

**8.3 Exits and the diamond** are part of the map and stay under the fog (dark but readable). Only characters
are hidden completely.

**8.4 Smoke test** `_test_fog()`: fresh match, countdown 0. At the start the Panther (top room) cannot see
Clouseau (bottom room, walls between) -> `Clouseau.visible == false` while viewing the Panther. Teleport
Clouseau 3 tiles right of the Panther in the same room -> visible. Clouseau reveal -> while viewing Clouseau,
the Panther (far away) is visible; after 2.1 s not. `Mask.polygon.size() == ray_count`. Toggle view -> the
Panther itself is always visible to its own view. Phase ENDED -> both visible.

**Acceptance Phase 8:** **VERIFY**; by hand: the opponent disappears behind walls and closed doors, and appears in
sight; Tab shows the other player's fog. Optional performance check: the main run shows no frame drops
(240 rays per frame). Commit: `Vision: fog of war per viewed character, opponent visible only in sight`.

---

### Phase 9: network hooks test, docs, cleanup

**9.1 Smoke test** `_test_network_hooks()` (no networking, only the hooks):

- `var snap := MatchState.get_snapshot(Roles.CLOUSEAU)` in RANDOM mode after the diamond is taken ->
  `snap.active_exit_id == -1`; for PANTHER the real id.
- Set `MatchState.is_authority = false`; `request_effect(...)` emits `request_forwarded` with
  `&"request_effect"` and stores nothing; `report_catch()` does nothing; `apply_snapshot(snapshot_from_authority)`
  sets the holder and emits `diamond_holder_changed`. Set `is_authority = true` again.
- `handle_forwarded_request(&"request_effect", [...])` on the authority applies the effect;
  `handle_forwarded_request(&"reset", [])` is ignored (whitelist).
- `character.set_input(CharacterInput.new())` -> the character no longer moves on keys; `input_changed` emitted.
- `ability_router`: set it to a Callable that records the call and returns true -> `request_ability(0)` calls it
  and does not activate the ability; clear it again.
- `Match.character_spawned` fired twice at match start.
- `AbilitySlots.ability_activated` fires with `(0, &"dash")` on a dash; `play_remote(0)` runs without an error and
  does not start the cooldown or move the character.
- `spawn_world_object("res://scenes/world/diamond.tscn", Vector2(512, 512))` (any scene works for the test) adds a
  node under `Map.get_ability_objects_root()` and emits `world_object_spawned`; free the node.

**9.2 Rewrite `CLAUDE.md`** with the content of section 5 (copy it, then fix any detail that changed while you
implemented: the code is the truth, the docs must match it).

**9.3** Update `archive/README.md` if paths changed. Delete `scenes/characters/character_test.tscn` only if it is
broken (keep it otherwise: it is the quick movement test). Remove `docs/MULTIPLAYER_PLAN_NOTES.md` if empty.

**Acceptance Phase 9 (= foundation done):**

- **VERIFY** (normal and strict) and the anim preview autotest pass.
- `godot --headless --script res://tools/build_map.gd` leaves `scenes/world/map.tscn` unchanged.
- `grep -rn "TODO" scripts | grep -v "TODO(NET-1\|TODO(NET-2\|TODO(ABIL-P\|TODO(ABIL-C\|TODO(LEAD"` prints nothing.
- By hand, one full local match per exit mode: win by escape, win by catch, win by time up.
- Commit: `Docs: CLAUDE.md for the multiplayer foundation`. Then tell the lead: ready to merge to main
  (do **not** merge to main yourself).

---

## 4. Map spec

`tools/map_layout.txt` (exact content, 27 rows x 116 columns; 1 character = 1 tile = 64 px; the map is
7424 x 1728 px). Legend:

| Char | Meaning |
|---|---|
| `#` | wall (horizontal walls 2 rows thick: dark top + light face; vertical walls 1 column) |
| `.` | floor |
| `D` | door gap (floor + a `Door`; each rectangle of `D` = one door: 2x2 in horizontal walls, 1x2 in vertical walls) |
| `P` | Panther spawn (room T1, top left) |
| `C` | Clouseau spawn (room B1, directly opposite across the corridor) |
| `0`-`3` | exit candidates (2x2 each). Exit **0** is in the Panther spawn room = the FIXED-mode exit |
| `$` | the diamond (vault, far right) |

```
####################################################################################################################
####################################################################################################################
#..............#..............#.............#.............#.............#..............#.............#.............#
#.00...........#..............#.............#.......22....#.............#..............#.............#.............#
#.00...........#..............#.............#.......22....#.............#....##...##...#.............#.............#
#..............D..............#....#####....D.............#.............D....##...##...#.............D.............#
#.......P......D..............#....#####....D.............#.............D..............#.............D...##...##...#
#..............#..............#.............#.............#.............#..............#.............#...##...##...#
#..............#..............#.............#.............#.............#..............#.............#.............#
#..............#..............#.............#.............#.............#..............#.............#.............#
#######DD############DD#############DD###########DD#############DD############DD#############DD#######.............#
#######DD############DD#############DD###########DD#############DD############DD#############DD#######.............#
#....................................................................................................#.............#
#............................##..........................##..........................##..............D......$......#
#............................##..........................##..........................##..............D.............#
#....................................................................................................#.............#
#######DD###########DD###########DD############DD#############DD############DD#############DD#########.............#
#######DD###########DD###########DD############DD#############DD############DD#############DD#########.............#
#..............#...........#.............#..............#.............#.............#................#.............#
#..............#...........#.............#..............#.............#.............#................#...##...##...#
#..............#...........#.............#..............#.............#...######....#................#...##...##...#
#.......C......#...........D.............#....######....D.............#...######....D................D.............#
#..............#...........D.............#....######....D.............#.............D................D.............#
#..............#..11.......#.............#..............#.............#.........33..#................#.............#
#..............#..11.......#.............#..............#.............#.........33..#................#.............#
#..............#...........#.............#..............#.............#.............#................#.............#
####################################################################################################################
```

Layout notes (columns `x`, rows `y`, both from 0):

- Rows 0-1 top wall; rows 2-9 the **top rooms** T1..T7; rows 10-11 wall with 2x2 doors to the corridor;
  rows 12-15 the **corridor** (x 1-100) with three 2x2 pillars (x 29, 57, 85) for cover; rows 16-17 wall with
  doors; rows 18-25 the **bottom rooms** B1..B7; row 26 bottom wall.
- Top rooms (x): T1 1-14, T2 16-29, T3 31-43, T4 45-57, T5 59-71, T6 73-86, T7 88-100.
  Bottom rooms (x): B1 1-14, B2 16-26, B3 28-40, B4 42-55, B5 57-69, B6 71-83, B7 85-100. The offset walls
  make the rooms above and below different.
- Side doors between neighbour rooms: top x 15, 44, 72 (rows 5-6), bottom x 27, 56, 84 (rows 21-22), so a
  player can leave the corridor.
- **Vault** x 102-114, rows 2-25, behind the wall x 101, with three doors: from T7 (rows 5-6), from the
  corridor (rows 13-14) and from B7 (rows 21-22). Four 2x2 pillars. Diamond at (108, 13).
- **Spawns:** Panther (8, 6) in T1; Clouseau (8, 21) in B1. Their corridor doors (x 7-8) face each other.
- **Exits:** 0 in T1 (x 2-3, y 3-4), 1 in B2 (x 18-19, y 23-24), 2 in T4 (x 52-53, y 3-4), 3 in B6 (x 80-81, y 23-24).
- Doors: 7 + 7 corridor doors, 3 + 3 side doors, 3 vault doors = **23 doors**.
- Running speed 5.9 tiles/s: straight run from the spawn to the vault about 17 s; the default match is 240 s.

How it becomes a TileMapLayer: `tools/build_map.gd` (Phase 4.5) paints `#` as wall tiles on `Walls` and
every other non-space cell as floor on `Floor`, calls `WallsLayer.retile()` (faces where floor is below,
tops elsewhere, floor shadows under walls) and places the door, exit, spawn and diamond nodes from the
markers. To change the map: edit `tools/map_layout.txt` (keep every row the same length, keep `D` groups
rectangular, keep horizontal walls 2 rows thick), run the generator, run VERIFY, commit the text file and the
generated `map.tscn` together. Only the LEAD edits the layout (the generated scene cannot be merged).

---

## 5. New CLAUDE.md content

Write this as the new `CLAUDE.md` in Phase 9 (replace the whole file). Fix details that changed during the
implementation.

````markdown
# Pink Heist MP: notes for every Claude Code instance and human on the team

45-hour game jam. Theme: remake / rework of an old classic. Read this whole file before you change anything.

## The game

1v1 over LAN / Wi-Fi, top-down with Enter the Gungeon's 3/4 look. One player is the **Pink Panther**
(thief), the other **Inspector Clouseau**, each on their own computer. For testing, both play on one
computer.

- **Map:** one long horizontal level (`tools/map_layout.txt`): a corridor with rooms above and below,
  doors that open by themselves, the **vault with the diamond at the far right**. Both spawn at the left end:
  the Panther in the top-left room, Clouseau in the room directly opposite.
- **Panther wins** by taking the diamond (walk onto it) and reaching the **active exit**. He is slower while
  carrying it (`carry_speed_multiplier`, 0.85).
- **Clouseau wins** by touching the Panther, or when the match timer (`match_duration`, 240 s) runs out.
- **Exits:** `exit_mode` on the Match node. **Random** (default): 4 exit candidates; when the diamond is taken
  one becomes active at random and only the Panther sees which one (Clouseau sees 4 identical hatches).
  **Fixed:** the only exit is exit 0 in the Panther's spawn room, visible to both.
- **Fog of war:** each player sees only what is in line of sight around their own character (8 tiles, walls
  and closed doors block it). The opponent is drawn only when the viewing player can see him.
- **3 ability slots** per character (keys 1/2/3). Placeholders now: Panther **Dash** (slot 1),
  Clouseau **Magnifier** (slot 1, reveals the Panther through walls for 2 s). Real abilities: ABIL-P / ABIL-C.

## Tech

- **Godot 4.7.2 stable, standard build (not .NET)**, GDScript only, 2D. The command is `godot`.
- Renderer **GL Compatibility**. Internal resolution 1920x1080, stretch `canvas_items`, aspect `keep`,
  nearest filter, 2D transform snapping, default window 1440x810. The view shows 30 x 17 tiles.
- **1 tile = 64 px.** Write sizes in tiles in comments and export docs.
- Art: Panther and Clouseau are sprites (`assets/player_64/`, `assets/inspector_64/`, 64x64 frames, 8 directions,
  shown at `sprite_scale` 1.4). Everything else is placeholder `_draw()` art in flat colors with an outline.
  Walls: two shades, dark top and lighter brick face. `art_source/` and `archive/` are ignored by Godot (`.gdignore`).
- **Y-sorting:** everything that stands in the world is under `Map/World` (y-sorted). The origin of every
  character and standing prop is at its **feet / base**. Flat floor things go under `Map/FloorDecals`.

### Run and verify (before every merge to main)

```bash
godot --headless --import                    # after adding or changing assets
godot --headless --quit-after 600            # main scene ~10 s: must print NO errors
godot --headless res://tests/smoke_test.tscn # must end with "SMOKE TEST: PASS"
godot --headless --fixed-fps 60 res://scenes/characters/anim_preview.tscn -- autotest   # ANIM PREVIEW: PASS
```

Strict mode: `cp tools/strict_warnings.cfg override.cfg`, run the main run and the smoke test, delete
`override.cfg` (git-ignored). `godot --check-only` reports false "Identifier not found" errors for autoloads.
Debug: `godot -- nofog` turns the fog off.

### Controls (local mode, one computer)

| | Panther | Clouseau |
|---|---|---|
| Move | WASD | Arrow keys |
| Abilities 1 / 2 / 3 | 1 / 2 / 3 | `,` `.` `/` (or Numpad 1 2 3) |

Tab switches whose view (camera, fog, HUD) is shown; both stay controllable. R restarts.
Over the network each player uses WASD + 1/2/3 (input action set `any`) and sees only their own view.

## Architecture

- `scenes/main.tscn` boots and opens `Net.get_start_scene_path()` (the match now; NET-1's menu later).
- `scenes/match/match.tscn` (`Match`): `Map` (generated), `Fog`, `ViewCamera`, `Hud`. Characters are spawned
  into `Map/World/Characters` with the names `Panther` and `Clouseau`.
- **Rule of authority:** match state changes only in `MatchState` on the authority (the host; locally this
  computer). **Overlaps (diamond, exit, catch) are judged only by the authority**: everyone calls
  `MatchState.report_*()`, non-authority peers ignore it. **Deliberate actions** (abilities that affect the other
  player) call `MatchState.request_*()`, which non-authority peers forward (`request_forwarded`).
- **Movement is owner-authoritative:** each peer simulates its own character (`is_locally_controlled()`)
  and NET-2 syncs `position`, `facing`, `move_speed`, `anim`, `anim_phase` to the other peer.
- Doors are local on every peer (they follow the synced positions).

## Autoloads

### `MatchState` (`scripts/autoload/match_state.gd`, FROZEN)

Authoritative state: `phase` (`MatchTypes.Phase`: IDLE, COUNTDOWN, PLAYING, ENDED), `time_left`,
`countdown_left`, `match_time`, `diamond_holder` (`&""` or `&"panther"`), `active_exit_id` (-1 = none),
`winner`, `end_reason` (`MatchTypes.REASON_*`), `effects`, `settings`, `is_authority`.

| Signal | Meaning |
|---|---|
| `match_registered(match_node)` | a Match scene is ready |
| `phase_changed(new_phase)` | IDLE / COUNTDOWN / PLAYING / ENDED |
| `diamond_holder_changed(holder_role)` | the diamond was taken |
| `active_exit_changed(exit_id)` | an exit became active (read it with `get_active_exit_for(role)`!) |
| `match_ended(winner_role, reason)` | `caught`, `time_up`, `escaped`, `disconnect` |
| `effect_started(target_role, effect_id, duration, params)` / `effect_ended(target_role, effect_id)` | ability effects |
| `snapshot_changed` | authority: a synced field changed (NET-2 sends a snapshot) |
| `request_forwarded(method, args)` | non-authority: send this request to the host (NET-2) |

Queries: `can_move(role)`, `can_act(role)`, `get_speed_multiplier(role)`, `has_effect`, `get_effect_time_left`,
`get_effects`, `get_effect_flag`, `is_revealed`, `is_invisible`, `is_catchable`, `get_active_exit_for(role)`.
Reports (authority judges): `report_diamond_touched(role)`, `report_exit_touched(role, exit_id)`, `report_catch()`.
Requests (forwarded): `request_effect(target_role, effect_id, duration, params)`, `request_end(winner_role, reason)`.
Network hooks: `get_snapshot(for_role)` (hides the random exit from Clouseau), `apply_snapshot(snapshot)`,
`handle_forwarded_request(method, args)` (whitelist). Setup: `setup(settings)`, `reset()`, `start_countdown()`.

**Effects** are how one player affects the other. Params understood by the foundation
(`MatchTypes.PARAM_*`): `speed_mult` (float), `rooted`, `silenced`, `revealed`, `invisible`, `uncatchable` (bool).
Any `effect_id` is fine; re-requesting the same id refreshes its time.

### `LocalView` (`scripts/autoload/local_view.gd`, FROZEN)

`view_role`, `allow_switch`, signal `view_role_changed(role)`, `set_view_role()`, `toggle_view()` (Tab),
`get_view_character()`, `get_opponent_role()`. Camera, fog, HUD and exit visibility follow it. Not synced.

### `Net` (`scripts/autoload/net.gd`, owner NET-1) and `NetSync` (`scripts/autoload/net_sync.gd`, owner NET-2)

`Net`: `is_networked()`, `get_start_scene_path()`, `get_local_role()` (+ NET-1's additions).
`NetSync`: NET-2's sync code (RPCs live on autoloads so their node paths match on every peer).

## Contracts

### Characters (`scenes/characters/`, `scripts/characters/`, FROZEN)

`Character` (CharacterBody2D, origin at the feet, groups `characters` + its role). Children: `Shadow`,
`Visual`, `CollisionShape2D`, `Controls` (a `CharacterInput`), `Abilities` (`AbilitySlots`); Panther also
`CarryIcon`; Clouseau also `CatchArea`.

- Fields synced later: `position`, `facing`, `move_speed`, `anim`, `anim_phase`. `peer_id` (set before
  `add_child`; `_enter_tree` sets the multiplayer authority). `role`.
- `is_locally_controlled()`, `set_input(input)`, `get_move_input()`, **`request_ability(slot)` (the only way
  to use an ability)**, `execute_ability(slot)`, `ability_router` (Callable), `get_abilities()`,
  `get_vision_radius()`, `start_forced_move(from, to, duration, anim)`, `is_forced_moving()`,
  `add_speed_modifier(id, mult, duration)`, `play_action_anim(anim, duration)`, `get_visual()`,
  `Character.find(tree, role)`.
- Input: `CharacterInput` (base, no input), `LocalKeyboardInput` (`action_set` p1 / p2 / any),
  `ScriptedInput` (tests, bots). API: `get_move_vector()`, `get_slot_key_label(slot)`, signal `ability_pressed(slot)`.
- Visuals: `PantherVisual` / `ClouseauVisual`: `look_dir`, `move_speed`, `anim` (`&""`, `&"roll"`, `&"slide"`),
  `anim_phase`, `flash()`, `get_current_texture()`.

### Abilities (`scripts/abilities/ability.gd`, `ability_slots.gd`, `ability_loadout.gd`: FROZEN)

- An ability = a scene whose root is a script extending `Ability` (Node2D). Exports: `ability_id`,
  `display_name`, `description`, `cooldown`, `hud_color`, `icon`. Override `_activate()`, optional
  `can_activate()`, `_on_remote_activated()`, `get_hud_text()`. `character` and `slot` are set for you.
- Slots come from a loadout resource: `scenes/abilities/panther/panther_loadout.tres`,
  `scenes/abilities/clouseau/clouseau_loadout.tres` (3 PackedScenes, null = empty).
- Self effects: use the Character API. Effects on the other player: **only** `MatchState.request_effect()`.
  World objects (puddles, traps, decoys): `spawn_world_object(scene_path, position, data)`; the object's script
  has `setup(data)`, frees itself after a lifetime in `data`, and applies effects **only if
  `MatchState.is_authority`** (the authority judges overlaps).
- AbilitySlots signals for NET-2 / HUD / SFX: `ability_activated(slot, ability_id)`, `ability_failed(slot)`,
  `world_object_spawned(slot, scene_path, world_position, data)`; remote side: `play_remote(slot)`,
  `spawn_world_object_remote(...)`.

### Collision layers

| # | Name | Bit | Who |
|---|---|---|---|
| 1 | `world` | 1 | wall tiles, closed doors (also blocks sight) |
| 2 | `panther` | 2 | Panther body |
| 3 | `clouseau` | 4 | Clouseau body |
| 4 | `triggers` | 8 | diamond, exits (mask panther) |
| 5 | `ability_objects` | 16 | objects made by abilities |

Panther and Clouseau do not collide with each other; catching is Clouseau's `CatchArea` (mask 2).
Door sensors mask 6. Layers 6-10 are free: ask the LEAD (Pending additions) before using one.

### Map (`tools/map_layout.txt` -> `tools/build_map.gd` -> `scenes/world/map.tscn`)

The map scene is generated; never edit it by hand. `Map` API: `get_spawn_position(role)`, `get_exits()`,
`get_exit(id)`, `get_exit_ids()`, `get_diamond()`, `get_characters_root()`, `get_ability_objects_root()`,
`get_walls()`, `get_doors()`. Layout legend: `#` wall, `.` floor, `D` door, `P`/`C` spawns, `0`-`9` exits, `$` diamond.

## Folder structure and ownership

All names lowercase snake_case. **Only the owner edits these files.**

| Area | Owns |
|---|---|
| **LEAD** | `project.godot`, `CLAUDE.md`, `docs/`, `scenes/main.tscn`, `scripts/main.gd`, `scripts/autoload/match_state.gd`, `scripts/autoload/local_view.gd`, `scenes/characters/`, `scripts/characters/`, `scripts/abilities/ability*.gd`, `scenes/match/`, `scripts/match/`, `scenes/world/`, `scripts/world/`, `tools/` (map, project setup, tileset), `assets/world/`, `tests/smoke_test.*` |
| **NET-1** connection | `scripts/autoload/net.gd`, `scripts/net/session/`, `scenes/net/`, `scenes/ui/`, `scripts/ui/` (menus, lobby, HUD, end screen), `tests/net1/` |
| **NET-2** sync | `scripts/autoload/net_sync.gd`, `scripts/net/sync/`, `scenes/net/sync/`, `scripts/vision/` (fog, visibility), `tests/net2/` |
| **ABIL-P** Panther abilities | `scripts/abilities/panther/`, `scenes/abilities/panther/` (incl. `panther_loadout.tres`), `assets/abilities/panther/`, `tests/abil_p/` |
| **ABIL-C** Clouseau abilities | `scripts/abilities/clouseau/`, `scenes/abilities/clouseau/` (incl. `clouseau_loadout.tres`), `assets/abilities/clouseau/`, `tests/abil_c/` |

**FROZEN** (nobody changes them in a parallel branch; the LEAD adds requests from the list below in one
small branch): `scripts/autoload/match_state.gd`, `scripts/autoload/local_view.gd`, `scripts/match/match_types.gd`,
`scripts/characters/*`, `scripts/abilities/ability.gd`, `ability_slots.gd`, `ability_loadout.gd`,
`scenes/characters/*.tscn`, `scenes/match/match.tscn`, `project.godot`.
Shared helpers `scripts/world/draw_util.gd` and `drop_shadow.gd`: only add functions.

Never rename or remove a signal, function or field in a frozen file, and never change arguments. Add next to it.
`archive/` is read-only reference: copy ideas out of it, never load from it.

## Conventions

- Static typing everywhere, tabs, `@export` tuning values with a `##` doc comment (sizes in tiles).
- `class_name` PascalCase; autoload scripts have no `class_name`. Node names PascalCase.
- Commit the `.uid` and `.import` files Godot makes. LF line endings.
- Mark open work `# TODO(LEAD|NET-1|NET-2|ABIL-P|ABIL-C): ...`.

## Git rules

- Short-lived branches per area (`net1/lobby`, `net2/sync`, `abil-p/blend`, `abil-c/trap`). Merge to main often
  (pull/rebase main first). **main must always pass the verify commands.**
- Only one person edits `project.godot` (the LEAD).
- Never edit another area's files. If you need something from a frozen file, add a line to
  "Pending additions" below and work around it until the LEAD adds it.

## Decisions

- Doors open for anyone within 1 tile and close 1 s after the last one leaves; closed doors block sight.
- Sight is a 360 degree circle (8 tiles), not a cone. Fog leaves the map faintly readable.
- Both players see "DIAMOND STOLEN" when it is taken; only the active exit is secret (Random mode).
- Panther 380 px/s, Clouseau 360 px/s, carrying 0.85x. Match 240 s, countdown 3 s.
- Movement is owner-authoritative; match state is host-authoritative.
- "Pink Heist MP" is a placeholder name.

## Pending additions

Requests for frozen files (one line each: what, why, who uses it). The LEAD adds them and clears the list.

- (none yet)
````

---

## 6. Contracts for the next phase

The foundation is on main. Four people work in parallel. Each touches only their folders (section 5, table
"Folder structure and ownership"). Frozen files change only through "Pending additions".

### 6.1 NET-1: connection layer

Owns `scripts/autoload/net.gd`, `scripts/net/session/`, `scenes/net/`, `scenes/ui/`, `scripts/ui/`, `tests/net1/`.

- **Menu**: `Net.get_start_scene_path()` returns NET-1's menu scene (`scenes/net/main_menu.tscn`) with:
  "Local game (1 PC)" (opens the match scene as today), "Host", "Join" + IP field (default `127.0.0.1`),
  port field (default **24680**), role choice (Panther / Clouseau; the host chooses, the client gets the other).
  Show the host's LAN IPs (`IP.get_local_addresses()`, IPv4, not 127.x) on the host screen.
- **ENet**: `ENetMultiplayerPeer.create_server(port, 1)` / `create_client(ip, port)`; set
  `multiplayer.multiplayer_peer`. Max 1 client.
- **Net API** (keep the three foundation functions, add):

```gdscript
signal session_ready           # both peers connected, roles assigned; the host then loads the match
signal session_ended(reason: StringName)
func is_networked() -> bool
func is_host() -> bool
func get_local_role() -> StringName
func get_peer_id_for_role(role: StringName) -> int
func host(port: int, host_role: StringName) -> Error
func join(ip: String, port: int) -> Error
func leave() -> void
```

- **Match start**: both peers load `scenes/match/match.tscn` with `change_scene_to_file` (same node paths on
  both: `/root/Match/...`). `Match.auto_start_local` is ignored when `Net.is_networked()`, so NET-1 spawns:
  on the host, add a `MultiplayerSpawner` (created in code as a child of the Match, `spawn_path` =
  `Map/World/Characters`, `spawn_function` = a function that calls
  `match.build_character(data.role, data.peer_id)`), then `spawner.spawn({"role": ..., "peer_id": ...})` for
  both roles. Both peers must add the spawner with the same name before the host spawns (do it when
  `MatchState.match_registered` fires). After both characters exist on both peers, the host calls
  `match.start_match()` (NET-2 replicates the phase).
- **Input on a network peer**: for the own character `character.set_input(LocalKeyboardInput)` with
  `action_set = "any"`; the remote character keeps a plain `CharacterInput` (no input).
- **Disconnects**: `multiplayer.peer_disconnected` / `server_disconnected` -> the host calls
  `MatchState.request_end(<the remaining role>, MatchTypes.REASON_DISCONNECT)`; the client shows "Host left" and
  returns to the menu. `session_ended` is emitted. R (restart) is disabled in network mode; a "Rematch" button on
  the end screen reloads the match on both (host decides, via an RPC on `Net`).
- **UI**: NET-1 owns the HUD and the end screen now; read only public APIs (`MatchState`, `LocalView`,
  `AbilitySlots`). Keep the local mode working.
- Do not touch: `MatchState`, characters, abilities, vision, `NetSync`.

### 6.2 NET-2: game sync

Owns `scripts/autoload/net_sync.gd`, `scripts/net/sync/`, `scenes/net/sync/`, `scripts/vision/`, `tests/net2/`.

- **Authority**: on session start `MatchState.is_authority = multiplayer.is_server()`.
- **Characters**: on `Match.character_spawned(character)` (fires on every peer, also for spawner-made nodes)
  add a `MultiplayerSynchronizer` named `NetSync` created in code: `root_path = ".."`, a `SceneReplicationConfig`
  with `.:position`, `.:facing`, `.:move_speed`, `.:anim`, `.:anim_phase` (replication mode ALWAYS or ON_CHANGE),
  authority `character.peer_id`. Do not change character scripts: they already skip movement where
  `is_locally_controlled()` is false and render from the synced fields.
- **Match state**: on the host, `MatchState.snapshot_changed` -> send `MatchState.get_snapshot(<client's role>)`
  to the client (reliable RPC on `NetSync`); also every 0.5 s for the timer. The client calls
  `MatchState.apply_snapshot()`. The Panther's snapshot has the real exit, Clouseau's does not.
- **Requests**: on the client, `MatchState.request_forwarded(method, args)` -> RPC to the host -> the host calls
  `MatchState.handle_forwarded_request(method, args)`.
- **Abilities**: the owner's `AbilitySlots.ability_activated(slot, id)` -> RPC -> the other peer calls
  `play_remote(slot)` on the same character. `world_object_spawned(...)` -> RPC ->
  `spawn_world_object_remote(...)`. Optionally use `Character.ability_router` to make abilities host-checked.
- **View**: on each peer `LocalView.allow_switch = false`, `LocalView.set_view_role(Net.get_local_role())`.
  Camera, fog and HUD follow automatically. Own `scripts/vision/`: keep fog and opponent visibility correct for
  remote characters (their position is synced; `Vision.can_see` runs locally); tune `FogOfWar` exports.
- **Testing before NET-1 lands**: write a small debug connector in `scripts/net/sync/debug_connect.gd`
  (command line `-- host` / `-- join=127.0.0.1`) and run two instances on one PC.
- Do not touch: `net.gd`, menus, `MatchState` internals, characters, abilities.

### 6.3 ABIL-P and ABIL-C: abilities

ABIL-P owns `scripts/abilities/panther/`, `scenes/abilities/panther/`, `assets/abilities/panther/`, `tests/abil_p/`.
ABIL-C owns the same for `clouseau`.

How to add an ability:

1. Script `scripts/abilities/<role>/<name>_ability.gd`: `class_name <Name>Ability extends Ability`. Set
   `ability_id`, `display_name`, `cooldown`, `hud_color` (or `icon`) as export defaults.
2. Scene `scenes/abilities/<role>/<name>.tscn`: root = that script (Node2D). Child nodes for visuals are fine.
3. Put the scene in a slot of your loadout `.tres` (slots 0, 1, 2 = keys I, O, P). Replace the placeholder
   (Magnifier) or keep it. The Panther's slots are empty (Space already rolls).
4. Test: `godot` (local mode; Panther keys I/O/P, Clouseau `,` `.` `/`), plus your own headless test in
   `tests/abil_p/` or `tests/abil_c/` (`ScriptedInput.press(slot)` + `MatchState` checks).

Rules:

- `_activate()` runs **only on the owner's peer**. Change your own character only through the Character API
  (`start_forced_move`, `add_speed_modifier`, `play_action_anim`, `get_visual()`). Never set `position` of the
  other character, never write `MatchState` fields.
- Affect the other player **only** with `MatchState.request_effect(target_role, effect_id, duration, params)`,
  using the params in `MatchTypes` (`speed_mult`, `rooted`, `silenced`, `revealed`, `invisible`, `uncatchable`).
  Read effects with `MatchState.has_effect()` / `get_effect_flag()`. This works over the network unchanged.
- Objects in the world: `spawn_world_object(scene_path, position, data)` (put the scene in your folder,
  layer `ability_objects`); deterministic from `data` (lifetime, size); judge overlaps only when
  `MatchState.is_authority`; `_on_remote_activated()` is for visuals only.
- Need a new effect param, a Character hook or a collision layer: add a line to "Pending additions" in
  `CLAUDE.md` and tell the LEAD. Do not edit frozen files.
- Ideas (copy, never load): Panther paint blend `archive/scripts/player/player.gd` (`blend_into`) +
  `archive/scripts/paint/` (-> `invisible` while still), paint ball puddle (-> `speed_mult` / `rooted` on Clouseau),
  hide spots, slide under; Clouseau camera cone `archive/scripts/traps/security_camera.gd`, laser trap
  `archive/scripts/traps/laser_trap.gd` (-> world object that `reveals` the Panther), chase/grid pathfinding
  `archive/animacije/scripts/world/nav_grid.gd`.
- ABIL-P and ABIL-C never edit each other's folders. Effects on each other go through `MatchState` only.

---

## 7. Ready-to-paste prompts (after the foundation is on main)

### NET-1

```text
Read CLAUDE.md first (whole file), then docs/MULTIPLAYER_PLAN.md section 6.1. Godot 4.7.2 stable (standard),
command `godot`. 1 tile = 64 px.

You are NET-1: the connection layer for a 1v1 LAN game (Pink Panther vs Clouseau). Branch: net1/lobby from main.
You own ONLY: scripts/autoload/net.gd, scripts/net/session/, scenes/net/, scenes/ui/, scripts/ui/, tests/net1/.
Frozen (do not edit): MatchState, LocalView, characters, abilities, match scene, project.godot. If you need a
change there, add a line to "Pending additions" in CLAUDE.md and work around it.

Build: a main menu (Local game / Host / Join with IP + port 24680 / role choice Panther or Clouseau, host shows its
LAN IP), ENet server/client (1 client), the Net API from section 6.1, loading the match on both peers, spawning
both characters with a MultiplayerSpawner created in code (spawn_function -> Match.build_character), own
character input set to LocalKeyboardInput action_set "any", disconnect handling
(MatchState.request_end(<remaining role>, MatchTypes.REASON_DISCONNECT), back to menu), the end screen with a
Rematch button. NET-2 does state sync in parallel: do not sync match state or positions yourself.
Keep local mode (one PC, Tab) working. Test with two instances on one PC (127.0.0.1) and on two PCs.
Before merging: the verify commands in CLAUDE.md (no errors, SMOKE TEST: PASS, strict mode).
Small commits. At the end tell me exactly how to run host and client and which keys to use.
```

### NET-2

```text
Read CLAUDE.md first (whole file), then docs/MULTIPLAYER_PLAN.md section 6.2. Godot 4.7.2 stable (standard),
command `godot`. 1 tile = 64 px.

You are NET-2: game sync for a 1v1 LAN game (Pink Panther vs Clouseau). Branch: net2/sync from main.
You own ONLY: scripts/autoload/net_sync.gd, scripts/net/sync/, scenes/net/sync/, scripts/vision/, tests/net2/.
Frozen (do not edit): MatchState, LocalView, characters, abilities, match scene, project.godot, net.gd (NET-1).
If you need a change there, add a line to "Pending additions" in CLAUDE.md and work around it.

Build: host authority (MatchState.is_authority), a MultiplayerSynchronizer per character created in code on
Match.character_spawned (position, facing, move_speed, anim, anim_phase; authority = character.peer_id),
MatchState snapshots host -> client (on snapshot_changed and every 0.5 s; get_snapshot(<client role>) hides the
random exit from Clouseau), request forwarding client -> host (request_forwarded / handle_forwarded_request),
ability replication (ability_activated -> play_remote, world_object_spawned -> spawn_world_object_remote),
per-peer view (LocalView.allow_switch = false, view = own role) so camera, fog and HUD show only your own view,
and correct fog / opponent visibility for remote characters. RPCs go on the NetSync autoload.
NET-1 builds the menu and connection in parallel: until it lands, use your own debug connector
(scripts/net/sync/debug_connect.gd, `-- host` / `-- join=IP`) and two instances on one PC.
Do not implement the lobby or menus. Keep local mode (one PC, Tab) working.
Before merging: the verify commands in CLAUDE.md (no errors, SMOKE TEST: PASS, strict mode).
Small commits. At the end tell me exactly how to test it with two instances and which keys to use.
```

### ABIL-P

```text
Read CLAUDE.md first (whole file), then docs/MULTIPLAYER_PLAN.md section 6.3. Godot 4.7.2 stable (standard),
command `godot`. 1 tile = 64 px.

You are ABIL-P: the Pink Panther's 3 abilities (keys I, O, P) in a 1v1 game against Clouseau. Space is already
the roll every character has; do not use it for an ability.
Branch: abil-p/abilities from main. You own ONLY: scripts/abilities/panther/, scenes/abilities/panther/
(including panther_loadout.tres), assets/abilities/panther/, tests/abil_p/.
Frozen (do not edit): MatchState, Character and its scenes, Ability/AbilitySlots/AbilityLoadout, match scene,
project.godot, everything of ABIL-C. Need a new effect param or Character hook: add it to "Pending additions"
in CLAUDE.md and tell me.

Design 3 abilities that fit a thief who must steal the diamond and escape (stealth, misdirection, escape),
for example a paint blend that makes him invisible while still (see archive/scripts/player/player.gd blend_into
and archive/scripts/paint/), a paint puddle that slows or stops Clouseau, a decoy. Your three slots are empty
(scripts/abilities/panther/dash_ability.gd is an example). Rules: _activate() runs only on the owner's peer; change your own character only through the
Character API; affect Clouseau ONLY with MatchState.request_effect(...); world objects only with
spawn_world_object(...) and they judge overlaps only when MatchState.is_authority. That makes them work over
the network without changes. Placeholder _draw() art, @export tuning with sizes in tiles, a cooldown per ability.
Write a headless test in tests/abil_p/. Test by hand in local mode (Panther = WASD + Space + I/O/P, Tab switches view).
Before merging: the verify commands in CLAUDE.md. Small commits. At the end tell me how to run and test it.
```

### ABIL-C

```text
Read CLAUDE.md first (whole file), then docs/MULTIPLAYER_PLAN.md section 6.3. Godot 4.7.2 stable (standard),
command `godot`. 1 tile = 64 px.

You are ABIL-C: Inspector Clouseau's 3 abilities (keys I, O, P; in local mode , . /) in a 1v1 game against the
Pink Panther. Every character already has a roll (Space; Enter in local mode). Branch: abil-c/abilities from main. You own ONLY: scripts/abilities/clouseau/,
scenes/abilities/clouseau/ (including clouseau_loadout.tres), assets/abilities/clouseau/, tests/abil_c/.
Frozen (do not edit): MatchState, Character and its scenes, Ability/AbilitySlots/AbilityLoadout, match scene,
project.godot, everything of ABIL-P. Need a new effect param or Character hook: add it to "Pending additions"
in CLAUDE.md and tell me.

Design 3 abilities that fit a detective who must find and touch the thief or hold him off until time runs out
(tracking, area denial, a short chase burst), for example a camera or tripwire placed in the world that reveals
the Panther (see archive/scripts/traps/security_camera.gd and laser_trap.gd), a sprint, a whistle that roots him.
The Magnifier placeholder may stay in one slot. Rules: _activate() runs only on the owner's peer; change your own
character only through the Character API; affect the Panther ONLY with MatchState.request_effect(...); world
objects only with spawn_world_object(...) and they judge overlaps only when MatchState.is_authority. That makes
them work over the network without changes. Placeholder _draw() art, @export tuning with sizes in tiles, a
cooldown per ability. Write a headless test in tests/abil_c/. Test by hand in local mode (Clouseau = arrows,
Enter = roll, , . / = abilities, Tab switches view). Before merging: the verify commands in CLAUDE.md. Small commits. At the end tell me
how to run and test it.
```

---

## 8. Decisions and risks

### 8.1 Decisions taken in this plan

1. **Base = main + the local 64 px chain.** The 64 px setup (and the paint code the Panther may reuse) exists only
   on the local chain `feature/paint-and-pickups`. It is merged first (Phase 1.1) and then archived. The user asked
   for "the first phase = merge the animation branch"; merging the chain is step 1 of that same phase because the
   animation merge needs the 64 px base.
2. **Conflict rule:** the chain wins every shared file; animacije contributes new files only. Its gameplay files go
   to `archive/animacije/`, plus reference copies of its versions of shared files.
3. **Art paths stay** (`assets/player_64/`, `assets/inspector_64/`) because `tools/*.py` write there. Jewelry art
   is kept but not used.
4. **Raw uploads** (`likovi/`, the inspector upload folder, the root README copy, the theme song mp3) move to
   `art_source/` (not imported). Nothing is deleted.
5. **Sprite scale 1.4** at 64 px (= animacije's 0.35 at 16 px): characters 90 px, about 1.4 tiles tall.
6. **Network model:** owner-authoritative movement, host-authoritative match state; overlaps judged by the
   authority; deliberate actions forwarded. Simple and good enough on a LAN.
7. **New autoloads** `MatchState` and `LocalView` (frozen) instead of reusing `Events`/`GameState` (their meaning
   changed completely). `Net` and `NetSync` are registered as stubs now so nobody touches `project.godot` later.
8. **Boot indirection** (`main.gd` -> `Net.get_start_scene_path()`) so NET-1 adds its menu without editing
   `project.godot` or the boot scene.
9. **Doors** open automatically (no key, no button), close after 1 s, are local per peer, and block sight.
10. **Fog** = a ray-cast visibility polygon drawn with an inverted `Polygon2D` (works the same in GL Compatibility,
    testable headless). Sight is a 360 degree circle of 8 tiles. Opponents outside sight are hidden completely.
11. **Exit secrecy:** RANDOM is the default; Clouseau sees 4 identical hatches; `get_snapshot(CLOUSEAU)` never
    contains the real exit. FIXED mode: exit 0 in the Panther spawn room, visible to both.
12. **Diamond theft is public** (both HUDs say "DIAMOND STOLEN"); only the exit is secret.
13. **Tuning defaults:** match 240 s, countdown 3 s, carry 0.85, Panther 380 px/s, Clouseau 360 px/s, catch radius
    36 px, Dash 3 s cooldown (3.3 tiles), Magnifier 12 s cooldown (2 s reveal).
14. **Keys:** WASD + Space (roll) + I/O/P (abilities) for each player on their own computer. In local test mode
    Clouseau uses arrows + Enter / Numpad 0 + `,` `.` `/` (and Numpad 1/2/3). Tab = switch view; R = restart
    (local only). Physical keycodes. Network peers use the `any` set. (Changed after the foundation; phases 1-9
    above still describe keys 1/2/3.)
15. **Roll and placeholders:** every character has a base roll (not an ability). The Panther's Dash placeholder is
    out of his loadout; Clouseau's Magnifier (effect on the other player through MatchState) stays.
16. **Ability objects** have a frozen spawn API now so ability teams can make networked world objects later.
17. **Ownership after the foundation:** HUD/menus -> NET-1, fog/visibility -> NET-2, map/characters/match -> LEAD.
18. **The smoke test keeps its path** (`tests/smoke_test.tscn`) so the verify commands stay the same.

### 8.2 Risks

| Risk | Mitigation |
|---|---|
| The chain branches are local only. Running the plan elsewhere fails at Phase 1.1. | Run on this computer, or push `feature/paint-and-pickups` first. Phase 1.1 stops if the branch is missing. |
| `git checkout HEAD -- .` during a merge misses an animacije file or keeps a 16 px value. | Phase 1 acceptance runs the old game and its smoke test; the duplicate `Pickup` class would fail at once. |
| Stale `.godot` class cache after archiving gives "class not found" or duplicate class errors. | `rm -rf .godot` before the Phase 2 import. |
| `ProjectSettings.save()` from a script reorders or drops settings in `project.godot`. | Review `git diff project.godot`; restore display/rendering lines by hand if needed. |
| Nested y-sort (`World/Characters`, `World/Doors`) draws in the wrong order. | It is Godot 4's documented behaviour; check by hand (Panther walking above and below a door). Fallback: put characters directly under `World` (Match still emits `character_spawned`). |
| The fog polygon looks rough or costs too much (240 rays per frame). | `ray_count` and `wall_reveal_px` are exports; NET-2 owns vision and can switch to `PointLight2D` + `LightOccluder2D` (tileset occlusion layer) if needed. |
| `wall_reveal_px` shows a strip of the next room through 1-tile walls. | 56 px < 64 px wall; tune if visible. |
| Owner-authoritative movement allows cheating and gives small catch disagreements (the host judges with a slightly old Panther position). | Fine on a LAN jam build; NET-2 can add host checks through `ability_router`. |
| Doors are computed per peer and may differ for a few frames. | NET-2 may move door state to the host if players see it; doors have `open()`/`close()` and `auto_open`. |
| Two players on one keyboard: key ghosting (WASD + arrows + number keys). | Numpad bindings for Clouseau; real play is over the network anyway. |
| Balance: Clouseau can camp the vault; equal sight makes the start a coin flip. | The vault has 3 doors; exits are random; abilities are the real tools. Tune `match_duration`, speeds, carry multiplier. |
| Names "Pink Panther" / "Clouseau", the character likeness and the theme song mp3 are copyrighted / trademarked. | Fine for a private jam build. The mp3 is out of the import (`art_source/audio/`). Rename and use original music before any public release. |
| Animation sprites at 1.4 scale look too big in 2-tile doors. | `sprite_scale` is an export on both visuals; 1.25 is the fallback. |
| Screenshots of the game from scripts hang on Wayland. | Use `godot --display-driver x11 --disable-vsync --fixed-fps 60 ...` for visual checks. |
