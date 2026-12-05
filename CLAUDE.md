# Pink Heist MP: notes for every Claude Code instance and human on the team

45-hour game jam. Theme: remake / rework of an old classic. Read this whole file before you change anything.

## Current status (2026-12-04)

- **The multiplayer foundation is on `main`.** The old single-player heist (areas A/B/C/D, detections, guards,
  traps, paint, the `Events` / `GameState` autoloads) is gone from the game; it sits in `archive/`. Ignore older
  notes about it.
- **Works:** one-PC local match: generated map, doors, diamond, exits (fixed / random), catch, timer, HUD, fog of
  war, the roll (both characters), Clouseau's speed boost, ability slots.
- **Not built:** networking (NET-1 connection and menu, NET-2 sync) and the real abilities (ABIL-P: all three
  Panther slots are empty). Clouseau's three abilities (net, lasso, blackout) are built (branch `closeau`).
- **Tested:** headless smoke test, animation preview, scripted key presses. **No full match has been played by hand.**
- **Your task:** find your area below. Its contract is in `docs/MULTIPLAYER_PLAN.md` section 6 and its brief in
  section 7. Sections 1-5 of that file are the history of the foundation; their rules (including "do not implement
  networking" and the branch name) do not apply to you. If you do not know your area, ask your human.
- **Watch out:** a roll ignores `speed_mult` effects and the carry slowdown (use `rooted` to stop a roll), and it
  gives no invulnerability. Clouseau's roll frames are generated (`tools/generate_detective_roll.py`: his hat flies
  off and lands back).
- **Fog changed outside NET-2 (2026-12-05, by the lead's request):** `scripts/vision/fog_of_war.gd` now shows the
  whole wall (or closed door) a sight ray hits, through to its far side; what is behind it stays dark
  (`_wall_exit_distance`, `WALL_STEP_PX`). NET-2: pull this before you edit the fog. `vision.gd` is unchanged.
- **Old clone:** after `git pull`, run `rm -rf .godot` and `godot --headless --import`. A branch made from the old
  `main` edits files that moved to `archive/`: do not merge it blindly, redo the work on a new branch.

## The game

1v1 over LAN / Wi-Fi, top-down with Enter the Gungeon's 3/4 look. One player is the **Pink Panther**
(thief), the other **Inspector Clouseau**, each on their own computer. For testing, both play on one
computer.
**Networking is not built yet** (NET-1, NET-2): today both play on one computer.

- **Maps:** `scenes/world/map.tscn` (from `tools/map_layout.txt`) is the **standard map**: the original corridor with
  rooms. Every `.tscn` in `scenes/world/maps/` is an extra map in the main menu's **Map** picker (`MapCatalog`,
  `scripts/world/map_catalog.gd`; id = file name). The host's choice goes to the client with the match. Build a map
  with `godot --headless --script res://tools/build_map.gd -- layout=<txt> out=<tscn>`. The ability tests in
  `tests/abil_p/` use the standard map's cell coordinates; tests that set `MapCatalog.selected_id` must set it back
  to `MapCatalog.DEFAULT_ID`.
- **Small maps** (`gallery`, `arena`, `crossroads` in `scenes/world/maps/`, layouts in `tools/maps/`, made by `tools/generate_small_maps.gd`, mirror-symmetric, about 60x31 tiles, test `tests/small_maps_test.tscn`).
- **Museum map** (`scenes/world/maps/museum.tscn`, layout `tools/maps/museum.txt`, 105x47 tiles, preview in
  `docs/museum_map_preview.png`): a big museum labyrinth. The **Panther starts top-left, Clouseau bottom-left, the
  diamond is in the vault at the far right**, on the middle row. It is a **mirror image (top = bottom)**, so both
  players have the same distances to everything. 2-wide corridors with forks, dead ends and loops, and **5 open
  arenas (plus mirror twins) for fights** (middle plaza, hall before the vault, west hall, two side rooms) with 2x2
  cover pillars. The vault (4 doors) sits in a 4-wide ring corridor entered through 3 doors. No single door cuts the
  map (`godot --headless --script res://tools/analyze_map.gd` prints distances and checks this). It comes from
  `tools/generate_museum.gd` (300 seeds, keeps the fairest; `-- seed=N` fixes one); regenerate, then run
  `build_map.gd` with the layout and out above. **Exits:** 0 = Panther's corner, 1 = Clouseau's corner, 2 and 3 = top
  and bottom middle. Spawn to diamond about 22 s (Panther) / 23.5 s (Clouseau). Test: `godot --headless res://tests/museum_test.tscn`.
- **Winding maps** (`serpent_gallery`, `sculpture_garden`, `grand_atrium`, 100x47, preview in
  `docs/winding_maps_preview.png`): curvy corridors and big open halls (loops, no chokepoint door), the same mirror
  setup as the museum (Panther top-left, Clouseau bottom-left, the diamond in a vault on the right, exits 0-3 the
  same), spawn to diamond about 16.5 s. **Serpent Gallery**: an S-shaped gallery with halls at the bends and short
  cuts through its walls. **Sculpture Garden**: round courtyards with sculptures, linked by meandering paths.
  **Grand Atrium**: one huge pillared atrium in the middle, switch-back corridors around it. They come from
  `python3 tools/generate_winding_maps.py` (writes the three layouts + the preview), then `build_map.gd` per map.
  Test: `godot --headless res://tests/winding_maps_test.tscn` (must print `WINDING MAPS TEST: PASS`).
- **Museum hazards (affect only the Panther, never kill; layout symbols `h v n s e w`):** 6 **laser barriers**
  (`LaserBarrier`) and 8 **security cameras** (`SecurityCamera`, sweeping cone). A laser hit or being seen **reveals
  the Panther to Clouseau through the fog for 3 s** (a laser also slows him for 1 s). **Lasers are always on**
  (`always_on`; off = the old on/off pulse) and **a roll or slide passes through a beam unharmed**. Camera timing
  comes from `MatchState.match_time`. Hazards live under `Map/World/Hazards`.
- **One game = a series of rounds** (`MatchSeries`, `scripts/match/match_series.gd`; `SeriesDirector` and
  `SeriesHud` run it inside the match). The two players **swap roles every round** and **every round is on a
  new map** (round 1 = the menu's map, then random maps, no repeat until all were played). A player **wins
  the game with two round wins in a row**, so once as each character; 1-1 goes on ("win by two"). The next
  round starts 7 s after a round (`NEXT_ROUND_DELAY`); the host's NEXT ROUND button or R (local) goes at once;
  a decided game waits for NEW SERIES / R. Network: the host advances the series and sends roles + series to
  the client before every round (`Net._rpc_series_round`). One PC: players keep their keys when the roles
  swap (player 1 = WASD; as Clouseau his boost is Left Shift). Only the menus start a series: tests and
  `godot -- local` open a single match. Test: `godot --headless res://tests/series_test.tscn`.
- **Panther wins** by taking the diamond (walk onto it) and reaching the **active exit**. He is slower while
  carrying it (`carry_speed_multiplier`, 0.85).
- **Clouseau wins** by touching the Panther, or when the match timer (`match_duration`, 240 s) runs out.
- **Exits:** `exit_mode` on the Match node. **Random** (default): 4 exit candidates; when the diamond is taken
  one becomes active at random and only the Panther sees which one (Clouseau sees 4 identical hatches).
  **Fixed:** the only exit is exit 0 in the Panther's spawn room, visible to both.
- **Paw prints:** the Panther leaves one pink paw print every 2 s of walking (standing and rolling do not count);
  each stays 10 s and fades out (`FootprintTrail`, `scripts/world/footprint_trail.gd`, under `Map/FloorDecals`). A
  floor decal under the fog: Clouseau sees prints only where he can see the floor. Every peer makes them from the synced
  position, so nothing extra is sent.
- **Fog of war:** each player sees only what is in line of sight around their own character (8 tiles, less in
  Clouseau's blackout; walls and closed doors block it). The opponent is drawn only when the viewing player can see him.
- **Roll, the same for both** (Space; local Clouseau: Right Shift / Numpad Enter): about 4.6 tiles in 0.4 s, then
  **0.15 s at 95% speed** (`roll_recovery_*`, so spamming it does not pay) and a 1 s cooldown. Half of the Panther's
  rolls are slides. No invulnerability: Clouseau can catch a rolling Panther. Clouseau's roll jumps over Paint Spill (no slip while rolling; landing in the paint slips him).
- **Clouseau's speed boost** (Enter / Numpad 0, input action `p2_boost`, also over the network): +15% speed for 2 s, then it is
  ready again 3 s after the start (the cooldown includes the 2 s). A base action like the roll, not an ability slot. It multiplies with slows from the Panther's
  abilities (a 50% slow plus the boost = 0.575x). Silence does not block it, `rooted` and the countdown do.
  The HUD does not show it yet (the HUD belongs to NET-1).
- **3 ability slots** per character (keys I/O/P; in local mode Clouseau uses `,` `.` `/`). The Panther's slots
  are empty (ABIL-P). **Clouseau's abilities** (all aimed along the way he looks = his last move direction, all
  made of the arm drawn by `ClouseauArmRig` and a world object that plays on every peer):
  - **I Speed Up** (10 s cooldown, `SpeedUpAbility`): +40% speed for 2.1 s (a local speed modifier `speed_up`;
    it multiplies with the Enter boost and with slows). Every peer draws speed streaks behind him.
  - **Net (not in the loadout since 2026-12-05, replaced by Speed Up; the code stays and `tests/abil_c/` still
    tests it by putting it back into slot I)** (7.5 s cooldown): a net thrown 6 tiles; Clouseau keeps walking at full speed while he throws. It opens in flight. When its center is within 0.5 tile of
    the Panther (moment T) it closes around him for 0.5 s, then `report_catch()`: **Clouseau wins**. A miss is
    hauled back by its rope. Effect `netted` (no params) tells every peer that the net arrived.
    **The Panther can cut it with his Scissors (key I): if he pressed I up to 0.5 s before T or up to 0.5 s
    after T** (while the net closes) the net is cut, falls apart and he is not caught. The "before" half works
    because the Scissors effect `ScissorsAbility.CUT_EFFECT` runs 0.5 s; the "after" half is the closing time
    (`NetProjectile.CLOSE_TIME`). Net and Scissors are tested together in `tests/abil_c/` (run it with `--fixed-fps 60`).
  - **O Lasso** (10 s): a rope loop thrown 8 tiles. A hit pulls the Panther toward Clouseau for 1.2 s (works like
    a charm): effect `lasso` (`speed_mult` 0.7; `lasso_silence` adds `silenced` 0.4 s later), he walks toward Clouseau ignoring his keys
    (`Character.set_move_override`, about 3.5 tiles closer) **along a smooth random wave, not a straight line** (the walk
    swings up to 65-85 degrees to the sides of the rope, 0.3-0.6 swings/s, new for every hit, picked on his own peer;
    he ends up about 0.8 tile to a random side, up to 1.4), so nobody knows where exactly he lands; he cannot roll or use abilities. Clouseau stands still and
    hauls (`lasso_pose` = rooted). The pull stops 1.1 tiles from Clouseau (his catch reach is 0.8 tile), so the lasso alone never catches. A miss
    is hauled back. **The Scissors (I) cut the lasso**, with a tighter window than the net: pressed up to 0.2 s before
    (`LassoProjectile.CUT_BEFORE`) or 0.4 s after the loop lands, the rope is cut and the pull ends. So that he can press them after the hit, the effect `lasso` only
    slows him; the silence is a second effect, `lasso_silence`, that starts 0.4 s after the hit
    (`LassoProjectile.CUT_GRACE`).
  - **P Blackout** (22.5 s): all the lights go out for 4 s. Effect `blackout` on both players with the param
    `vision_tiles`: the **Panther sees 2 tiles, Clouseau 12, more than normal** (normal 8). The Panther's fog is
    almost black meanwhile (`FogOfWar.dark_fog_color`); Clouseau's fog stays normal. Every peer shows the lights flickering out ("LIGHTS OUT!") and flickering back.
    Ability ranges (Paint Spill) use the base sight and do not shrink.
  All numbers are exports on the ability scripts (`scripts/abilities/clouseau/*_ability.gd`). Tests:
  `godot --headless --fixed-fps 60 res://tests/abil_c/abil_c_test.tscn` (must print `ABIL-C TEST: PASS`).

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
godot --headless --fixed-fps 60 res://tests/abil_c/abil_c_test.tscn   # ABIL-C TEST: PASS (Clouseau's abilities)
godot --headless res://tests/series_test.tscn   # SERIES TEST: PASS (rounds, role swap, new maps)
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
| Roll / boost | Space (roll) | Right Shift or Numpad Enter (roll), Enter (speed boost) |
| Abilities 1 / 2 / 3 | I / O / P | `,` `.` `/` (or Numpad 1 2 3) |

Tab switches whose view (camera, fog, HUD) is shown; both stay controllable. R restarts.
The Clouseau keys exist only so two characters fit on one keyboard. **Over the network each player, Clouseau
too, uses WASD + Space + I/O/P** on their own computer (input action set `any`) and sees only their own view.
Space is the roll for both there; Clouseau's boost is on Enter.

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
`get_effects`, `get_effect_flag`, `get_vision_limit_tiles(role)`, `is_revealed`, `is_invisible`, `is_catchable`, `get_active_exit_for(role)`.
Reports (authority judges): `report_diamond_touched(role)`, `report_exit_touched(role, exit_id)`, `report_catch()`.
Requests (forwarded): `request_effect(target_role, effect_id, duration, params)`, `request_end(winner_role, reason)`.
Network hooks: `get_snapshot(for_role)` (hides the random exit from Clouseau), `apply_snapshot(snapshot)`,
`handle_forwarded_request(method, args)` (whitelist). Setup: `setup(settings)`, `reset()`, `start_countdown()`.

**Effects** are how one player affects the other. Params understood by the foundation
(`MatchTypes.PARAM_*`): `speed_mult` (float), `rooted`, `silenced`, `revealed`, `invisible`, `uncatchable` (bool),
`vision_tiles` (float, sight radius in tiles, replaces the normal 8 tiles, also upward; the smallest wins).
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
  `get_vision_radius()` (base sight; ability ranges), `get_sight_radius()` / `is_sight_limited()` (with `vision_tiles`
  effects, which can also make sight larger; fog and `Vision.can_see`), `start_forced_move(from, to, duration, anim)`, `is_forced_moving()`,
  `add_speed_modifier(id, mult, duration)`, `play_action_anim(anim, duration)`, `get_visual()`,
  `Character.find(tree, role)`.
- Roll: `request_roll()`, `get_roll_cooldown_left()`, `is_recovering_from_roll()`, exports `roll_enabled` (true for
  both), `roll_start_speed`, `roll_end_speed`, `roll_duration`, `roll_cooldown`, `roll_slide_chance`,
  `roll_recovery_multiplier`, `roll_recovery_duration` (a local speed modifier `&"roll_recovery"` after the roll). It is a forced move,
  so `rooted` blocks it and `silenced` does not. It syncs over the network through `position`, `anim` and `anim_phase`.
- Boost: `request_boost()`, `get_boost_cooldown_left()`, `is_boosting()`, exports `boost_enabled` (true for Clouseau),
  `boost_multiplier` (1.15), `boost_duration` (2 s), `boost_cooldown` (3 s from the start). It is a local
  `add_speed_modifier(&"boost", ...)` on the owner's peer, so nothing extra is synced (the position carries it).
- Input: `CharacterInput` (base, no input), `LocalKeyboardInput` (`action_set` p1 / p2 / any),
  `ScriptedInput` (tests, bots: `move`, `press(slot)`, `press_roll()`, `press_boost()`). API: `get_move_vector()`,
  `get_slot_key_label(slot)`, signals `ability_pressed(slot)`, `roll_pressed`, `boost_pressed`. The boost key is the input
  action `p2_boost` (Enter / Numpad 0): only the p2 and any sets read it, the Panther's p1 set has none.
- Aim and charm hooks (owner peer only): `set_facing_lock(direction, duration)` keeps the look along a throw
  (call it every frame to hold it); `set_move_override(direction, duration)` / `clear_move_override()` /
  `is_move_overridden()` make the character walk along `direction` instead of his keys (a charm; zero = stand still;
  roll is blocked meanwhile). Speed effects still apply.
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
- Panther 342 px/s, Clouseau 324 px/s (both 10% slower since 2026-12-05; were 380 / 360), carrying 0.85x. Match 240 s, countdown 3 s.
- The roll is a base action, not an ability, **the same for both characters** (decided 2026-12-05, tuned the same day): 1080 -> 400 px/s
  over 0.4 s (4.6 tiles), then 0.15 s at 0.95x speed, 1 s cooldown. Carrying the diamond and `speed_mult` effects do not slow a
  roll. Clouseau also keeps his boost (+15%, 2 s, 3 s cooldown) on Enter.
- Movement is owner-authoritative; match state is host-authoritative.
- The fog mask reaches 8000 px (`fog_reach`), so the long map stays dark while the camera pans after Tab.
- "Pink Heist MP" is a placeholder name.
- Smaller choices made while building the foundation: `docs/MULTIPLAYER_PLAN_NOTES.md`.

## Pending additions

Requests for frozen files (one line each: what, why, who uses it). The LEAD adds them and clears the list.

- (none yet)
