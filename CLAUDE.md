# Pink Heist MP: notes for every Claude Code instance and human on the team

45-hour game jam. Theme: remake / rework of an old classic. Read this whole file before you change anything.

## Current status (2026-12-04)

- **The multiplayer foundation is on `main`.** The old single-player heist (areas A/B/C/D, detections, guards,
  traps, paint, the `Events` / `GameState` autoloads) is gone from the game; it sits in `archive/`. Ignore older
  notes about it.
- **Works:** one-PC local match: generated map, doors, diamond, exits (fixed / random), catch, timer, HUD, fog of
  war, roll for both characters, ability slots.
- **Not built:** networking (NET-1 connection and menu, NET-2 sync) and the real abilities (ABIL-P: all three
  Panther slots are empty; ABIL-C: only the Magnifier placeholder).
- **Tested:** headless smoke test, animation preview, scripted key presses. **No full match has been played by hand.**
- **Your task:** find your area below. Its contract is in `docs/MULTIPLAYER_PLAN.md` section 6 and its brief in
  section 7. Sections 1-5 of that file are the history of the foundation; their rules (including "do not implement
  networking" and the branch name) do not apply to you. If you do not know your area, ask your human.
- **Watch out:** a roll ignores `speed_mult` effects and the carry slowdown (use `rooted` to stop a roll), and it
  gives no invulnerability. Clouseau's roll frames are generated placeholders.
- **Old clone:** after `git pull`, run `rm -rf .godot` and `godot --headless --import`. A branch made from the old
  `main` edits files that moved to `archive/`: do not merge it blindly, redo the work on a new branch.

## The game

1v1 over LAN / Wi-Fi, top-down with Enter the Gungeon's 3/4 look. One player is the **Pink Panther**
(thief), the other **Inspector Clouseau**, each on their own computer. For testing, both play on one
computer.
**Networking is not built yet** (NET-1, NET-2): today both play on one computer.

- **Map:** one big museum labyrinth (`tools/map_layout.txt`, 105x47 tiles, preview in
  `docs/museum_map_preview.png`). The **Panther starts top-left, Clouseau bottom-left, the diamond is in the vault
  at the far right**, on the middle row. The map is a **mirror image (top = bottom)**, so both players have the
  same distances to everything. The labyrinth is made of 2-wide corridors with forks, dead ends and loops (more
  than one route, but you must find your way) and **5 open arenas (plus their mirror twins) for fights**: a big
  plaza in the middle, a hall in front of the vault, a west hall and two side rooms, with 2x2 cover pillars. The
  vault (4 doors) sits in a 4-wide ring corridor, entered from
  the maze through 3 doors. No single door cuts the map (`godot --headless --script res://tools/analyze_map.gd`
  prints distances and checks this). The maze comes from `tools/generate_museum.gd` (tries 300 seeds, keeps the
  fairest; `-- seed=N` fixes one); to change it regenerate, then run `tools/build_map.gd`.
  **Exits:** 0 = Panther's start corner, 1 = Clouseau's start corner, 2 and 3 = top and bottom middle. Walking
  times: spawn to diamond about 22 s (Panther) / 23.5 s (Clouseau); diamond to exit 2 or 3 about 16 s and to exit 0
  or 1 about 27 s while carrying it.
- **Map hazards (affect only the Panther, never kill):** 6 **laser barriers** (ring north and south arms, and the
  two gates in front of the diamond; they pulse, with a warning flicker) and 8 **security cameras** (4 in the
  corners of the ring, 4 over the middle plaza and the hall before the vault; they sweep a cone). A laser hit or being seen **reveals
  the Panther to Clouseau through the fog for 3 s** (a laser also slows him for 1 s). Timing comes from
  `MatchState.match_time`.
- **Maps:** the main menu has a **Map** picker (`MapCatalog`, `scripts/match/map_catalog.gd`): the **museum
  labyrinth** (`scenes/world/map.tscn`, default) and the **classic corridor** (`scenes/world/map_classic.tscn`,
  the first map, layout in `tools/map_layout_classic.txt`). `Match` swaps its `Map` node for the chosen one before
  it is ready. In a network game the host's choice is sent to the client (`Net._rpc_map_selected`) before the roles.
  Build a map scene with `godot --headless --script res://tools/build_map.gd -- layout=<txt> out=<tscn>`; to add a map
  put a line in `MapCatalog.MAPS`. The ability tests in `tests/abil_p/` pin the classic map (they use its cell
  coordinates); tests that call `MapCatalog.select()` must set it back to `&"museum"`.
- **Panther wins** by taking the diamond (walk onto it) and reaching the **active exit**. He is slower while
  carrying it (`carry_speed_multiplier`, 0.85).
- **Clouseau wins** by touching the Panther, or when the match timer (`match_duration`, 240 s) runs out.
- **Exits:** `exit_mode` on the Match node. **Random** (default): 4 exit candidates; when the diamond is taken
  one becomes active at random and only the Panther sees which one (Clouseau sees 4 identical hatches).
  **Fixed:** the only exit is exit 0 in the Panther's spawn room, visible to both.
- **Fog of war:** each player sees only what is in line of sight around their own character (8 tiles, walls
  and closed doors block it). The opponent is drawn only when the viewing player can see him.
- **Roll** (Space): both characters have it, about 3 tiles in 0.32 s, then a 1 s cooldown. Half of the
  Panther's rolls are slides. No invulnerability: Clouseau can catch a rolling Panther.
- **3 ability slots** per character (keys I/O/P). Placeholder now: Clouseau **Magnifier** (slot 1, reveals
  the Panther through walls for 2 s). The Panther's slots are empty. Real abilities: ABIL-P / ABIL-C.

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
Debug: `godot -- nofog` turns the fog off (and draws both characters).
Quick tests: `godot res://scenes/characters/character_test.tscn` (movement room),
`godot res://scenes/characters/anim_preview.tscn` (all animations).
Other tools: `godot --headless --script res://tools/build_map.gd` (map),
`godot --headless --script res://tools/setup_project.gd` (autoloads, layers, input map).

### Controls (local mode, one computer)

| | Panther | Clouseau (test keys) |
|---|---|---|
| Move | WASD | Arrow keys |
| Roll | Space | Enter (or Numpad 0) |
| Abilities 1 / 2 / 3 | I / O / P | `,` `.` `/` (or Numpad 1 2 3) |

Tab switches whose view (camera, fog, HUD) is shown; both stay controllable. R restarts.
The Clouseau keys exist only so two characters fit on one keyboard. **Over the network each player, Clouseau
too, uses WASD + Space + I/O/P** on their own computer (input action set `any`) and sees only their own view.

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
- Roll: `request_roll()`, `get_roll_cooldown_left()`, exports `roll_start_speed`, `roll_end_speed`,
  `roll_duration`, `roll_cooldown`, `roll_slide_chance`. It is a forced move, so `rooted` blocks it and
  `silenced` does not. It syncs over the network through `position`, `anim` and `anim_phase`.
- Input: `CharacterInput` (base, no input), `LocalKeyboardInput` (`action_set` p1 / p2 / any),
  `ScriptedInput` (tests, bots: `move`, `press(slot)`, `press_roll()`). API: `get_move_vector()`,
  `get_slot_key_label(slot)`, signals `ability_pressed(slot)`, `roll_pressed`.
- Visuals: `PantherVisual` / `ClouseauVisual`: `look_dir`, `move_speed`, `anim` (`&""`, `&"roll"`, `&"slide"`),
  `anim_phase`, `flash()`, `get_current_texture()`.

### Abilities (`scripts/abilities/ability.gd`, `ability_slots.gd`, `ability_loadout.gd`: FROZEN)

- An ability = a scene whose root is a script extending `Ability` (Node2D). Exports: `ability_id`,
  `display_name`, `description`, `cooldown`, `hud_color`, `icon`. Override `_activate()`, optional
  `can_activate()`, `_on_remote_activated()`, `get_hud_text()`. `character` and `slot` are set for you.
- A subclass that overrides `_physics_process` must call `super` (the cooldown ticks there).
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
`get_walls()`, `get_doors()`. Layout legend: `#` wall, `.` floor, `D` door, `P`/`C` spawns, `0`-`9` exits, `$` diamond,
`h` / `v` a laser barrier (a run of cells = one beam, horizontal / vertical, `LaserBarrier`), `n` `s` `e` `w` a
security camera looking up / down / right / left (`SecurityCamera`). Hazards live under `Map/World/Hazards`.
Doors are 2x2 in horizontal walls (walls there are 2 thick) and 1x2 or 1x3 in vertical walls (1 thick).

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
- Roll is a base action of every character, not an ability: 840 -> 320 px/s over 0.32 s, 1 s cooldown.
  Carrying the diamond and `speed_mult` effects do not slow a roll.
- Movement is owner-authoritative; match state is host-authoritative.
- The fog mask reaches 8000 px (`fog_reach`), so the long map stays dark while the camera pans after Tab.
- "Pink Heist MP" is a placeholder name.
- Smaller choices made while building the foundation: `docs/MULTIPLAYER_PLAN_NOTES.md`.

## Pending additions

Requests for frozen files (one line each: what, why, who uses it). The LEAD adds them and clears the list.

- (none yet)
