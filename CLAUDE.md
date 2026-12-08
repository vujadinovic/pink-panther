# Pink Heist MP: notes for every Claude Code instance and human on the team

45-hour game jam. Theme: remake / rework of an old classic. Read this whole file before you change anything.
`docs/MULTIPLAYER_PLAN.md` is the history of the foundation (its numbers and its "do not implement networking" rules
are out of date); this file is current.

## Current status (2026-12-05, read from the code of `main`)

- **The game is complete end to end.** Menu (design 3 "Pink Caper"; the A/B test of menu designs ended 2026-12-08) -> Local game, or Host / Join over LAN -> a
  **series of rounds** (roles swap every round, a new map every round, first to win two rounds in a row) -> end
  screen -> next round. Both characters have three abilities, there are 19 maps (11 from the map pipeline, each with its own theme, 2026-12-07), hazards (lasers, cameras), fog of
  war, a roll for both. (Clouseau's old Enter speed boost was removed on 2026-12-05.)
- **Verified on 2026-12-05** (all headless, all pass): import, a 10 s main run with no errors, the smoke test, the
  animation preview, ABIL-C, ABIL-P (3 tests), series, museum, small maps, winding maps, both menu designs, the A/B
  engine test, the net test (host + client process), the end-animation test and the diamond-guard test.
- **Played on two real computers on the same Wi-Fi: confirmed by the team (2026-12-05).** `MREZA_VODIC.txt` (Serbian)
  lists what the network authors did and did not test. Leaving at awkward moments (the host or the client, mid-match,
  in the countdown, during the end animation, on the end screen, during the next-round load, a crashed host), NEXT ROUND
  pressed early or twice, 5 rounds in a row, the secret exit, lag spikes and a lossy link are covered by
  `tests/net1/net_edge_test.tscn` (2026-12-05).
- **Walls and the map art are a "Louvre look"** (ivory marble, paintings, sconces, tables, lamps, busts: `MuseumDecor`,
  decoration only, no collision). Characters are sprites; the rest is `_draw()` art. For speed every `DecorItem`
  records its shapes once into one colored triangle list (one draw call), and `MuseumDecor` puts all pieces with the
  same base y into one `DecorItem` (`add_part`), so a row is one node; new decor art must go through the `_d_*`
  helpers in `decor_item.gd`, not `draw_*` (2026-12-06).
- **Old clone:** after `git pull`, run `rm -rf .godot` and `godot --headless --import`. A branch made from the old
  `main` edits files that moved to `archive/`: do not merge it blindly, redo the work on a new branch.
- **Who built what (git history):** the LEAD (`vuja`) the foundation, characters, Panther abilities, series, menu
  designs, A/B test and balance; `vvulovic1124ri` the network (NET-1/NET-2); `vulfilip` Clouseau's abilities (ABIL-C);
  `ljovic-maker` the museum and the three small maps.

## The game

1v1 over LAN / Wi-Fi, top-down with Enter the Gungeon's 3/4 look. One player is the **Pink Panther** (thief), the
other **Inspector Clouseau**, each on their own computer. For testing, both play on one computer (menu: Local Game,
or `godot -- local` for a single match without the menu).

- **Panther wins** by taking the diamond (walk onto it) and reaching the **active exit**. He is slower while
  carrying it (`carry_speed_multiplier`, 0.85).
- **Clouseau wins** by touching the Panther (catch reach 36 px = 0.56 tile, `CatchArea`), or when the match timer
  (`match_duration`, 240 s) runs out. A touch does not catch while the Panther has `uncatchable` (see Paint Spill).
- **Exits:** `exit_mode` on the Match node. **Random** (default): 4 exit candidates (ids 0-3); when the diamond is
  taken one becomes active at random and only the Panther sees which one (Clouseau sees 4 identical hatches, the
  snapshot hides the id from him). **Fixed:** the only exit is exit 0 in the Panther's spawn room, visible to both.
  The HUD shows a green pointer at the screen edge toward the active exit in the Panther's view.
- **Keep-out ring around the diamond** (`DiamondGuard`, `scripts/world/diamond_guard.gd`, added by `Match` under
  `Map/FloorDecals`): **Clouseau may not come within 2 tiles of the diamond** (feet to its base) **until 5 s after the Panther
  has taken it** (`LINGER_TIME`, as long as the alarm). It is a circular wall on physics layer 6 (`DiamondGuard.LAYER`, bit 32); `Match` adds that bit to
  Clouseau's `collision_mask` when he spawns (the frozen character files are not touched), the Panther does not mask
  it. On the floor it is a red / dark hazard-tape ring that stays for those 5 s, then the wall goes and the tape fades. No map is cut in two by it (checked on all 8 layouts). Test: `tests/diamond_guard_test.tscn`.
- **Taking the diamond** (`DiamondPickupFx`, started by `Diamond` on every peer): the Panther stops for 0.5 s (effect
  `diamond_grab`, `rooted`, sent by the authority), squashes, reaches out a pink arm (`PantherArm`, `scripts/abilities/panther/panther_arm.gd`: a
  2-bone IK arm with an elbow, outline and a three-toe paw, shared with the paint throw), the gem flies in an arc over his
  head with a flash, a ring and a starburst, then the CarryIcon takes over.
- **Alarm** (`AlarmOverlay`, `scripts/ui/alarm_overlay.gd`, layer 9, made by `MatchHud`): when the diamond is taken the
  screen goes red for **5 s** for both players (pulsing red wash, red vignette, two siren lamps in the bottom corners (dome, base, flashing rays) with soft sweeping beams,
  a blinking "! ALARM !"). Visual only; it starts from `MatchState.diamond_holder_changed` on every peer and stops
  when the phase leaves PLAYING.
- **Diamond arrow** (`DiamondArrow`, child of the Diamond): a gem-shaped arrow around the viewed character
  pointing at the diamond, for both players, from the countdown until the diamond is taken (hidden within 220 px).
- **One game = a series of rounds** (`MatchSeries`, `scripts/match/match_series.gd`; `SeriesDirector` and `SeriesHud`
  run it inside the match). The two players **swap roles every round** and **every round is on a new map** (round 1 =
  the menu's map, then random maps, no repeat until all were played). A player **wins the game with two round wins
  in a row**, so once as each character; 1-1 goes on ("win by two"). The next round starts 9 s after a round
  (`NEXT_ROUND_DELAY`: about 3 s of end animation, then the end screen); the host's NEXT ROUND button or R (local)
  goes at once; a decided game waits for NEW SERIES / R. Network: the host advances the series and sends roles + series to the client before every round
  (`Net._rpc_series_round`). One PC: players keep their keys when the roles swap. Only the menus start a series:
  tests and `godot -- local` open a single match (R then restarts that match). A player leaving ends the series
  (`aborted`, reason `disconnect`). Test: `tests/series_test.tscn`.
- **Roll, the same for both** (Space; local Clouseau: Right Shift / Numpad Enter): about 4.6 tiles in 0.4 s, then
  **0.15 s at 95% speed** (`roll_recovery_*`, so spamming it does not pay) and a 1 s cooldown. Half of the Panther's
  rolls are slides (the same thing for gameplay). No invulnerability: Clouseau can catch a rolling Panther. A roll
  ignores `speed_mult` effects and the carry slowdown (use `rooted` to stop one). **A roll or slide passes through
  laser beams unharmed**, and Clouseau's roll jumps over Paint Spill (landing in the paint still slips him).
- **End animations** (visual only, `scripts/world/`, started by `Match` on `match_ended` through `EndCutscene`, built
  on every peer from the synced positions, nothing is sent): a **catch** (`CatchAnimation`, 3.2 s: the Panther is
  startled with a "!", Clouseau dives at him, a cartoon fight cloud with flying fist / shoe / hat / "WHAM!", then
  handcuffs "CLICK!" and the cuffed, dizzy Panther next to Clouseau holding the chain) and an **escape**
  (`ExitAnimation`, 2.9 s: the exit mat splits in the middle and slides apart, the Panther walks to the rim, curls
  into a ball and tumbles down a stone shaft with a warm light, the hatch shuts; the hatch is a floor decal named
  `ExitHatch` under the exit's parent). Time up and disconnect have no animation. The real characters keep their
  synced state; the animations hide their `Visual`, `Shadow` and `CarryIcon` and show `CutsceneActor` stand-ins
  (same sprites), restored in `_exit_tree`. **The end banners (`D1EndBanner`, `D2EndBanner`, `EndBanner`) and the
  `NetOverlay` end buttons wait for `EndCutscene.banner_ready()`** (real time; the full-screen banner would hide the
  animation). Test: `tests/end_anim_test.tscn`.
- **Game feel ("juice", 2026-12-06, `GameFeel` in `scripts/world/game_feel.gd`, ideas and sources in `docs/juice.md`):**
  visual only, local, nothing is sent. `Match` adds a `GameFeel` node that only listens (like `SfxPlayer`) and drives
  the `GameCamera` (trauma shake `add_trauma`, `punch_zoom`, held zoom `set_zoom_hold`, `kick`, tilt `sway`,
  `snap_to_target`) and `ScreenFx` (`scripts/world/screen_fx.gd`, CanvasLayer 6, one shader
  `assets/shaders/screen_fx.gdshader`: blur, wobble, aberration, speed lines, tint, vignette, flash; hidden when idle).
  **Each reaction is for one screen** (`LocalView.view_role`; Tab clears them): Speed Up = punch in, then a wider view
  (0.88) with speed lines on Clouseau's screen; Painted Door = pink melting blur while painting, then a hard camera cut
  with a pink blur flash and a zoom punch on the Panther's screen; Paint slip = Clouseau's view rocks, goes pink and
  blurry; Lasso hit = shake, color split and red edges for the Panther, a punch for Clouseau; diamond taken, Lasso cut,
  blackout, laser, security camera, GO and the catch get shakes / punches / flashes; a dark red beating vignette on the
  Panther's screen while Clouseau is in sight within 4.5 tiles; a red heartbeat at the edges in the last 30 s; a dust
  puff (`DustPuff`, floor decal) and a camera lead at every roll. HUD ability slots squish when used and pop with a
  white flash when ready. `godot -- nojuice` turns it off, `-- juice=0.5` halves it. No `Engine.time_scale`
  hit-stop (it would slow the owner's movement and the host's timer). Test: `tests/juice_test.tscn`.
- **Paw prints:** the Panther leaves one pink paw print every 2 s of walking (standing and rolling do not count);
  each stays 10 s and fades (`FootprintTrail`, under `Map/FloorDecals`). A floor decal under the fog: Clouseau sees
  prints only where he can see the floor. Every peer makes them from the synced position.
- **Fog of war:** each player sees only what is in line of sight around their own character (8 tiles; walls and
  closed doors block it; a sight ray that hits a wall shows the whole wall through to its far side, what is behind it
  stays dark). The opponent is drawn only when the viewing player can see him (`Vision.can_see`). The fog lifts when
  the match ends. Sight can change by effect (`vision_tiles`, Blackout).
- **Museum hazards (affect only the Panther, never kill; layout symbols `h v n s e w`):** `LaserBarrier` (always on) and
  `SecurityCamera` (sweeping cone, timing from `MatchState.match_time`, wall-checked). A laser hit reveals the Panther
  to Clouseau through the fog for 3 s and slows him (0.6x for 1 s); a camera seeing him reveals him for 3 s **and**
  gives Clouseau an arrow toward the Panther for 5 s (`CameraTrackArrow`, effect `camera_track`, Clouseau's view only).
  Hazards live under `Map/World/Hazards`. The standard map has none. Only the authority judges hits.

### Abilities (3 slots per character, keys I / O / P; local Clouseau `,` `.` `/`)

All numbers are exports on the ability scripts. Every ability runs on its owner's peer; effects on the other player go
through `MatchState.request_effect`, world objects through `spawn_world_object` (see Contracts).

**Panther** (`scripts/abilities/panther/`, loadout `scenes/abilities/panther/panther_loadout.tres`):
- **I Scissors** (2.5 s cooldown, `ScissorsAbility`): pulls out scissors for a 0.5 s window (effect `scissors_cut`, no
  params). Cuts Clouseau's **Net** if pressed up to 0.5 s before or after it arrives, and his **Lasso** if pressed up
  to 0.2 s before or 0.4 s after the loop lands.
- **O Paint Spill** (7.5 s, `PaintSpillAbility`, world object `paint_puddle.tscn`; the throw is animated by `PaintThrowFx`: a `PantherArm` swings a
  pail (tub, band, lip, wire handle, paint in its mouth) held in the paw, and a spray of droplets flies out, started by `PaintPuddle.setup()` on every peer, **it never stops or roots him**
  and only squashes the sprite node's scale for a moment): a triangle of pink paint from his
  feet in the facing direction (length half the sight radius = 4 tiles, 3 tiles wide at the far end, clipped by
  walls), spreads in 0.4 s, lies 8 s. When Clouseau **enters** it (not while rolling) he slips: `rooted` + `silenced`
  for 1.5 s (effect `paint_slip`) and the Panther gets `uncatchable` for the same time (effect `paint_safe`).
- **P Painted Door** (25 s, the ultimate, `PaintedDoorAbility`, world object `painted_door.tscn`): he stands still
  0.3 s painting a door on the wall next to him (rooting him cancels it), then comes out of a random wall face
  **behind Clouseau**: at least 2 tiles farther from the goal than Clouseau (the diamond, or the active exit while
  carrying it) and at least 5 tiles from Clouseau, never on a door or an exit hatch. Clouseau then sees an arrow
  toward him for 2 s (`camera_track`). It cannot start without a wall next to him or without a valid exit spot.
- `DashAbility` (`dash_ability.gd`) is an unused example; it is not in the loadout.

**Clouseau** (`scripts/abilities/clouseau/`, loadout `scenes/abilities/clouseau/clouseau_loadout.tres`). Throws are
aimed along the way he looks (his last move direction); the arm and rope are drawn by `ClouseauArmRig`, the thrown
thing is a world object (`ClouseauThrow` base) that plays on every peer, only the authority judges the hit:
- **I Speed Up** (10 s, `SpeedUpAbility`): +40% speed for 2.1 s (local modifier `speed_up`; multiplies with slows). Every peer draws speed streaks behind him.
- **O Lasso** (10 s, `LassoAbility` / `LassoProjectile`): a loop thrown 8 tiles. A hit pulls the Panther toward
  Clouseau for 1.2 s (effect `lasso`, `speed_mult` 0.7; `lasso_silence` adds `silenced` 0.4 s later): he walks toward
  Clouseau ignoring his keys (`Character.set_move_override`) **along a smooth random wave**, about 3.5 tiles closer, and
  ends up beside the rope, so nobody knows where exactly. Clouseau stands still while he hauls (`lasso_pose`, rooted).
  The pull stops 1.1 tiles from him, so the lasso alone never catches. A miss is hauled back. Scissors cut it
  (windows above), which ends the pull.
- **P Blackout** (30 s cooldown, the ultimate, `BlackoutAbility`): all lights go out for 5 s. Effect `blackout` on both with
  `vision_tiles`: the **Panther sees 2 tiles, Clouseau 12** (normal 8). The Panther's fog is almost black
  (`FogOfWar.dark_fog_color`); every peer shows the lights flickering out ("LIGHTS OUT!"). Ability ranges use the base
  sight and do not shrink.
- **Net** (7.5 s, `NetAbility` / `NetProjectile`, 6 tiles; he keeps full speed while throwing): **not in the loadout**
  since the Speed Up replaced it; the code stays and `tests/abil_c/` puts it back into slot I for its net cases. When its center is within 0.5 tile of the Panther (moment T) it closes for 0.5 s, then
  `report_catch()`: Clouseau wins, unless Scissors cut it (0.5 s before T, or during the 0.5 s closing). Effect
  `netted` tells every peer it arrived.

### Maps

`scenes/world/map.tscn` (from `tools/map_layout.txt`, 116x27 tiles) is the **standard map**: the original corridor with
rooms, no hazards. Every `.tscn` in `scenes/world/maps/` is an extra map in the menu's **Map** picker and in the series
rotation (`MapCatalog`, `scripts/world/map_catalog.gd`; id = file name, shown as a title). The host's choice goes to
the client with the match. Build a map with
`godot --headless --script res://tools/build_map.gd -- layout=<txt> out=<tscn>` (never edit the `.tscn`; see
`scenes/world/maps/README.md`). Tests that set `MapCatalog.selected_id` must set it back to `MapCatalog.DEFAULT_ID`; the
ability tests in `tests/abil_p/` and `tests/abil_c/` use the standard map's cell coordinates.

| Map | Size (tiles) | Notes |
|---|---|---|
| `standard` | 116x27 | corridor with rooms, no hazards, Panther room has exit 0 |
| `gallery`, `arena`, `crossroads` | about 60x31 | small, mirror-symmetric, from `tools/generate_small_maps.gd`, layouts in `tools/maps/`; test `tests/small_maps_test.tscn` |
| `museum` | 105x47 | big labyrinth, mirror image (top = bottom), 5 open arenas with 2x2 cover pillars, vault with 4 doors in a ring corridor, 6 lasers + 8 cameras; from `tools/generate_museum.gd` (300 seeds, `-- seed=N`); preview `docs/museum_map_preview.png`; `godot --headless --script res://tools/analyze_map.gd` prints distances and checks that no single door cuts the map; test `tests/museum_test.tscn` |
| `serpent_gallery`, `sculpture_garden`, `grand_atrium` | 100x47 | winding corridors and big open halls, no chokepoint door, same mirror setup; from `python3 tools/generate_winding_maps.py` (change the script, not the `.txt`); preview `docs/winding_maps_preview.png`; test `tests/winding_maps_test.tscn` (`WINDING MAPS TEST: PASS`) |

| `velvet_labyrinth` (theater), `pillar_halls` (temple), `ocean_liner` (liner), `grand_casino` (casino), `rose_garden` (garden), `mirror_maze` (funhouse) | 95-130 x 31-49 | from the **map pipeline** (below): tight maze, open pillared halls, a 130x31 two-lane heist, loops around solid cores, round gardens (mirror), a mirrored door maze (mirror); test `tests/generated_maps_test.tscn` |
| `grand_library` (library), `glasshouse` (greenhouse), `ice_palace` (ice), `harbor_warehouse` (warehouse), `moon_pagoda` (pagoda) | 102-112 x 45-51 | map pipeline archetype `arenas`: very big open halls with islands of cover to circle and juke around (outplay room), few doors |

**Map pipeline (2026-12-07, branch `feature/map-generation`, report `MAPS_REPORT.md`):** maps are written as
`maps/<id>.map` (a `key: value` header, `---`, then the grid; legend and design rules in `maps/MAP_RULES.md`, plus
`H` = intended hiding spot, imported as floor). `python3 tools/maps/validate.py maps/*.map` checks the hard rules
(tile rules, doors in walls, reachability, the diamond ring), scores routes / chokes / pacing / fairness / hiding /
variety / abilities (pass = 60+ and 2 routes to the diamond and to 3+ exits) and writes `maps/previews/<id>.png`.
`python3 tools/maps/generate.py --batch 10 --per-archetype 2` makes seeded candidates (archetypes `maze`, `halls`,
`linear`, `loops`, `gardens`) into `maps/candidates/`. `sh tools/maps/build_maps.sh [maps/x.map]` imports with
`tools/maps/import_map.gd` (`build_map.gd` with the `.map` reader; `maps/standard.map` imports byte-identical to
`scenes/world/map.tscn`). The old `tools/maps/*.txt` layouts stay as they are.
**Map themes:** a `theme: <name>` line in the `.map` header skins that map (no theme = the museum look, so the
old maps are unchanged): the importer gives the Floor and Walls layers `assets/world/themes/<name>_tileset.tres`
(same atlas layout and collision as `world_tileset.tres`; tiles drawn by `python3 tools/maps/themes/theme_tiles.py`,
tile sets by `tools/maps/themes/build_theme_tilesets.gd`), sets `MuseumDecor.theme` (the same places get that
theme's props from `ThemeArt`, `scripts/world/theme_art.gd`, through the `DecorItem` `_d_*` recorder, plus flat
floor decals on open floor in one `DecorItem` named `ThemeFloorDecor` under `Map/FloorDecals`) and the doors'
`door_color`. Themes: temple, liner, garden, casino, theater, funhouse, greenhouse, ice, warehouse, library, pagoda.
**NEW badge:** the design 3 map picker shows a pink NEW plate next to the name of every map in
`MapCatalog.NEW_MAPS` (`is_new(id)`; the 11 pipeline maps); empty that list when they are not new any more.
Screenshots: `godot --display-driver x11 --disable-vsync --fixed-fps 60 res://tools/maps/themes/theme_shots.tscn -- props maps=<id,...> out=<dir>`.

Big maps: **Panther starts top-left, Clouseau bottom-left, the diamond is in a vault at the far right on the middle
row; exits 0 = Panther's corner, 1 = Clouseau's corner, 2 and 3 = top and bottom middle**. The spawn-to-diamond times
quoted in older notes (museum about 22 s Panther / 23.5 s Clouseau; winding maps about 16.5 s) came from
`tools/analyze_map.gd` with the old 380 / 360 px/s. Its constants now match the real speeds (342 / 324 px/s, carry
0.85x), so it prints about 11% longer times (museum: Panther 24.7 s, Clouseau 26.1 s). Keep them in step with
`panther.gd` / `clouseau.gd` `max_speed`.

### Payments (Gallery paywall)

The **`gallery` map is locked** until the player donates to a charity through Payten's hosted payment page (test
environment; plan and contract in `docs/payten/plan/`). `MapCatalog.PAID_MAPS` (`gallery` -> `map_gallery`),
`is_locked(id)`, `get_product_id(id)`, `list_playable_maps()`; `list_maps()` still has every map and loading is not
blocked. Both menus show a padlock and a **DONATE TO UNLOCK** button, and LOCAL GAME / HOST on a locked map open the
dialog instead of starting. The **series never starts on or rotates to a locked map** (`MatchSeries`). Over the network
only the host picks maps and the client never checks the lock, so **it is enough that the host owns the map**.

- **Server** (`server/`, FastAPI + SQLite, how to run: `server/README.md`): port **8765**, `PAY_MODE=fake` (our own fake
  payment page, no internet) or `payten` (needs `server/.env`, never committed). It decides what is paid. The game never
  sees passwords, the session token or card data. Another server for the game: `godot -- pay_server=http://<ip>:8765`.
- **Game side** (`scripts/payments/`): `PaymentStore` (static) keeps the customer id, the server URL and a cache of the
  unlocked maps in `user://payments.cfg`, so a paid map stays unlocked while the server is down. `PaymentClient` (a
  node) loads the catalog, creates an order, opens the browser, polls until it is paid and refreshes the unlocks (each
  menu does that when it opens). Tests set `PaymentStore.persist = false`.
- **`PaywallDialog`** (`scripts/ui/paywall/paywall_dialog.gd`, built in code, the same in both designs): `open(map_id)`,
  signal `closed(unlocked)`, states `loading` / `choose` (pick a charity) / `waiting` / `paid` / `failed` / `error`;
  Esc closes it.

## Menus, A/B test, UI

- **Boot:** `scenes/main.tscn` -> `scripts/main.gd` (starts `ABTest`) -> `Net.get_start_scene_path()`: the menu router,
  or the match with `godot -- local`.
- **Menu:** `scenes/net/menu_router.tscn` opens the menu. **Design 3 is the only menu since 2026-12-08**: the A/B
  test (`ABConfig`, experiment `menu_design`, version 4 was `design1` vs `design3`) is over, the experiment is
  `enabled: false` with `control: design3`, so every launch opens design 3 and no assignment is logged;
  `-- ab_menu_design=design1` still opens the old museum menu for a look (an override works on a disabled
  experiment). Design 2 is not an arm; its scene stays and `menu_design2_test` opens it directly. **`design3` "Pink Caper"** (the UI redesign, see "UI theme"
  below): `scenes/net/main_menu_design3.tscn`, `scripts/ui/menu/design3/` (`D3Menu` = screen manager and the ONLY
  place that calls `Net` / `MatchSeries` / the paywall; screens in `screens/` (HOME, SETTINGS, SETUP, JOIN, LOBBY,
  `D3Screen` base), widgets in `widgets/` (preloaded, no `class_name`), `D3Backdrop`, `D3EndBanner`); 2 clicks from
  launch to a match or to the lobby; Esc = back; no ready check in the lobby (the match starts when the client
  connects). Old menus, no longer shown: `design1` "museum exhibit" (`scenes/net/main_menu_design1.tscn`, `scripts/ui/menu/design1/`,
  mockup `docs/dizajn1.png`) or `design2` "Pink Board" (`main_menu_design2.tscn`, `scripts/ui/menu/design2/`: a
  bright pink room with one white board, Montserrat only, deep plum text; until 2026-12-06 it was the dark "Case File"
  of `docs/dizajn2.png`). **Readability rules for both (2026-12-06):** no text smaller than about 22 px on the 1920x1080
  canvas (the default window shows it at 75%), no faded text, letter spacing 2 px or less, small text at least 4.5:1
  against its background (design 1: `D1Style.PINK_DEEP` for small pink text, never `PINK`). Design 1 text is **Nunito**
  (`assets/ui/fonts/nunito.ttf`, variable weight; only the PINK HEIST logo and VS stay pixel: `D1Style.font(&"logo")`),
  design 2 is Montserrat. Experiment version 3.
  Both have the same functions: pick a character on a card, **Local Game**, **Host**, **Join**
  (host IP, status, Cancel, port under Advanced), a **Map** picker with a preview. The old `main_menu.tscn`
  (`scripts/net/session/main_menu.gd`) is only the router's fallback. The arm also decides the end banner
  (`D1EndBanner` / `D2EndBanner`, chosen in `match_hud.gd`; the old `EndBanner` is unused) and the end buttons in
  `net_overlay.gd` (and the Esc menu), so a player sees one design for the whole launch. `D3EndBanner` for design3.
- **A/B engine** (`scripts/ab/`): `ABTest` assigns an arm by a deterministic hash (sha256 of salt + session id mod
  10000), writes a JSON Lines log (`user://ab/ab_events_<install id>.jsonl`, Linux
  `~/.local/share/godot/app_userdata/Pink Heist MP/ab/`); `ABTelemetry` logs matches started / ended and the session
  end (still logged with no experiment running). Command line after `--`: `ab_menu_design=design1` forces an arm, `ab_off` disables it, `ab_log` logs in a headless
  run (headless runs do not log by default). **When arms change, bump `version` and `salt` in `ABConfig` and keep
  `tools/ab/abstats.py` `EXPERIMENTS` in step.** Analysis: `tools/ab/` (Python, `analyze.py`), report
  `docs/ab_test/ab_test_izvestaj.pdf`. Test: `tests/ab/ab_test.tscn`.
- **In the match:** (**restyled 2026-12-08 for every arm** in the Pink Caper style: `PLATE` plates (INK at 88 %) with an
  INK outline and a hard shadow, Nunito 900 text, Titan One numbers, no text under 22 px; `TopBarView.draw_box()` /
  `draw_text()` are the shared drawing helpers; the countdown is the theme's `HudCountdownLabel`) `MatchHud` (**`TopBarView`**: the top bar (60 px plates), three plates:
  the viewed player's name (`MatchSeries.display_name_of_player`) + the character + series round / score + TAB + effect chips on the left, the timer in the middle (red and throbbing in the
  last 30 s), the diamond ("IN THE VAULT" / blinking "STOLEN!") on the right; the old big labels stay in the scene but
  are hidden; countdown / GO; ability bar of 3 `AbilitySlotView`s of 112 px (the roll view 72 px) with cooldown and key label (they squish when used and pop when ready);
  **`RollCooldownView`**: a small roll icon with a cooldown sweep, seconds and key (SPACE / R-SHIFT) to the left of
  the slots, built in code by `match_hud.gd`; exit pointer; the `AlarmOverlay`), `SeriesHud` (the round intro `RoundIntroView` in the same plate style: the round number, the score with each name in the color of its character this round, and who plays what (`[WASD] PLAYER 1 > PANTHER`, network `YOU ARE > PANTHER`); **no result strip any more: the end banner shows the series part inside its card** (the round in the tag, a score chip, "X must win again, now as Y", "ROUND 3 IN 6 S · PRESS R", "PLAYER 1 WINS THE GAME!"), texts from the static `SeriesHud.banner_*` functions; the series card is taller; the card is centered on the screen, over the network together with the `NetOverlay` end buttons, which `NetOverlay` puts right under it via the group `end_banner` and `get_card_bottom()`),
  `NetOverlay` (ping, REMATCH / NEXT ROUND / NEW SERIES + MAIN MENU buttons) and the end banner. Fonts in
  `assets/ui/fonts/`.
- **UI theme** (design 3, 2026-12-08; style guide in Serbian: `docs/design/ui-style-guide.md`, research and concept
  `docs/design/ui-research.md`, `ui-concept.md`, licenses `docs/design/ui-assets-licenses.md`): `scripts/ui/theme/`:
  `UiPalette` (colors, spacing, radii, sizes, timings, fonts: **Titan One** for display text and numbers, **Nunito**
  for the rest; never hardcode a color or size in new UI code), `UiTheme` (the shared Theme
  `assets/ui/theme/pink_heist_theme.tres` and its variation names: `PrimaryButton`, `CardPanel`, `HudLabel`, ...;
  `UiTheme.apply()` on the first Control under every CanvasLayer, `UiTheme.label()` / `button()`), `UiBox` (the
  hard-shadow StyleBox), `UiMotion` (tweens, button hover / press, respects reduce motion), `UiSfx` (UI sounds, node
  `UiSfx` on the root), `UiTransition` (iris on every scene change, node on the root, layer 100; it never delays a
  scene change), `UiSettings` (`user://settings.cfg`: volume, full screen, reduce motion, last IP, port).
  **The theme is generated: change `tools/build_ui_theme.gd` and run `godot --headless --script
  res://tools/build_ui_theme.gd`, never edit the `.tres`.** Textures and UI sounds: `python3 tools/generate_ui_assets.py`.
  Gallery of every variation: `godot res://tests/ui/theme_gallery.tscn` (`-- autotest`: `THEME GALLERY TEST: PASS`).
  Screenshots of every screen at 1280x720 / 1920x1080 / 2560x1440: `godot --display-driver x11 --disable-vsync
  --fixed-fps 60 --resolution 1280x720 --script res://tests/ui/ui_screenshots.gd -- ab_menu_design=design3 out=<abs dir>`
  (`res=`, `only=home,hud,...`).
- **Esc menu** (`PauseMenu`, `scripts/ui/pause_menu.gd`, layer 30, added by `Match`, in the A/B arm's style): **on one
  computer** the tree is paused: RESUME, RESTART GAME (the series again from round 1; a `-- local` single match
  restarts), MAIN MENU, EXIT GAME. **Over the network** nothing pauses and there is no restart: RESUME, MAIN MENU,
  EXIT GAME; the player's own keyboard is off while it is open and no button has the focus until Up / Down (so a roll
  key cannot press MAIN MENU). Leaving counts like any leave (see Network). Anything that must run during a local pause
  needs `PROCESS_MODE_ALWAYS`. Test: `tests/pause_menu_test.tscn`.

**Ability icons:** 32x32 pixel art (shown at 3.5x = 112 px in the slots, the roll icon at 2.25x), one per ability in
`assets/abilities/{panther,clouseau}/*.png`, `assets/ui/roll_icon.png`, set as `icon`
in the ability scenes. They are generated: `python3 tools/generate_ability_icons.py [contact_sheet.png]` (change the
script, then run `godot --headless --import`). The look follows the sprites on purpose, scrappy and with a joke in
each, and **every object is one continuous drawing** (the generator's `brush()` draws a paint brush as ONE rotated
object, handle + ferrule + bristles, never as separate pieces in different corners): a wobbly dark outline, lit top-left and shaded bottom-right edges, speckle, "sticker" cards (a googly-eyed
puddle, a door with the Panther's eyes in the dark, a sleeping light bulb, a rope loop, a rolled-up Panther,).

## Network

LAN with Godot's high-level multiplayer over ENet, UDP port **7777** (`Net.DEFAULT_PORT`). **The host is the server and a
player** (peer id 1), one client at most. Players, not roles, are fixed: player 0 = host, player 1 = client; roles swap
per round. More in `MREZA_VODIC.txt` (Serbian: how to play on two computers, firewall, known problems).

- **Who decides what:** each computer moves its own character (owner-authoritative, no input lag); **the host judges
  the match** (`MatchState.is_authority`): diamond, exit, catch, timer, effects. The client's requests (an ability
  effect on the opponent) are forwarded to the host.
- **Handshake** (`Net`): host() / join() -> `session_ready` -> the host starts the series and loads the match on itself,
  then sends roles + series (`_rpc_series_round`) and the map id (`_rpc_load_match`) to the client -> both add a
  `MultiplayerSpawner` named `CharacterSpawner` under the match -> the host spawns both characters -> when both exist on
  both computers, the host calls `start_match()` (countdown). A rematch / next round first tells the client to stop
  syncing (`_rpc_stop_sync`) so no data arrives for a freed node.
- **Sync** (`NetSync`): every character gets a `NetInterpolator` and a `MultiplayerSynchronizer` (`position`, `facing`,
  `move_speed`, `anim`, `anim_phase`), sent at least 8.3 ms apart (`SYNC_INTERVAL_TICKS` = half a physics step: about
  once or twice per step, not every rendered frame; a 144 Hz monitor sent each update twice). The host sends a **snapshot** of `MatchState` (`get_snapshot(for_role)`, the secret
  exit hidden from Clouseau) when something changes and every 0.5 s. An ability use sends `_rpc_play_remote(role, slot)`
  (the other side plays the visuals, `_on_remote_activated`); a world object sends `_rpc_spawn_world_object`; only
  scenes under `res://scenes/abilities/` may be spawned that way, and only by the peer that owns that role.
- Doors, fog, footprints, hazards timing and decor are computed locally on every peer from synced positions and
  `match_time`.
- **Leaving:** a client leaving mid-match gives the host a `disconnect` win and ends the series; the host leaving sends
  the client to the menu ("The host left.").
- Try it on one computer: two editor instances (Debug > Customize Run Instances), host on one, join `127.0.0.1` on the
  other. Automatic: `tests/net1/net_test.tscn`.

## A/B playtest data

After a playtest every player runs `godot --headless --script res://tools/ab/push_data.gd` (add `-- dry_run` to
only look). It commits this computer's log (`user://ab/`) to `tools/ab/data/` on `origin/main` through a temporary
worktree, so local changes stay untouched. Analysis: `git pull`, then `python3 tools/ab/analyze.py tools/ab/data`.
Development runs that must not count: `godot -- ab_off`. The repo is public, so command line arguments are blanked.

## Tech

- **Godot 4.7.2 stable, standard build (not .NET)**, GDScript only, 2D. The command is `godot`.
- Renderer **GL Compatibility**. Internal resolution 1920x1080, stretch `canvas_items`, aspect `keep`,
  nearest filter, 2D transform snapping, default window 1440x810. The view shows 30 x 17 tiles.
- **1 tile = 64 px.** Write sizes in tiles in comments and export docs.
- **Music** (`MusicPlayer`, `scripts/audio/music_player.gd`): the Pink Panther theme plays quietly (-9 dB) in the background for
  the whole match. The source is `art_source/audio/pink_panther_theme_song.mp3` (3:04, fades in and out); the game plays
  `assets/audio/pink_panther_theme_loop.ogg`, a **seamless loop** made by `sh tools/make_theme_loop.sh` (needs ffmpeg with
  libvorbis): the last 6 s of the song (without its final fade) are cross-faded into its first 6 s, so the file starts at
  second 6 and its end flows into the song's opening bass line, with no audible end or restart. One player lives on the
  tree root (node `Music`), `Match` calls `MusicPlayer.ensure()`, it keeps playing across rounds and fades out by itself
  when no match exists for 2.5 s (back in the menu). Test: `--fixed-fps 60 res://tests/music_test.tscn`.
- **Sound effects and victory jingles** (`SfxPlayer`, `scripts/audio/sfx_player.gd`, node `Sfx` on the tree root, files and
  sources in `assets/audio/sfx/README.txt`): it only listens and plays ability / roll / diamond / catch sounds on every
  peer. **When a round ends the winner's jingle plays**: `panther_round_win` / `clouseau_round_win` for a round (time up
  counts as Clouseau's; a single match too), `panther_series_win` / `clouseau_series_win` instead for the round that wins
  the series (`SfxPlayer.win_jingle_for`); none when a player left. It waits for `EndCutscene.banner_ready()` (starts with
  the end banner, after the catch sound) and ducks the theme song meanwhile (`MusicPlayer.duck`, -24 dB). Test:
  `--fixed-fps 60 res://tests/sfx_test.tscn`.
- Art: Panther and Clouseau are sprites (`assets/player_64/`, `assets/inspector_64/`, 64x64 frames, 8 directions, walk,
  idle breath, roll / slide; shown at `sprite_scale` 1.4; generators in `tools/*.py`, sources in `art_source/`). Tiles in
  `assets/world/`. Everything else is `_draw()` art in flat colors with an outline. Walls: two shades, dark top and
  light face. `art_source/` and `archive/` are ignored by Godot (`.gdignore`).
- **Y-sorting:** everything that stands in the world is under `Map/World` (y-sorted). The origin of every
  character and standing prop is at its **feet / base**. Flat floor things go under `Map/FloorDecals`.
- **Map scene tree** (built by `tools/build_map.gd`): `Map` (script `Map`) > `Floor`, `FloorDecals` (> `Exits`), `World`
  (> `Walls`, `Doors`, `Diamond`, `Hazards`, `Decor`, `AbilityObjects`, `Characters`), `Spawns` (`PantherSpawn`,
  `ClouseauSpawn`). **Match scene** (`scenes/match/match.tscn`): `Map`, `Fog`, `ViewCamera`, `Hud`; at run time also
  `SeriesDirector` (series), `CharacterSpawner` + `NetOverlay` (network).

### Run and verify (before every merge to main)

```bash
godot --headless --import                    # after adding or changing assets
godot --headless --quit-after 600            # main scene ~10 s: must print NO errors
godot --headless res://tests/smoke_test.tscn # must end with "SMOKE TEST: PASS"
godot --headless --fixed-fps 60 res://scenes/characters/anim_preview.tscn -- autotest   # ANIM PREVIEW: PASS
godot --headless --fixed-fps 60 res://tests/abil_c/abil_c_test.tscn   # ABIL-C TEST: PASS (Clouseau's abilities)
godot --headless res://tests/series_test.tscn   # SERIES TEST: PASS (rounds, role swap, new maps)
```

More tests (all print `... TEST: PASS`): `--fixed-fps 60 res://tests/maps_abilities/maps_abilities_test.tscn` (about 10 min; Painted Door, Paint Spill, Lasso, DiamondGuard ring, hazards, spawns and exits on ALL maps; `-- quick` and `-- maps=id1,id2` shorten it), `--fixed-fps 60 res://tests/abil_p/{scissors,paint_spill,painted_door}_test.tscn`
(the Panther's abilities), `res://tests/{museum,small_maps,winding_maps}_test.tscn` (map builds, distances, fairness), `res://tests/generated_maps_test.tscn` (every `maps/*.map` against its scene, plus a short match on each),
`res://tests/net1/menu_design{1,2}_test.tscn` (menus), `res://tests/ab/ab_test.tscn` (A/B engine),
`res://tests/net1/net_test.tscn` (host + a second client process on 127.0.0.1; wait a few seconds between two runs: the port must be free),
`res://tests/net1/net_edge_test.tscn` (`NET EDGE TEST: PASS`; 18 network edge cases, each a host + client process pair on
UDP 7790-7807, lossy relay on 7905; about 6-7 minutes; `-- list`, `-- only=<scenario>`; logs in `user://net_edge_*.log`;
do not run it together with `net_test` or `pause_menu_test`, the ports overlap),
`res://tests/player_profile_test.tscn` (names), `res://tests/net1/menu_design3_test.tscn` (design 3 menu: screens, focus, Esc, IP check), `res://tests/pause_menu_test.tscn` (Esc menu; uses port 7791), `res://tests/paywall/paywall_test.tscn` (locked map, rotation, menus,
donation dialog), `res://tests/payments/payment_client_test.tscn` (payment client), `res://tests/payments/server_e2e_test.tscn`
(needs the payment server running in `fake` mode), `cd server && .venv/bin/python -m pytest -q` (the server), `--fixed-fps 60 res://tests/end_anim_test.tscn` (icons, roll view, top bar, paint throw, catch and escape animations, delayed end banner),
`--fixed-fps 60 res://tests/diamond_guard_test.tscn` (keep-out ring, alarm, grab), `--fixed-fps 60 res://tests/juice_test.tscn` (game feel: zoom, blur, tilt, vignette on the right screen only), `--fixed-fps 60 res://tests/music_test.tscn` (theme song). `sh tests/soak/run_soak.sh seeds=2` (bot-vs-bot soak test on all maps, also greps the log for ERROR; arguments `seeds= seed0= maps= duration= verbose trace`; `SOAK TEST: PASS`).

Strict mode: `cp tools/strict_warnings.cfg override.cfg`, run the main run and the smoke test, delete
`override.cfg` (git-ignored). `godot --check-only` reports false "Identifier not found" errors for autoloads.
Debug: `godot -- nofog` turns the fog off (and draws both characters). `godot -- nojuice` turns the game feel off. `godot -- local` opens one match without the menu.
Quick looks: `godot res://scenes/characters/character_test.tscn` (movement room),
`godot res://scenes/characters/anim_preview.tscn` (all animations).
Benchmark (real window, FPS and draw calls to a file): `godot --display-driver x11 --disable-vsync res://tests/perf/bench_match.tscn -- ab_off map=museum seconds=20 out=bench.txt`; fog grid vs physics check: `res://tests/perf/fog_equiv_test.tscn`; batched decor vs the old drawing, pixel by
pixel on every map (needs a window): `godot --display-driver x11 --disable-vsync res://tests/perf/decor_batch_test.tscn`
(`DECOR BATCH TEST: PASS`).
Other tools: `tools/build_map.gd`, `tools/analyze_map.gd`, `tools/setup_project.gd` (autoloads, layers, input map),
`tools/build_tileset.gd`, `tools/generate_*` (maps and art).

### Controls

| | Panther (local: player on WASD) | Clouseau (local: player on arrows) |
|---|---|---|
| Move | WASD | Arrow keys |
| Roll | Space | Right Shift or Numpad Enter |
| Abilities 1 / 2 / 3 | I / O / P | `,` `.` `/` (or Numpad 1 2 3) |
| Menu (resume / restart / main menu / exit) | Esc | Esc |

On one computer the players **keep their keys when the roles swap** (`SeriesDirector`). Tab switches whose view
(camera, fog, HUD) is shown; both stay controllable. In a single match (`-- local`, tests) R restarts it; in a series R
after a round goes to the next round. **Over the network each player uses the "any" key set on their own computer**
(WASD or arrows, Space, I/O/P) and sees only their own view; Tab is off.

## Architecture

- `scenes/main.tscn` boots and opens `Net.get_start_scene_path()`.
- `Match` (`scripts/match/match.gd`): swaps its `Map` for the selected one (`MapCatalog.apply_selected`, before
  anything enters the tree), sets up `MatchState`, adds the `SeriesDirector` if a series runs, in local mode spawns both
  characters (`Panther`, `Clouseau`, under `Map/World/Characters`) and starts the countdown. In a network session `Net`
  spawns them. It adds the Panther's `FootprintTrail` and the `GameFeel` node (juice).
- **Rule of authority:** match state changes only in `MatchState` on the authority (the host; locally this
  computer). **Overlaps (diamond, exit, catch, lasers, cameras, paint, nets) are judged only by the authority**: everyone
  calls `MatchState.report_*()` / runs the check, non-authority peers ignore it. **Deliberate actions** (abilities that
  affect the other player) call `MatchState.request_*()`, which non-authority peers forward (`request_forwarded`; only
  `request_effect` and `request_end` are allowed through).
- **Movement is owner-authoritative:** each peer simulates its own character (`is_locally_controlled()`) and NetSync
  sends `position`, `facing`, `move_speed`, `anim`, `anim_phase` to the other peer. Roll, Speed Up and the lasso
  pull are all local to the owner; the position carries them.
- **Effects** (`MatchState.effects`) are how one player changes the other and how peers learn that something happened.
  Ids in use: `scissors_cut`, `paint_slip`, `paint_safe`, `lasso`, `lasso_silence`, `lasso_pose`, `netted`, `blackout`,
  `laser_reveal`, `laser_slow`, `camera_reveal`, `camera_track`, `diamond_grab`.
- Doors are local on every peer (they follow the synced positions).

## Autoloads (`project.godot`)

### `MatchState` (`scripts/autoload/match_state.gd`, FROZEN)

Authoritative state: `phase` (`MatchTypes.Phase`: IDLE, COUNTDOWN, PLAYING, ENDED), `time_left`,
`countdown_left`, `match_time`, `diamond_holder` (`&""` or `&"panther"`), `active_exit_id` (-1 = none),
`winner`, `end_reason` (`MatchTypes.REASON_*`: caught, time_up, escaped, disconnect), `effects`, `settings`,
`is_authority`.

| Signal | Meaning |
|---|---|
| `match_registered(match_node)` | a Match scene is ready |
| `phase_changed(new_phase)` | IDLE / COUNTDOWN / PLAYING / ENDED |
| `diamond_holder_changed(holder_role)` | the diamond was taken |
| `active_exit_changed(exit_id)` | an exit became active (read it with `get_active_exit_for(role)`!) |
| `match_ended(winner_role, reason)` | `caught`, `time_up`, `escaped`, `disconnect` |
| `effect_started(target_role, effect_id, duration, params)` / `effect_ended(target_role, effect_id)` | ability effects |
| `snapshot_changed` | authority: a synced field changed (NetSync sends a snapshot) |
| `request_forwarded(method, args)` | non-authority: NetSync sends this request to the host |

Queries: `can_move(role)`, `can_act(role)`, `get_speed_multiplier(role)`, `has_effect`, `get_effect_time_left`,
`get_effects`, `get_effect_flag`, `get_vision_limit_tiles(role)`, `is_revealed`, `is_invisible`, `is_catchable`, `get_active_exit_for(role)`.
Reports (authority judges): `report_diamond_touched(role)`, `report_exit_touched(role, exit_id)`, `report_catch()`.
Requests (forwarded): `request_effect(target_role, effect_id, duration, params)`, `request_end(winner_role, reason)`.
Network hooks: `get_snapshot(for_role)` (hides the random exit from Clouseau), `apply_snapshot(snapshot)`,
`handle_forwarded_request(method, args)` (whitelist). Setup: `setup(settings)`, `reset()`, `start_countdown()`.

**Effects** params understood by the foundation (`MatchTypes.PARAM_*`): `speed_mult` (float), `rooted`, `silenced`,
`revealed`, `invisible`, `uncatchable` (bool), `vision_tiles` (float, sight radius in tiles, replaces the normal 8,
also upward; the smallest wins). Any `effect_id` is fine; re-requesting the same id refreshes its time (end one early by
re-requesting it for 0.001 s). Effects only start in IDLE / PLAYING.

### `LocalView` (`scripts/autoload/local_view.gd`, FROZEN)

`view_role`, `allow_switch`, signal `view_role_changed(role)`, `set_view_role()`, `toggle_view()` (Tab),
`get_view_character()`, `get_opponent_role()`. Camera, fog, HUD and exit visibility follow it. Not synced.

### `Net` (`scripts/autoload/net.gd`, NET-1) and `NetSync` (`scripts/autoload/net_sync.gd`, NET-2)

`Net`: `host(port, role)`, `join(ip, port)`, `leave()`, `go_to_menu()`, `request_rematch()` (host: next round / new series),
`is_networked()`, `is_host()`, `get_local_role()` (`&""` in local mode), `get_peer_id_for_role()`, `get_role_of_peer()`,
`get_other_peer_id()`, `is_client_in_match()`, `get_ping_ms()`, `get_lan_addresses()`, `get_start_scene_path()`; signals
`connected`, `connection_failed`, `disconnected(reason)`, `session_ready`, `session_ended(reason)`, `status_changed(text)`.
**Player name:** `PlayerProfile` (`scripts/match/player_profile.gd`): the name field in both menus (design 1: "YOUR NAME" panel **hidden in the bottom left corner**, it fades in while the mouse is over the corner or the field has focus;
design 2: "NAME" on the dashed line of the first header, the line ends where the field starts) is saved in `user://profile.cfg` while typing (max 12
chars, `sanitize()`); `Net._begin_session()` sends it to the other computer (`_rpc_player_name`), stored as
`PlayerProfile.get_rival_name()` and cleared by `Net.leave()`. HUD spelling = `to_display()` (upper case, č ć š ž đ -> c c s z dj
because Silkscreen has no accents). `MatchSeries.display_name_of_player(player)`: own name / the rival's name / "RIVAL" in a network
game, "PLAYER 1" (or the chosen name) / "PLAYER 2" on one computer; `player_name()` ("YOU" / rival) is used by `SeriesHud`.
Tests set `PlayerProfile.persist = false` so they do not overwrite the real saved name. Test: `tests/player_profile_test.tscn`; `net_test`
checks that both names arrive.
`NetSync`: `begin_session()`, `end_session()`, `prepare_character(character)` and the RPCs (RPCs live on autoloads so
their node paths match on every peer). Other classes with static state: `MatchSeries`, `MapCatalog`, `ABTest`.

## Contracts

### Characters (`scenes/characters/`, `scripts/characters/`, FROZEN)

`Character` (CharacterBody2D, origin at the feet, groups `characters` + its role). Children: `Shadow`,
`Visual`, `CollisionShape2D`, `Controls` (a `CharacterInput`), `Abilities` (`AbilitySlots`); Panther also
`CarryIcon`; Clouseau also `CatchArea`. Speeds: **Panther 342 px/s (5.3 tiles/s), Clouseau 324 px/s** (both 10% slower
since 2026-12-05; were 380 / 360), carrying 0.85x.

- Synced fields: `position`, `facing`, `move_speed`, `anim`, `anim_phase`. `peer_id` (set before
  `add_child`; `_enter_tree` sets the multiplayer authority). `role`.
- `is_locally_controlled()`, `set_input(input)`, `get_move_input()`, **`request_ability(slot)` (the only way
  to use an ability)**, `execute_ability(slot)`, `ability_router` (Callable), `get_abilities()`,
  `get_vision_radius()` (base sight; ability ranges), `get_sight_radius()` / `is_sight_limited()` (with `vision_tiles`
  effects, which can also make sight larger; fog and `Vision.can_see`), `start_forced_move(from, to, duration, anim)`, `is_forced_moving()`,
  `add_speed_modifier(id, mult, duration)`, `play_action_anim(anim, duration)`, `get_visual()`,
  `Character.find(tree, role)`.
- Roll: `request_roll()`, `get_roll_cooldown_left()`, `is_recovering_from_roll()`, exports `roll_enabled` (true for
  both), `roll_start_speed` (1080), `roll_end_speed` (400), `roll_duration` (0.4), `roll_cooldown` (1.0), `roll_slide_chance`
  (Panther 0.5), `roll_recovery_multiplier` (0.95), `roll_recovery_duration` (0.15) (a local speed modifier `&"roll_recovery"`
  after the roll). It is a forced move, so `rooted` blocks it and `silenced` does not. It syncs through `position`,
  `anim` and `anim_phase`.
- Input: `CharacterInput` (base, no input), `LocalKeyboardInput` (`action_set` p1 / p2 / any),
  `ScriptedInput` (tests, bots: `move`, `press(slot)`, `press_roll()`). API: `get_move_vector()`,
  `get_slot_key_label(slot)`, signals `ability_pressed(slot)`, `roll_pressed`.
- Aim and charm hooks (owner peer only): `set_facing_lock(direction, duration)` keeps the look along a throw
  (call it every frame to hold it); `set_move_override(direction, duration)` / `clear_move_override()` /
  `is_move_overridden()` make the character walk along `direction` instead of his keys (the lasso pull; zero = stand still;
  roll is blocked meanwhile). Speed effects still apply.
- Visuals: `PantherVisual` / `ClouseauVisual`: `look_dir`, `move_speed`, `anim` (`&""`, `&"roll"`, `&"slide"`),
  `anim_phase`, `flash()`, `get_current_texture()`. Clouseau's roll frames are generated
  (`tools/generate_detective_roll.py`: his hat flies off and lands back).

### Abilities (`scripts/abilities/ability.gd`, `ability_slots.gd`, `ability_loadout.gd`: FROZEN)

- An ability = a scene whose root is a script extending `Ability` (Node2D). Exports: `ability_id`,
  `display_name`, `description`, `cooldown`, `hud_color`, `icon`. Override `_activate()`, optional
  `can_activate()`, `_on_remote_activated()`, `get_hud_text()`. `character` and `slot` are set for you.
- A subclass that overrides `_physics_process` must call `super` (the cooldown ticks there).
- Slots come from a loadout resource: `scenes/abilities/panther/panther_loadout.tres` (Scissors, Paint Spill, Painted
  Door), `scenes/abilities/clouseau/clouseau_loadout.tres` (Speed Up, Lasso, Blackout); 3 PackedScenes, null = empty.
- Self effects: use the Character API. Effects on the other player: **only** `MatchState.request_effect()`.
  World objects (puddles, doors, thrown nets / lassos): `spawn_world_object(scene_path, position, data)`; the object's script
  has `setup(data)`, frees itself after a lifetime in `data`, and applies effects **only if
  `MatchState.is_authority`** (the authority judges overlaps). The scene must live under `res://scenes/abilities/`.
- AbilitySlots signals for NetSync / HUD / SFX: `ability_activated(slot, ability_id)`, `ability_failed(slot)`,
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
| 6 | `diamond_guard` | 32 | the keep-out wall around the diamond (`DiamondGuard`); only Clouseau's mask has it (no name in `project.godot`) |

Panther and Clouseau do not collide with each other; catching is Clouseau's `CatchArea` (mask 2).
Door sensors mask 6. Layers 7-10 are free: ask the LEAD (Pending additions) before using one.

### Map (`tools/map_layout.txt` -> `tools/build_map.gd` -> `scenes/world/map.tscn`)

The map scene is generated; never edit it by hand. `Map` API: `get_spawn_position(role)`, `get_exits()`,
`get_exit(id)`, `get_exit_ids()`, `get_diamond()`, `get_characters_root()`, `get_ability_objects_root()`,
`get_walls()`, `get_doors()`. Layout legend: `#` wall, `.` floor, `D` door, `P`/`C` spawns, `0`-`9` exits, `$` diamond,
`h` / `v` a laser barrier (a run of cells = one beam, horizontal / vertical, `LaserBarrier`), `n` `s` `e` `w` a
security camera looking up / down / right / left (`SecurityCamera`). Doors are 2x2 in horizontal walls (walls there
are 2 thick) and 1x2 or 1x3 in vertical walls (1 thick); they open for anyone within 1 tile and close 1 s after the last
one leaves, and a closed door blocks sight.

## Folder structure and ownership

All names lowercase snake_case. **Only the owner edits these files.**

| Area | Owns |
|---|---|
| **LEAD** | `project.godot`, `CLAUDE.md`, `docs/`, `scenes/main.tscn`, `scripts/main.gd`, `scripts/autoload/match_state.gd`, `scripts/autoload/local_view.gd`, `scenes/characters/`, `scripts/characters/`, `scripts/abilities/ability*.gd`, `scenes/match/`, `scripts/match/`, `scenes/world/`, `scripts/world/`, `tools/` (map, project setup, tileset), `assets/world/`, `tests/smoke_test.*` |
| **NET-1** connection | `scripts/autoload/net.gd`, `scripts/net/session/`, `scenes/net/`, `scenes/ui/`, `scripts/ui/` (menus, lobby, HUD, end screen), `tests/net1/` |
| **NET-2** sync | `scripts/autoload/net_sync.gd`, `scripts/net/sync/`, `scenes/net/sync/`, `scripts/vision/` (fog, visibility), `tests/net2/` |
| **ABIL-P** Panther abilities | `scripts/abilities/panther/`, `scenes/abilities/panther/` (incl. `panther_loadout.tres`), `assets/abilities/panther/`, `tests/abil_p/` |
| **ABIL-C** Clouseau abilities | `scripts/abilities/clouseau/`, `scenes/abilities/clouseau/` (incl. `clouseau_loadout.tres`), `assets/abilities/clouseau/`, `tests/abil_c/` |
| **PAY-A** payment server | `server/` |
| **PAY-B** payment client | `scripts/payments/`, `tests/payments/` |
| **PAY-C** paywall | `scripts/ui/paywall/`, `tests/paywall/` |

Later additions by the LEAD's branches, in the NET-1 / NET-2 / LEAD folders: the menu designs (`scripts/ui/menu/`,
`scenes/net/main_menu_design*.tscn`), the A/B test (`scripts/ab/`, `tools/ab/`, `tests/ab/`, `docs/ab_test/`), the series
(`scripts/match/match_series.gd`, `series_director.gd`, `scripts/ui/series_hud.gd`) and the fog changes
(`scripts/vision/fog_of_war.gd`). Ask the LEAD before editing them.

**FROZEN** (nobody changes them in a parallel branch; the LEAD adds requests from the list below in one
small branch): `scripts/autoload/match_state.gd`, `scripts/autoload/local_view.gd`, `scripts/match/match_types.gd`,
`scripts/characters/*`, `scripts/abilities/ability.gd`, `ability_slots.gd`, `ability_loadout.gd`,
`scenes/characters/*.tscn`, `scenes/match/match.tscn`, `project.godot`.
Shared helpers `scripts/world/draw_util.gd` and `drop_shadow.gd`: only add functions.

Never rename or remove a signal, function or field in a frozen file, and never change arguments. Add next to it.
`archive/` is read-only reference (the old single-player heist with `Events` / `GameState`, guards, traps, paint, the
16 px `animacije` branch files): copy ideas out of it, never load from it.

## Conventions

- Static typing everywhere, tabs, `@export` tuning values with a `##` doc comment (sizes in tiles).
- `class_name` PascalCase; autoload scripts have no `class_name`. Node names PascalCase.
- Commit the `.uid` and `.import` files Godot makes. LF line endings.
- Mark open work `# TODO(LEAD|NET-1|NET-2|ABIL-P|ABIL-C): ...`.
- **Keep this file current:** a change that alters the game, the structure or an interface updates `CLAUDE.md` in the
  same change (authorized, no need to ask).

## Git rules

- Always work from an up-to-date `main` (`git fetch`, check status). Short-lived branches per area (`net1/lobby`,
  `net2/sync`, `abil-p/blend`, `abil-c/trap`). Merge to main often (pull/rebase main first). **main must always pass
  the verify commands.**
- Only one person edits `project.godot` (the LEAD).
- Never edit another area's files. If you need something from a frozen file, add a line to
  "Pending additions" below and work around it until the LEAD adds it.

## Decisions

- Doors open for anyone within 1 tile and close 1 s after the last one leaves; closed doors block sight.
- Sight is a 360 degree circle (8 tiles), not a cone. Fog leaves the map faintly readable.
- Both players see "DIAMOND STOLEN" when it is taken; only the active exit is secret (Random mode).
- Panther 342 px/s, Clouseau 324 px/s, carrying 0.85x. Match 240 s, countdown 3 s. Ability cooldowns were halved on
  2026-12-05 (Scissors 2.5, Paint Spill 7.5, Painted Door 25, Speed Up 10, Lasso 10, Net 7.5); the Blackout was then set
  to 30 s cooldown and 5 s duration (2026-12-05, by request).
- The roll is a base action, not an ability, **the same for both characters** (decided 2026-12-05): 1080 -> 400 px/s
  over 0.4 s (4.6 tiles), then 0.15 s at 0.95x speed, 1 s cooldown. Carrying the diamond and `speed_mult` effects do not
  slow a roll. Clouseau has no speed boost any more (removed 2026-12-05).
- Movement is owner-authoritative; match state is host-authoritative.
- One game = a series (roles swap, a new map each round, win two rounds in a row); only the menus start a series.
- The fog mask reaches 8000 px (`fog_reach`), so the long maps stay dark while the camera pans after Tab.
- "Pink Heist MP" is a placeholder name.
- Smaller choices made while building the foundation: `docs/MULTIPLAYER_PLAN_NOTES.md`.

## Known issues and open work

- `tests/net1/net_test.tscn` failed once right after a long run of other tests (the client's Clouseau did not move); it
  passed every time on its own. Run it alone, with a few seconds since the last run.
- Network (from `docs/agent_reports/net-edge-cases.md`): a crashed host is noticed only after ENet's timeout
  (18-42 s; `set_timeout` would shorten it); a 1-2 frame race in `Net._load_match` (the client leaving exactly as the
  new match opens) can still leave the host in an empty match; `request_rematch()` has no phase check; when the host
  leaves mid-match the client's A/B log has no match end.
- Dead-code candidates, not removed (`docs/agent_reports/strict-cleanup.md`): `dash_ability.gd` + `dash.tscn`,
  `ABTest.get_session_id` / `get_install_id`, `Diamond.get_pickup_area`.
- Performance (`docs/agent_reports/perf-draw.md`, `docs/agent_reports/perf-lead.md`): the decor batching (2026-12-06)
  took draw calls from 824 to about 100 (FPS +50-65%). The biggest CPU cost left is the fog polygon (about 1 ms per
  physics step while the viewer moves); a wall-grid ray walk in GDScript was tried and was not faster than the
  physics rays, so it was dropped.
- `scripts/ui/end_banner.gd` (`EndBanner`) and `scripts/net/session/main_menu.gd` are only fallbacks now.
- `# TODO(LEAD)` in `painted_door_ability.gd`: a `Character.teleport_to()` would be cleaner than setting the position.
  `# TODO(NET-2)` in `fog_of_war.gd`: check fog and opponent visibility with remote characters.
- `docs/MULTIPLAYER_PLAN.md` sections 1-5 are history; `docs/MULTIPLAYER_PLAN_NOTES.md` lists where the plan was not followed.

- Payments: no `QUERYTRANSACTION` double check, and no signature check of Payten's return (there is no `secretKey`),
  until the mentors answer (`docs/payten/plan/PITANJA_ZA_MENTORE.md`). Without the key a paying player could forge the
  return: good enough for the demo, not for production. A tab closed before the return leaves the order to expire after
  60 minutes.

## Pending additions

Requests for frozen files (one line each: what, why, who uses it). The LEAD adds them and clears the list.

- (none yet)
