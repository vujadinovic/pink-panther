# First-level prototypes

Five playable versions of level 1, to compare. Branch `levels/first-level-prototypes`.

## Open the level select

- Editor: open `scenes/ui/level_select.tscn` and press **F6**.
- Terminal, from the project folder: `godot res://scenes/ui/level_select.tscn`

Click a button or press **1-5**. In a level: **Esc** = back to the select, **R** = restart.
**F5** still runs the old test level (`main.tscn` is unchanged).

## Test

```bash
godot --headless --fixed-fps 60 res://tests/level_prototypes_test.tscn   # must end "LEVEL TEST: PASS"
```

It plays every level with a bot. It also prints "safe start window": how often the bot gets across
if it starts at a random moment and walks one fixed route without stopping. Measured now:
level 1: 78 %, level 2: 80 %, level 3 hall: 78 %, level 4 short route: 20 % (widest 1.2 s),
level 5 vault: 76 %. These are bot numbers, not human ones.

## Decisions taken (change them if you disagree)

- **No shared file changed:** `project.godot`, `main.tscn`, `test_level.tscn`, `events.gd` and
  `game_state.gd` are untouched. That is why the level select is opened with F6, not from a key in main.
- **Exit** emits `Events.player_reached_exit`; GameState then emits `game_won` (the CLAUDE.md contract).
- **Camera** damages through a `HazardArea`, so it emits `player_hit`, and GameState emits
  `player_spotted`: exactly one of each per detection. Roll i-frames, post-hit grace and hiding apply.
- **Camera fairness:** 0.3 s in view before the alarm rises (cone turns yellow -> orange -> red),
  then a 2 s cooldown.
- **Lockdown restarts the attempt** in levels 1-4 (no inspector there, so the alarm needs a
  consequence). Export `restart_on_lockdown` on the level root. Off in level 5.
- **Level 2:** the "spoke" walls stand across the line of sight. Radial walls would cast almost no shadow.
- **Level 3:** the lasers are on 1.6 s and off only 0.12 s, so rolling is the way through.
- **Level 4:** a wall spur joins the pillar to the north wall. Without it, walking clockwise behind the
  cone made the "risky" route easy.
- **Level 5:** the temporary chase uses `AStarGrid2D` on the floor tiles (no navmesh to bake).
  `TempChaseInspector` extends the inspector stub; nothing in `inspector/` changed. It always knows
  where the player is. The alarm sound is a beep generated in code.
- **Ownership:** new files landed in A's `world/interactables/` (diamond, exit), B's `traps/`
  (camera), C's `world/` (display case, floor tint), D's `ui/` and `tests/`, plus new `levels/` folders.
- `tools/build_level_tiles.gd` holds the ASCII maps. Running it **overwrites tiles painted by hand**.

## What to test by hand

| Level | Check |
|---|---|
| All | Is the cone readable on the first try? Is the wall shadow at the start obvious? Is 0.3 s of warning fair? Does E feel right next to the diamond? Exit hint without the diamond (walk there first). |
| 1 Clock | Do you discover "follow behind the cone" without being told? Are the three cases useful, or ignored? Too easy? |
| 2 Shadows | Can you read where the shadows are before moving? Is hopping needed, or can you just stroll over the top? Any snag on wall corners? |
| 3 Flip | Is the change after the theft clear and exciting? Do you understand that you must roll? Do the three lasers feel fair at roll timing? Does the red light hurt readability? |
| 4 Two routes | Do you see both routes before stealing? Is the center route tempting and possible (go south of the pillar, against the rotation; rolling helps)? Is the corridor too slow or boring? |
| 5 Caught | Does the sighting feel scripted in a good way, or unfair? Do you see the inspector come in? Is the chase tense enough? The bot escapes even when it waits 3 s, so `chaser_speed` (64) can probably go up. |

## Tuning

- Camera (select it in a level): `rotation_speed`, `cone_angle`, `cone_range`, `mode`, `start_angle`,
  `sweep_from` / `sweep_to`, `reaction_time`, `detection_cooldown`, `speed_multiplier`.
- Level 3 root: `alert_speed_multiplier`, `spin_up_time`. Lasers: `on_time`, `off_time`, `phase_offset`.
- Level 5 root: `door_delay`, `chaser_speed`, `chaser_speed_per_alarm`.
