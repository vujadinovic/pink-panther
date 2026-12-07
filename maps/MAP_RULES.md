# Map rules (Pink Heist MP)

These rules are for anyone, person or generator, who makes a map. The numbers come from the game code (see
`MAPS_REPORT.md`, phase 0). The validator (`tools/maps/validate.py`) checks every rule marked **[checked]**.
1 tile = 64 px.

## 1. Game numbers that shape a map

| What | Value | Consequence for layout |
|---|---|---|
| Panther speed | 5.34 tiles/s (4.54 carrying the diamond) | distances are converted to seconds with these |
| Clouseau speed | 5.06 tiles/s | he is 5 % slower than the free Panther and 11 % faster than the carrying one |
| Sight | 8-tile circle, blocked by walls and closed doors | a "hiding spot" is anything out of line of sight; long open lines favour Clouseau |
| Roll | 4.6 tiles in 0.4 s, 1 s cooldown | a corridor bend within ~5 tiles breaks a chase; pillars 2+ tiles apart let you roll between them |
| Catch | touch (0.56 tile) | a 2-wide corridor can be blocked by one body; a 4-wide one cannot |
| Lasso | straight 8-tile throw, stopped by walls | long straight narrow corridors (14+ tiles) are lasso alleys |
| Paint Spill | 4-tile triangle, 3 tiles wide at the far end, clipped by walls | it closes a 2-3 wide corridor completely, in a hall Clouseau walks around it |
| Painted Door | the Panther comes out at a wall face (floor cell under a wall, with floor below), 2+ tiles farther from the goal than Clouseau and 5+ tiles from him | the map needs wall faces everywhere, not only near the spawn |
| Blackout | the Panther sees 2 tiles for 5 s | mazy areas are deadly during a blackout, open halls less so |
| Diamond keep-out ring | Clouseau cannot get within 2 tiles of the diamond until 5 s after it is taken | the ring must not cut the map |
| Match | 240 s | a clean heist should take 25-55 s, so most of the match is chasing and hiding |
| Camera view | 30 x 17 tiles | a hall bigger than the view feels empty; keep halls at most ~24 x 16 |

## 2. Format

A map is a text file `maps/<id>.map`. The id (the file name) becomes the menu name: `twin_courts` shows as
"Twin Courts".

```
; comments start with ';'
name: Twin Courts
character: two big courtyards joined by a ring of corridors
seed: 12
---
####################
####################
#..P...#....  (grid rows, all the same length)
```

The header has `key: value` lines (all optional; `name`, `character`, `seed`, `generator`, `archetype` are
used). The line `---` ends the header. Every line after it is a grid row.

- `theme: <name>` skins the map in the game (tools/maps/import_map.gd): floor and wall tiles, the props on
  the walls and along them, flat floor decals and the door colour. Themes: `temple`, `liner`, `garden`,
  `casino`, `theater`, `funhouse`, `greenhouse`, `ice`, `warehouse`, `library`, `pagoda` (tiles:
  `tools/maps/themes/theme_tiles.py`, props: `scripts/world/theme_art.gd`). No theme = the museum look.
- `mirror: yes` promises an exact top/bottom mirror (with P<->C, exits 0<->1 and 2<->3, cameras n<->s swapped);
  the validator fails the map if it is not one.

| Symbol | Meaning | Notes |
|---|---|---|
| `#` | wall | blocks walking and sight |
| `.` | floor | |
| `D` | door | a rectangle of `D` = one door; 2x2 (or 3x2) in a horizontal wall, 1x2 / 1x3 in a vertical wall |
| `P` | Panther spawn | exactly one |
| `C` | Clouseau spawn | exactly one |
| `$` | diamond | exactly one |
| `0`-`9` | exit | a filled rectangle per id (2x2 is normal), ids 0..N-1 without gaps; **4 exits** |
| `h` / `v` | laser beam | a straight run of cells across a passage (horizontal / vertical beam) |
| `n` `s` `e` `w` | security camera | on a floor cell, looking up / down / right / left |
| `H` | intended hiding spot | plain floor in the game; the validator checks that it is hidden |
| ` ` | outside the map | |

## 3. Hard rules (a map that breaks one FAILS) [checked]

1. All rows have the same length, only legal symbols. Size 40-140 x 20-60 tiles.
2. Exactly one `P`, `C`, `$`; exits are filled rectangles with ids 0..N-1.
3. The border is wall. The **top two rows are wall** (the 3/4 view draws a wall face under a wall top).
4. **No 1-tile-tall wall** with floor above and below: the 3/4 wall art needs 2 rows (a dark top and a light face).
   Walls in the vertical direction (left/right of a corridor) can be 1 tile wide.
5. Doors sit in a wall: a horizontal-wall door is 2x2 (3x2 allowed) with wall at both sides and floor above and
   below; a vertical-wall door is 1x2 / 1x3 with wall above and below and floor left and right. No door in the
   middle of a room, no door into a wall.
6. Everything walkable is reachable from the Panther's spawn (no sealed pockets).
7. Spawns and the diamond have at least 5 of their 8 neighbour cells walkable.
8. The diamond's 2-tile keep-out ring does not cut any part of the map off from Clouseau.

## 4. Design rules (scored; a map must score 60+ and pass the route rule)

### Routes and choke points (25 points)

- **Route rule (required):** at least **2 distinct routes** from the Panther's spawn to the diamond, and from the
  diamond to **at least 3 of the 4 exits**. "Distinct" means the second route stays 2+ tiles away from the first
  one (outside 4.5 tiles around the endpoints) and is at most 2x longer. So Clouseau cannot camp one corridor.
- **Choke point:** a cell on the shortest path where a disk of radius 2.5 tiles (a camping Clouseau: his body,
  his reach and a roll) cuts the path. The spawn room counts: **a spawn room needs two ways out**, or Clouseau can
  camp the Panther's door. Exit rooms and the vault are excluded within 4.5 tiles.
- Loops: every big room should be on at least one loop (a way round), so a chase can circle.

### Pacing (20 points)

- Panther spawn -> diamond: **14-28 s** (75-150 tiles). Less and the diamond is taken before Clouseau can react,
  more and the start is a long walk.
- Diamond -> exits while carrying: mean **10-24 s**.
- The fastest clean heist (spawn -> diamond -> nearest exit): **25-55 s** of the 240 s.

### Fairness (15 points)

- Clouseau spawn -> diamond time / Panther spawn -> diamond time: **1.0-1.3**. The Panther arrives first, but
  Clouseau is not far behind (the keep-out ring stops him from waiting on the diamond).
- Exit spread (slowest exit / fastest exit, carrying): **at most 1.8**, so the random exit is fair.
- Spawns at least **16 tiles** apart (walking) and out of each other's sight.

### Hiding spots (10 points)

A hiding cell is a floor cell that is seen from at most 12 % of the route cells within 8 tiles, and has at least
12 route cells within 8 tiles (it is near the action). A spot is a group of 4+ such cells.

- **6-24 spots**, in all three thirds of the map (left, middle, right).
- Good: an alcove beside a hall, the far side of a pillar group, a dead-end niche 3-6 tiles deep off a corridor.
- Bad: a dead end far from every route (nobody passes), a niche visible from the whole hall.

### Variety (20 points) ("not too squarey")

- **Openness mix:** corridors (2-3 wide), medium rooms and halls (5+ wide) all present. The validator measures the
  distance to the nearest wall of every floor cell and wants a spread across 1, 2, 3-4, 5-6 and 7+ tiles.
- **Shape:** the corner density (corners of the wall outline per edge) in **0.12-0.40**. Pure rectangles score
  about 0.1. Stair-stepped diagonals, round rooms, cut corners and pillars raise it; above 0.4 is noise.
- **Halls:** 3-12 open areas of different sizes (size spread >= 0.5).
- Mix room shapes: rectangles are fine, but in every map at least a third of the rooms should be something
  else (round, octagonal, L, cross, ring around a central block, a hall with pillars, a diagonal gallery).

### Abilities (10 points)

- **No lasso alleys:** narrow corridors run straight for at most 13 tiles. Then a bend, a pillar, a side opening
  or a room.
- **Painted Door:** 15+ wall faces with floor below in every third of the map.
- **Paint Spill:** 20-65 % of the route cells are in narrow passages (2-3 wide). Paint can block those, so the
  Panther has escape lines. The rest are open rooms, where Clouseau can walk around paint.

### Hazards (not scored)

Lasers (`h`/`v`) go across a passage the Panther may want, never across the only way; a roll passes them. Cameras
look into halls, not down a corridor. Put both on the diamond -> exit side of the map, where the chase is, and
leave 2+ tiles of floor between a camera cell and a wall corner.

## 5. Placement

- **Panther spawn:** left side, in a room with 2+ ways out, near exit 0.
- **Clouseau spawn:** left side as well, 16+ tiles (walking) from the Panther, out of sight, near exit 1. Both start
  far from the diamond, so it is a race.
- **Diamond:** right side, in a vault or a hall with 2+ entrances; 3x3 clear around it.
- **Exits 0-3:** spread over the map. Exit 0 near the Panther's spawn, exit 1 near Clouseau's, 2 and 3 in the
  middle (top and bottom) or wherever the carry times stay within the spread rule. Each exit is a 2x2 patch next to
  a wall, at least 8 tiles from the diamond.

## 6. Examples

Good: a vault with two entrances in a hall, fed by an upper and a lower route (a loop):

```
##########################
##########################
#.........##.............#
#..####...##...........###
#..####........##$##.....#
#..............##.##.....#
#....##...##.............#
#....##...##.............#
##########################
```

Bad: a single corridor to the diamond (one choke, a lasso alley, Clouseau camps it):

```
##########################
##########################
#......#.................#
#..P...D.................$
#......#.................#
##########################
```

Bad: a 1-tile-tall wall (floor above and below: the 3/4 art breaks) and a door with nothing behind it:

```
#.........#
#.........#
###.#######   <- 1 tall
#.........#
#....DD####   <- door into a wall
#....DD####
```

Good room shapes for variety: a round room with a central pedestal (a loop), an L hall, a cross:

```
####.....####      #......######      ####....####
##.........##      #......######      ####....####
#....###....#      #............#     #..........#
#....###.....      #............#     #..........#
##.........##      #............#     ####....####
####.....####      ##############     ####....####
```
