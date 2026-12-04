extends Node
## Global signal bus (autoload "Events"). FROZEN shared file: see CLAUDE.md
## "Shared autoloads are frozen". New signals go through a note there first.
##
## Systems never call into each other's code across feature areas. They emit a
## signal here, and whoever cares connects to it. See CLAUDE.md "Signal contract".
##
## Rules:
##  - Only ADD signals. Never rename or remove one, and never change its arguments:
##    other people's code depends on them.
##  - "Fact" signals (player_hit, key_collected, ...) are emitted by the system
##    where the thing happened. GameState listens to them and emits the "derived"
##    ones (alarm_changed, lockdown_started, game_won, game_lost, game_reset).
##  - GameState connects before any scene node does, so when your handler for a
##    fact signal runs, GameState is already updated.

@warning_ignore_start("unused_signal")

# --- Player ----------------------------------------------------------------

## A hazard hit the player (hit feedback: grace time, blink, shake). Emit ONLY
## when player.is_hittable() is true. It does NOT count a detection by itself:
## HazardArea emits player_detected right after it.
signal player_hit(hit_position: Vector2, source: Node)

## Somebody (a security camera, a hit, ...) revealed where the player is.
## The inspector uses this as "last known position".
signal player_spotted(spotted_position: Vector2)

## The player started a dodge roll (for SFX/VFX).
signal player_dodged(direction: Vector2)

## The player entered / left a hide spot (closet, table, ...).
signal player_hidden(hide_spot: Node)
signal player_unhidden

## The inspector touched the player. GameState turns this into game_lost(&"caught").
signal player_caught

## The player stepped on the exit zone. GameState emits game_won if the diamond is stolen.
signal player_reached_exit

# --- Alarm (emitted by GameState) -----------------------------------------

## DEPRECATED: use detections_changed. Still emitted with the same number.
signal alarm_changed(new_level: int)

## The third detection (GameState.MAX_DETECTIONS): the final stage. Every guard
## now knows where the player is and chases them until the run ends
## (GameState.is_lockdown). It does not lose the game.
signal lockdown_started

# --- Progression -----------------------------------------------------------

## A key pickup was collected. color is one of KeyColors.ALL (&"red", &"blue", ...).
signal key_collected(color: StringName)

## A colored door opened.
signal door_opened(color: StringName)

## The diamond was picked up.
signal diamond_stolen

## The camera control room was used: security cameras should switch off.
signal cameras_disabled

# --- Game flow (emitted by GameState) --------------------------------------

signal game_won
signal game_lost(reason: StringName)

## GameState.reset() was called (new run). Reset your local state if needed.
signal game_reset

# --- Detections (core mechanics contract) ----------------------------------

## FACT: something detected the player: a camera saw them, a laser / signal hit
## them, a guard saw them. GameState adds one detection and emits
## player_spotted(position). Emitters must have their own cooldown, so one
## sighting is one detection (HazardArea does this through the hit grace time).
signal player_detected(source: Node, detected_position: Vector2)

## DERIVED (GameState): the detection count changed (0 .. GameState.MAX_DETECTIONS).
signal detections_changed(count: int)

## FACT (area A): an extra life pickup was taken. GameState removes one detection.
signal extra_life_collected

# --- Paint -------------------------------------------------------------------

## DERIVED (GameState): the shared paint amount changed.
signal paint_changed(amount: int)

## FACT (player, A): the player painted a wall pink and blended into it (hidden,
## cannot move). A guard / Clouseau who SAW this keeps chasing them.
signal player_blended
## FACT (player, A): the player left the wall (any movement input).
signal player_unblended

## FACT (paint ball, A): a noise at position. Guards and Clouseau within radius
## (px) call their own on_noise(position).
signal noise_made(noise_position: Vector2, radius: float)

## FACT (paint ball, A): a paint puddle was left on the floor. The puddle itself
## calls slip(seconds) on a guard / Clouseau that steps on it.
signal puddle_created(puddle_position: Vector2)

## FACT (camera, B): a camera lens was painted; it is blind for a while.
signal camera_blinded(camera: Node)

# --- Clouseau and guards (area C) -------------------------------------------

## Clouseau woke up (the first detection) and starts walking to the player.
signal clouseau_activated
## Clouseau sees the player now. Guards within their radius join the chase.
signal clouseau_sees_player(player_position: Vector2)
## Clouseau lost line of sight. Guards that joined the chase stop.
signal clouseau_lost_player

# --- Level end ---------------------------------------------------------------

## FACT (gem pickup, A): a small optional gem was taken. GameState counts it.
signal gem_collected

## DERIVED (GameState): the level was won. stats = GameState.get_level_stats():
## {"time", "detections", "gems", "paint", "won"}. The UI turns it into 1-3 stars.
signal level_finished(stats: Dictionary)

@warning_ignore_restore("unused_signal")
