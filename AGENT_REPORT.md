# AGENT_REPORT: bot-vs-bot soak test (branch agent/soak-test)

## What was built
- `tests/soak/soak_test.tscn` + `soak_test.gd`: runs full matches headless on every map with two `ScriptedInput` bots.
  Bots use a BFS distance field over the wall grid (8-neighbour, no corner cutting), stuck jitter, random rolls (1.2 %/frame)
  and random ability presses (0.6 %/frame/slot). Clouseau behaviour depends on `seed % 5`:
  0 chase the Panther, 1 wander, 2 wait at the diamond until it is taken then chase, 3 stand still (Panther escapes),
  4 both stand still (timer ends the match). So all end reasons (caught, escaped, time_up) are exercised.
- `tests/soak/run_soak.sh`: runs the test with `--fixed-fps 60`, greps the log for `ERROR` (ignores only the harmless
  "resources still in use at exit"), exits non-zero on violation or ERROR line.
- One line added to the "More tests" list in `CLAUDE.md`.

## How to run
`sh tests/soak/run_soak.sh seeds=2` (all maps), or `godot --headless --fixed-fps 60 res://tests/soak/soak_test.tscn -- seeds=2 seed0=1 maps=museum,arena duration=60 verbose|trace`.
Defaults: seeds=2, duration=90 s match. About 8-12 s real time per 60 s match. Do not run it in parallel with net_test (it does not use the network).

## Invariants checked every physics frame
Position and velocity finite; inside the wall layer's used rect; feet cell not a wall tile (also during the end animation);
Clouseau at least 1.8 tiles from the diamond while the guard ring is up (guard is 2.0); COUNTDOWN ends; PLAYING ends by timer;
no `rooted` for more than 4 s; no move override > 5 s; no effect overdue by > 1 s; at the start of every match no effects,
speed modifiers, move overrides or forced moves left over from the previous round (MatchState is deliberately NOT reset between matches);
end consistency (caught -> characters within 90 px and Clouseau wins; escaped -> Panther holds the diamond; time_up at the set duration; winner and reason set).
Sanity check of the detector: with the guard threshold temporarily set to 2.6 tiles the test reported violations, so it does fire.

## Results
- 8 maps x 5 seeds (60 s matches) + 8 maps x 15 seeds (seed0=6): 160 matches, **0 violations, 0 engine ERROR lines**
  (only the exit-time "resources still in use / ObjectDB instances leaked" message, which is printed at quit and ignored by the script).
- End reasons seen on all maps: caught, escaped, time_up.
- Verify set on this branch (no game code was changed): 10 s main run 0 errors, smoke PASS, ABIL-C PASS, series PASS.
  (anim preview and abil_p tests not re-run: no game code changed.)

## Bugs found
None in the game. Notes:
- A run is not bit-for-bit reproducible from the seed: the seed fixes the bots and Match.rng_seed, but results for the same
  map and seed differed between runs (e.g. arena seed 2: caught at 16.7 s vs diamond taken at 12.3 s in another run), so some game
  randomness or timing (global RNG, _process vs physics order) is not seeded. A violation would be reproduced by re-running the same seed several times, with `trace`.
- Mode 4 (both bots idle) sometimes ends in a catch at about 6 s: the idle bots still roll randomly along their facing, and on `standard` the two spawns are in the same column. Legitimate.
- The test does not use the real series path (SeriesDirector swaps the input sets), only fresh Match instances.

## Not fixed / pending additions
No fixes needed, no frozen file touched. No pending additions.

## Commits
ed1575e Add bot-vs-bot soak test (+ CLAUDE.md line); the report is committed after it.
