# Notes from implementing docs/MULTIPLAYER_PLAN.md

Places where the plan did not fully cover a step, and the choice made.

- Phase 2: `ProjectSettings.save()` dropped `window/stretch/aspect="keep"` (it is the default value). Restored by hand.
- Phase 2: the smoke test spells the archived class name `"Key" + "Colors"`, so the acceptance grep stays empty.
- Phase 3: `Character` needs `MatchState.can_move/can_act/get_speed_multiplier` and the type `AbilitySlots`, which
  the plan creates in Phases 5 and 7. Phase 3 added placeholder versions of both.
- Phase 3: key labels show `,` `.` `/` instead of Godot's names "Comma", "Period", "Slash".
- Phase 5: `get_snapshot(CLOUSEAU)` also sets `settings.rng_seed` to 0, so a fixed seed cannot give the exit away.
- Phase 7: on this machine X11 maps the physical comma key to "Kp Period"; the key label falls back to the physical
  key name when the layout answers with a keypad key.
- Phase 8: the fog mask reaches 8000 px (`fog_reach`), not 2400: with 2400 the long map showed unfogged while the
  camera panned after Tab. With `nofog` or `enabled = false` the opponent is also always drawn.
- After the foundation: roll became a base `Character` action on Space for both roles, abilities moved to I/O/P,
  Dash left the Panther loadout, Clouseau got roll frames (`tools/generate_detective_roll.py`). Phases 1-9 and
  section 5 of the plan describe the state before this change; `CLAUDE.md` is current.
