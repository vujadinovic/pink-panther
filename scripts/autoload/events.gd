extends Node
## Global signal bus (autoload "Events").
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

## A hazard hit the player. Emit ONLY when player.is_hittable() is true.
## GameState raises the alarm and emits player_spotted(hit_position).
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

## The alarm level changed (0 .. GameState.MAX_ALARM). Same number as the
## detections; see detections_changed.
signal alarm_changed(new_level: int)

## The alarm reached GameState.MAX_ALARM. game_lost(&"detected") follows at once.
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

# --- Lives (added with the 64 px / lives contract) --------------------------

## Detections are lives. The count changed (0 .. GameState.max_detections).
## Emitted by GameState together with alarm_changed. 3 = game_lost(&"detected").
signal detections_changed(detections: int)

## An extra life pickup was taken (fact, area A). GameState removes one detection.
signal extra_life_collected

@warning_ignore_restore("unused_signal")
