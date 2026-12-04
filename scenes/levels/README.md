# First-level prototypes

Five playable versions of level 1, to compare. Branch `levels/first-level-prototypes`.

## Open the level select

- Editor: open `scenes/ui/level_select.tscn` and press **F6**.
- Terminal, from the project folder: `godot res://scenes/ui/level_select.tscn`

Click a button or press **1-5**. In a level: **Esc** = back to the select, **R** = restart.
**F5** still runs the old test level (`main.tscn` is unchanged).

## What a level is

A vault (diamond, pillar camera, wall that protects the start) and **8 more rooms** walked as a snake.
After the theft: red light, faster cameras and an inspector who hunts you. Two or three rooms have a
colored key off the straight line; it opens that room's door (walk over the key, E at the door).
Detections do not lose the game: only the inspector touching you does. Each detection makes him
faster; the third is the **lockdown** ("LOCKDOWN!", and once guards exist, they all hunt you). The
old "3 hits = restart" rule is the `restart_on_lockdown` option, off by default. The test still
calls a bot that takes 3 hits a loser. There are no checkpoints.

| Level | Idea |
|---|---|
| 1 Clockwork | Cameras: twin clocks, spoke walls, zig-zag corridors, crossfire |
| 2 Shadows | Walls as shelter, sweeping beams, a laser grid, aimed turrets |
| 3 Flip | All lasers and turrets are off until the theft, then everything starts |
| 4 Two routes | Most rooms have a short watched lane (top) and a long beam lane (bottom) |
| 5 Caught | The gallery camera cannot be avoided; the inspector comes out of a booth right there |

## Test

```bash
godot --headless --fixed-fps 60 res://tests/level_prototypes_test.tscn                      # all, takes a few minutes
godot --headless --fixed-fps 60 res://tests/level_prototypes_test.tscn -- level_2_shadows   # one level
```

It must end `LEVEL TEST: PASS`. Per level, a **patient bot** (predicts every trap, rolls through light)
has to escape, and a **careless bot** (just walks) has to lose. Measured now, theft to exit:

| Level | Patient bot | Hits (3 = restart) | Careless bot loses after |
|---|---|---|---|
| 1 | 78 s | 1 | 8 s |
| 2 | 69 s | 0 | 10 s |
| 3 | 62 s | 0 | 7 s |
| 4 | 59 s | 0 | 17 s |
| 5 | 58 s | 2 (one is the scripted camera) | 11 s |

The patient bot knows the future exactly, so its time is a floor and its hit count says only that a
clean enough run exists. People will be slower and get hit more.

Since the 64 px change (1 tile = 64 px, everything x4) the bots get the same times and hits as
before; only the distances are 4 times larger.

## Editing the levels

The levels are built from room "sections" in `tools/build_level_prototypes.gd`:

```bash
godot --headless --script res://tools/build_level_prototypes.gd
```

**It rewrites the level scenes.** Change a section there and every level that uses it changes. Once the
team picks a level, stop using the tool and edit that scene in the editor. If you move walls or props,
the test's route (meta `bot_route` on the level root) may need the same change.

Quick difficulty knobs, in the inspector on the level root: `restart_on_lockdown`, `camera_boost`,
`chaser_delay`, `chaser_speed`, `chaser_speed_per_alarm`; level 5 also `door_delay`.

## New shared pieces

- `scenes/traps/laser_turret.tscn`: slow light pulses, `RING` (also spirals) or `AIMED` fans.
- `scenes/traps/moving_laser.tscn`: a `LaserTrap` that slides along `travel`.
- `scenes/world/interactables/key_pickup.tscn`: walk over it, emits `Events.key_collected`.
- Security camera, diamond, exit, display case, floor tint (see their script headers).

## Decisions taken (change them if you disagree)

- The levels are no longer gentle tutorials with one threat at a time: the team asked for much harder,
  longer and more chaotic.
- **No shared file changed:** `project.godot`, `main.tscn`, `test_level.tscn`, `events.gd` and
  `game_state.gd` are untouched.
- **Exit** emits `Events.player_reached_exit`; GameState then emits `game_won`.
- Cameras and pulses damage only through `HazardArea`; GameState emits `player_spotted` on each hit.
- The inspector is **temporary** (`TempChaseInspector`, grid A* on the floor tiles, always knows where
  you are). It extends the stub; nothing in `inspector/` changed.
- New files sit in A's `world/interactables/`, B's `traps/`, C's `world/`, D's `ui/` and `tests/`.

## What to test by hand

- Is it hard but fair? Note the room where you die most.
- Does a death after a minute make you retry, or quit? (If quit: add a checkpoint per row.)
- Are the pulses and keys readable under the red light?
- Do you understand the locked door and find the key without help?
- Is the inspector pressure, or noise? Can he trap you during a key detour?
