# Archive: the old single-player game

**Nothing in `archive/` is loaded** (`.gdignore`). Copy code out of it, never reference it.
The folders keep the relative paths they had before they moved here. The code still talks to the removed
`Events` and `GameState` autoloads and uses the old input actions and collision layers, so adapt what you copy.

**`scripts/autoload/`**: `Events` (signal bus) and `GameState` (detections, keys, paint, lockdown, rating).
Replaced by `MatchState`.

**`scenes/player/`, `scripts/player/`**: the single-player thief: movement, dodge roll with i-frames, hiding,
paint hint, test room. Ability idea: the paint blend, `scripts/player/player.gd` (`blend_into()`) together with
`scripts/paint/`.

**`scenes/paint/`, `scripts/paint/`**: paintable walls, the thrown paint ball (noise where it lands) and the
slippery puddle. Ability idea: a puddle that slows or roots the opponent.

**`scenes/inspector/`, `scripts/inspector/`**: the NPC inspector with speed tiers. Clouseau is a player now.

**`scenes/guards/`, `scripts/guards/`**: patrolling guard stub with line of sight and chase.

**`scenes/traps/`, `scripts/traps/`**: `HazardArea`, pulsing and moving lasers, turrets with light pulses and the
security camera with its sweeping vision cone and `blind()` (`scripts/traps/security_camera.gd`).

**`scenes/world/`, `scripts/world/`**: the old main scene and test level, colored doors, keys, diamond, exit,
pickups (`interactables/`), hide spots and other props (`props/`), `floor_tint.gd`.

**`scenes/levels/`, `scripts/levels/`**: the five single-player level prototypes.

**`scenes/ui/`, `scripts/ui/`**: debug HUD, detection meter, level HUD, level select.

**`tests/`**: the old smoke test and the level prototype test.

**`tools/`**: the old level builders.

**`animacije/`**: the Godot files of the `origin/animacije` branch (16 px jewelry store) and its `CLAUDE.md`
(`CLAUDE_animacije.md`). Ideas: roll / slide dodge (`animacije/scripts/player/player.gd`), chase AI and grid
pathfinding (`animacije/scripts/inspector/inspector.gd`, `animacije/scripts/world/nav_grid.gd`). Its art and
art tools stayed active under `assets/` and `tools/`.
