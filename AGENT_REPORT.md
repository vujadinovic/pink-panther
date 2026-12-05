# Perf report: agent/perf-draw

## Method
- New benchmark `tests/perf/bench_match.tscn` (`-- ab_off map=<id> seconds=N out=file [nogrid] [disable=Node/Path,...]`): opens a local match, both characters walk randomly
  (ScriptedInput, fixed seed, rolls and ability presses), 3 s warm-up, then records FPS, frame time (avg/p95/max), TIME_PROCESS, TIME_PHYSICS_PROCESS,
  draw calls, node count. Real window: `godot --display-driver x11 --disable-vsync res://tests/perf/bench_match.tscn -- ...`. The `disable=` option switches
  match subtrees off to see what they cost.
- Measuring was noisy: the machine had load average 4-7 (other agents), and the GPU is an Intel UHD 620. Numbers below are single runs, treat +-15% as noise.

## Baseline (untouched base, real window, 15 s)
| map | fps | frame avg ms | p95 ms | process ms | physics ms | draw calls | nodes |
|---|---|---|---|---|---|---|---|
| standard | 68.0 | 14.70 | 22.2 | 14.2 | 9.7 | 819 | 492 |
| museum | 81.7 | 12.24 | 18.6 | 11.6 | 11.0 | 539 | 553 |

## Where the time goes (findings)
- **Fog of war visibility polygon**: the biggest script cost. 160 ray casts plus point-query marching through walls, every physics tick while the viewer moves:
  3-6 ms per call on the museum. Switching the fog off dropped `physics_ms` from about 10.6 to 4.4.
- **Decor** (`MuseumDecor`, static `_draw()` items): hiding it cut draw calls 411 -> 79 and raised FPS 78 -> 113 in one run (render side: every item is its own canvas item
  with many polygon calls, y-sorted). It is already drawn only once per item (no per-frame redraw), so there is no waste to remove without changing structure or look.
- HUD, hazards, footprints, diamond guard, doors: headless `process_ms` is about 1.5 ms in total; no single part stood out above noise. Their `queue_redraw()` calls are either
  change-driven or drive real animation (diamond bob, camera sweep, roll/slot cooldown sweeps, top bar pulse).

## Changes
1. `c0a1853` **Fog: wall grid for the wall-exit point queries** (`scripts/vision/fog_of_war.gd`). A one-byte-per-tile grid of the walls is built once per map (lazily, from the
   `WallsLayer`; cells touched by a door, open or closed, are marked "ask the physics"). `_wall_exit_distance` asks the grid instead of `intersect_point` when the sample
   point is more than 0.05 px away from a tile edge and not near a door; otherwise it falls back to the same physics query as before. So the answers are the same as
   with physics only (tile collision is the full 64x64 square), and the fog polygon is unchanged. The ray casts stay (they are the other half of the cost).
   Check: `tests/perf/fog_equiv_test.tscn` compares the polygon with and without the grid at 400 positions per map on standard, museum, arena, serpent_gallery
   (including exact tile corners and tile centers): 0 mismatches (bit-equal arrays). Speed: polygon call 2.2-2.9 ms -> 1.5-1.8 ms (headless, same viewer spot, about 30% less);
   real window museum polygon 4.3 -> 3.0 ms. Overall FPS change was inside the noise (about +3-7% in paired runs).
   Same look: same polygon, nothing drawn differently. `use_cell_grid` (default true) can switch it off.
2. Benchmark, equivalence test and the one-line CLAUDE.md entry (same commit).

## Skipped (and why)
- **Batching / caching the decor into a texture or fewer canvas items**: would be the largest render win, but changes filtering / pixel snapping and y-sort order, so it
  could change the look. Not done.
- **Redraw gating for HUD views, diamond, camera cones**: the draw contents change every frame (sweeps, pulses, bobbing), or the saving was not measurable (HUD under 1 ms headless).
- **Skipping rays or lowering ray_count**: changes the visibility polygon.
- **Frozen files** (`character.gd` `Character.find` uses `get_first_node_in_group`, already cheap; nothing needed). No pending additions.

## Final test results (after the commit above)
main run no errors, SMOKE, ANIM PREVIEW, ABIL-C, SERIES, SCISSORS, PAINT SPILL, PAINTED DOOR, END ANIM, DIAMOND GUARD, MUSEUM, SMALL MAPS, WINDING MAPS, FOG EQUIV: all PASS.
`net_test` was not run (as instructed).
