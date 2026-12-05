# Agent report: strict-warnings cleanup (branch agent/strict-cleanup, base 18339d4)

## Warning counts (strict mode, `tools/strict_warnings.cfg`)
Godot reports only the first warning per script, and a failed dependency hides others, so counts are of
"scripts failing to compile". All 135 `.gd` files in scripts/, tests/, tools/ were loaded with autoloads present.

| Folder | Before | After |
|---|---|---|
| scripts/ | 8 | 0 |
| tests/ | 1 | 0 |
| tools/ | 3 files (5 warnings) | 0 |
| frozen files | 0 | 0 |

Fixes (no behaviour change): `paint_throw_fx.gd` (variable `u` declared twice), `music_player.gd` (local `stream`
shadowed AudioStreamPlayer.stream), `alarm_overlay.gd` (loop var `layer`), `roll_cooldown_view.gd` (removed unused
`_last_wait`), `top_bar_view.gd` (local `size` -> `font_size`), `catch_animation.gd` / `cutscene_actor.gd` /
`diamond_pickup_fx.gd` (parameter `hidden` -> `do_hide`), `tests/end_anim_test.gd` (needless `await`),
`tools/analyze_map.gd`, `tools/generate_museum.gd` (integer division, `@warning_ignore`), `tools/setup_project.gd`
(ternary types).

## analyze_map.gd
Constants now 342 / 324 px/s (carry 0.85x). Run on museum: works (Panther 24.7 s, Clouseau 26.1 s to the diamond;
0 chokepoint doors). CLAUDE.md Maps sentence updated and the Known issues line removed. They still are hard-coded
copies of `max_speed` in `panther.gd` / `clouseau.gd`.

## Dead code (NOT deleted; evidence = reference graph over .gd/.tscn/.tres/project.godot)
- `scripts/abilities/panther/dash_ability.gd` + `scenes/abilities/panther/dash.tscn`: referenced by nothing but each
  other (CLAUDE.md: unused example).
- `scripts/ui/end_banner.gd` (`EndBanner`): only mentioned in comments of `match_hud.gd` (CLAUDE.md: unused fallback).
  (The node name "EndBanner" is still used for D1/D2 banners; that is just a string.)
- `scripts/net/session/main_menu.gd` + `scenes/net/main_menu.tscn`: loaded only as `FALLBACK_MENU` in
  `menu_router.gd`; deliberate fallback.
- `scripts/abilities/clouseau/net_ability.gd`, `net_projectile.gd`, scenes `net.tscn`, `net_projectile.tscn`: only
  `tests/abil_c/` uses them (deliberate, CLAUDE.md).
- Maps in `scenes/world/maps/*.tscn` have no static reference; found by directory scan in `MapCatalog` (not dead).
- `scenes/characters/anim_preview.tscn`, `character_test.tscn` (+ scripts): dev tools / tests.
- Functions with no caller anywhere (scripts, tests, tools, scenes): `ABTest.get_session_id`, `ABTest.get_install_id`
  (`scripts/ab/ab_test.gd`), `LocalView.get_opponent_role` (frozen, documented API), `Character.play_action_anim`
  (frozen, documented API), `Diamond.get_pickup_area` (`scripts/world/diamond.gd`).
- `draw_util.gd` has only one static function and it is used.

## Latent bugs
Reviewed awaits (only in `net.gd`, on the autoload, safe), signal connections (autoload `_ready` or per-match
nodes; no double connect found), `current_scene` use. Nothing certain enough to change. Nothing fixed.

## Pending additions (frozen files)
None: no warnings in frozen files.

## Final tests (all on this branch, normal mode, after the changes)
main 10 s run (0 ERROR lines), smoke, anim preview, ABIL-C, series, scissors, paint_spill, painted_door,
end_anim, diamond_guard, menu_design1/2, ab_test, paywall, player_profile, museum, small_maps, winding_maps,
music, payment_client: all PASS. Baseline (untouched base) also all PASS. `net_test` was NOT run (rule 5).
Strict-mode compile of all 135 scripts: clean.

## Notes
The scratchpad dir was shared with another agent that overwrote my first verify script; I moved to a private subdir.
override.cfg was never committed (git-ignored, removed).
