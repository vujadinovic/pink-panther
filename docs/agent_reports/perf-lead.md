# Perf report: lead/perf (2026-12-06)

Machine: Intel UHD 620, quiet (load average about 1). Benchmark `tests/perf/bench_match.tscn`, real window, vsync off,
12 s per map. Single runs; treat +-5% as noise.

## Results (main 822136a -> lead/perf)

| map | fps | frame avg ms | draw calls | nodes |
|---|---|---|---|---|
| standard | 187 -> 309 | 5.35 -> 3.23 | 824 -> 104 | 493 -> 224 |
| museum | 224 -> 340 | 4.46 -> 2.94 | 444 -> 87 | 554 -> 198 |
| grand_atrium | 198 -> 325 | 5.05 -> 3.07 | 686 -> 95 | 530 -> 212 |

With vsync on (the normal game) the frame rate stays at the monitor's; the gain is a shorter frame (more headroom on
weak laptops, no drops on the big maps).

## Where the time went
- Rendering: switching `Map/World/Decor` off took the standard map from 824 to 81 draw calls and from 187 to 323 FPS.
  Every circle, polygon and polyline of a `DecorItem` was its own draw call (rects are batched by the renderer,
  polygons are not).
- CPU: all `_process` / `_physics_process` callbacks of a running match measured one by one: the fog polygon is about
  1 ms per physics step while the viewer moves (160 rays 0.3 ms, the rest is the walk through the hit wall); everything
  else together is about 0.25 ms.
- Network: the character `MultiplayerSynchronizer` had interval 0, so it sent every rendered frame, while the synced
  fields change only in the physics step.

## Changes
1. `DecorItem` records its shapes once (same order, same geometry as `draw_*`: circles 64 segments, Godot's polyline
   strip, `Geometry2D.triangulate_polygon`) into one colored triangle list and draws it with
   `RenderingServer.canvas_item_add_triangle_array`: one draw call per item.
2. `MuseumDecor` puts every piece with the same base y into one `DecorItem` (`add_part(kind, width, variant, offset)`).
   y-sort sees one node per row; inside a row the pieces keep the order they were placed in, which is the order the
   y-sort tie-break used before, so overlaps draw the same.
3. `NetSync`: `replication_interval` = half a physics step (8.3 ms). Host packets/s, new (main): 60 FPS 66 (65),
   90 FPS 93, 100 FPS 104 (same as main: every frame), 144 FPS 77 (148), 165 FPS 86, uncapped 100 (301; bytes 21.6 ->
   about 7 KB/s). A first try with 0.75 of a step would have sent only about 50 / 55 updates on 100 / 165 Hz monitors,
   under the 60 physics steps, so it was changed before merging.

## Same look
`tests/perf/decor_batch_test.tscn` renders the items (every kind and variant, at scale 1 and 0.75) and every map at
4 camera spots, the old way and the new way, and compares the pixels. Differences: 0.005-0.03% of a screen, all
single pixels on the edges of polylines (the sconce arms), where the triangle edges round the other way.

## Tried and dropped
- Fog rays through a wall grid (DDA) in GDScript, with the physics deciding at doors, tile corners and grid lines:
  correct (only rare 8 px differences inside walls, from the physics' own rounding), but not faster: 0.94 vs 0.99 ms
  per polygon, slower on the arena. GDScript loops cost as much as the native ray casts.

## Tests (all on this branch)
main run (no errors), SMOKE, ANIM PREVIEW, ABIL-C, SERIES, MUSEUM, SMALL MAPS, WINDING MAPS, END ANIM, DIAMOND GUARD,
FOG EQUIV, SCISSORS, PAINT SPILL, PAINTED DOOR, NET, PAUSE MENU, both menu designs, DECOR BATCH: PASS.
NET EDGE (18 scenarios): `lossy_link` failed in 2 of 3 full runs on this branch (once "the host's Panther never moved
here", once the client fell behind and missed round 2), both while the sync interval was being changed; the third full
run, with the final code, passed all 18. Run alone it passed 8 of 8 on the branch; main (822136a) passed 5 of 5 alone
and 1 of 1 full run. Not proven to be this branch or not: the scenario has timing races (the client stores the
Panther's start position only when its own round starts, while the host is already walking over a 20-80 ms link), so
watch it when this branch is merged.
