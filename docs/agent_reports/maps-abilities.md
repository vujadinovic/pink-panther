# AGENT_REPORT: abilities and hazards on all 8 maps

Branch `agent/maps-abilities` (based on main 18339d4). Commit `3ecb5f0` (test + fix + one CLAUDE.md line), plus this report.

## The test

`tests/maps_abilities/maps_abilities_test.tscn` (script next to it). It loops over `MapCatalog.list_maps()` (8 maps),
builds a real match per map (`match_duration` huge, countdown 0) and uses the real ability scripts.

Run (about 10 minutes for the full run on this machine):

    godot --headless --fixed-fps 60 res://tests/maps_abilities/maps_abilities_test.tscn
    # shorter: add  -- quick     or only some maps:  -- maps=museum,arena     seed:  -- seed=N

Prints a per-map line and `MAPS ABILITIES TEST: PASS` / `FAIL`. It sets `MapCatalog.selected_id` back to the default.
Grid checks use a 16 px lattice with the real body (circle r16, 12 px above the feet) clearance against the wall layer.

| # | What | How |
|---|---|---|
| 1 | Painted Door | `_build_spots()` spots: floor, under a wall face, body free, not on a door / hatch, reachable from the Panther spawn. 300 Clouseau positions, before and after the theft: every candidate obeys +2 tiles from the goal and >= 5 tiles from Clouseau; counts "no valid spot". 80 wall-side Panther positions through the real `_find_wall()` (physics rays). Up to 24 full uses (paint, jump): he lands on floor, not in a wall, connected. |
| 2 | Paint Spill | `_build_triangle()` at 120 random + wall-hugging positions x 8 facings (4800 triangles per map): no far-edge ray more than 18 px into a wall, no wall cell covered by the polygon (> 6 px deep). |
| 3 | Lasso | 24 real throws per map (random place, direction, 2-7 tiles, clear line): per frame while pulled, never inside a wall, no step > 14 px, never closer than the stop distance (1.1 tiles, tolerance 10 px), pulled < 4.8 tiles. |
| 4 | DiamondGuard | Flood fill for Clouseau with the ring as a wall (radius 112 + 16 body): nothing outside the ring is cut off; Clouseau's spawn outside it; Panther reaches the diamond. |
| 5 | Hazards | Lasers: beam points on floor, ends inside the map. Cameras: not in a wall, on floor, `_can_see` never says yes through a wall (independent grid ray). |
| 6 | Spawns / exits | Spawns on floor, exits 0-3 exist and are reachable from both spawns, diamond reachable from both. |

## Results (full run, all PASS after the fix)

| Map | ring takes / cut | door spots | no-spot (before / carrying) | jumps | lasso hits | lasers / cameras |
|---|---|---|---|---|---|---|
| standard | 196 / 0 | 270 | 1% / 2% | 23/23 | 24/24 | 0 / 0 |
| arena | 196 / 0 | 158 | 6% / 1% | 23/23 | 23/24 | 1 / 2 |
| crossroads | 196 / 0 | 165 | 4% / 4% | 22/22 | 22/24 | 1 / 4 |
| gallery | 196 / 0 | 136 | 6% / 4% | 23/23 | 24/24 | 1 / 4 |
| grand_atrium | 196 / 0 | 361 | 1% / 1% | 24/24 | 24/24 | 6 / 6 |
| museum | 194 / 0 | 386 | 2% / 3% | 23/23 | 24/24 | 6 / 8 |
| sculpture_garden | 196 / 0 | 297 | 3% / 1% | 24/24 | 23/24 | 6 / 6 |
| serpent_gallery | 196 / 0 | 332 | 1% / 2% | 24/24 | 24/24 | 6 / 6 |

"no-spot" = share of random Clouseau positions with no valid Painted Door exit (allowed; none is frequent, no map flagged).
Lasso: max step 4.0 px per frame on every map, never in a wall, closest approach 1.0 tile (stop 1.1). Misses are throws the
wall stopped or the loop not reaching.

## Bugs found and fixed

1. **Paint Spill leaked into walls beside the Panther** (all maps; repro: stand with the feet 4-16 px from a wall that is
   beside the throw direction, e.g. standard map feet (2014, 1020) facing left, wall just below, or any hugging position,
   then press O). The triangle's near corners lie 16 px to the side of his feet; with the feet 4 px from a wall one corner
   was inside it, the ray from it did not hit the wall (rays starting inside a collider do not hit) and the paint polygon
   covered up to about half a tile of wall. About 5% of hugging positions were affected (52 of 1000 triangles on the
   standard map before the fix). Fix in `scripts/abilities/panther/paint_spill_ability.gd`: new `_clip_near()` pulls
   each near corner back toward the feet when a wall is in between. Commit `3ecb5f0`. After it: 0 bad triangles of 38400.

## Not fixed / notes

- Nothing else failed. No map file was touched.
- Lasso pull can end up to about 6 px closer than the 1.1 tile stop (one physics frame of overshoot at 4 px/frame plus the
  one-frame delay of the move override). Harmless (the catch reach is 0.56 tile); the test allows 10 px.
- The Painted Door spots under the DiamondGuard ring: none on any map (nothing to trap the Panther; he is not masked by it anyway).
- Lasers do not block movement, so only placement is checked, as asked.
- `WARNING: ObjectDB instances leaked at exit` lines at quit are also printed by the other tests (test harness quitting with nodes alive).
- No .uid file was generated for the new script by the headless import (nothing to commit).

## Pending additions (frozen files)

None.

## Final verify results (on this branch)

main 10 s run: no errors; smoke PASS; anim preview PASS; ABIL-C PASS; series PASS; scissors / paint_spill / painted_door PASS;
diamond_guard PASS; museum, small_maps, winding_maps PASS; maps_abilities PASS (full run).
net_test and other network tests were not run (as instructed).
