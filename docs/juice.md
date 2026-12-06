# Game feel ("juice") in Pink Heist MP

"Juice" is feedback that does not change the rules, only how an action feels: the screen answers every input and
every big moment. Code: `scripts/world/game_feel.gd` (`GameFeel`, listens to the match), `scripts/world/game_camera.gd`
(shake / zoom / kick / tilt), `scripts/world/screen_fx.gd` + `assets/shaders/screen_fx.gdshader` (full-screen effects),
`scripts/world/dust_puff.gd`, `scripts/ui/ability_slot_view.gd` (slot squish / pop). Test: `tests/juice_test.tscn`.

## Sources and the techniques taken from them

- Jan Willem Nijman (Vlambeer), "The art of screenshake" (INDIGO 2013): many small effects that add up; screen shake,
  camera kick / lead in the direction of an action, permanence (things that stay), big moments that feel big.
  [Game Developer summary](https://gamedeveloper.com/design/vlambeer-co-founder-shares-advice-on-building-better-action-games)
- Martin Jonasson and Petri Purho, "Juice it or lose it" (GDC Europe 2012): tweening, squash and stretch, particles,
  flashes, every event answered. (an overview of these ideas: [GameAnalytics, squeezing more juice](https://www.gameanalytics.com/blog/squeezing-more-juice-out-of-your-game-design))
- Squirrel Eiserloh, "Juicing your cameras with math" (GDC 2016): **trauma** (0..1) that decays; shake = trauma squared,
  driven by smooth noise, with a small rotation too. Small hits stay small, big hits stack.
- Short guides: shake 0.1-0.3 s, do not overuse it; squash buttons when pressed.
  [itch.io: making a game feel juicy](https://itch.io/blog/1059831/making-a-game-feel-juicy-with-simple-effects),
  [Game Developer: 6 mistakes that drain the juice](https://gamedeveloper.com/design/6-mistakes-that-ll-drain-the-juice-out-of-your-game)
- Godot specifics: Camera2D offset decay shake ([DEV: screen shake and hit stop](https://dev.to/saltmire/godot-4-screen-shake-and-hit-stop-in-one-script-11eh)),
  a full-screen `hint_screen_texture` shader on a CanvasLayer for aberration / blur
  ([godotshaders: chromatic aberration](https://godotshaders.com/shader/just-chromatic-aberration/)).

## What is in the game (and why it fits)

| Moment | Whose screen | Effect |
|---|---|---|
| Clouseau's **Speed Up** (I) | Clouseau | zoom punch in, then a wider view (0.88x) with anime speed lines and a slight color split while it runs |
| Panther's **Painted Door** (P) | Panther | the world melts into pink (blur + wobble + tint) while he paints; out of the exit door: hard camera cut, pink blur flash that clears, zoom punch |
| Painted Door exit | Clouseau | a small shake: something happened behind him |
| **Paint slip** | Clouseau | the view rocks (tilt), pink edges, a little blur, shake; the Panther's screen gets a small "gotcha" punch |
| Paint throw | Panther | recoil kick + small shake |
| **Lasso** throw / hit | Clouseau / Panther | the view follows the throw; a hit shakes the Panther's screen with a color split and red edges, Clouseau gets a punch |
| Scissors cut the Lasso | both | white flash, shake, punch |
| **Diamond taken** | both | big shake, zoom punch, color split, white flash (with the alarm) |
| Blackout on / off | both | shake and color split / a white flash when the lights come back |
| Laser hit / security camera | Panther | red flash and shake / red edge pulse |
| Clouseau close and in sight | Panther | a dark red vignette that beats faster the closer he is (tension) |
| Last 30 s | both | a red heartbeat at the screen edges once a second, stronger toward the end |
| Roll / slide | everyone sees the dust; the roller's screen leads | dust puff at the feet, camera kick forward |
| "GO!" | both | zoom punch |
| Caught | both | white flash (the catch animation shakes) |
| HUD slots | own | squish when used, pop + white flash when the cooldown is over |

## Rules we kept

- **Visual and local only.** Built from events every peer already has (effects, synced `anim`, world objects), so the
  network sends nothing new.
- **One screen per reaction** (`LocalView.view_role`). A view switch (Tab) clears what is running.
- **No time-scale hit-stop:** `Engine.time_scale` would slow the owner-authoritative movement and the host's timer.
- **Can be turned down:** `godot -- juice=0.5`, off with `godot -- nojuice` (motion sensitivity).
- **Idle costs nothing:** the full-screen shader is hidden while every channel is 0.

## More ideas (not built)

- Footstep dust while running, sparks when a door slams, paper flying from the paintings when Clouseau dives.
- Short slow motion in the end animations only (they are visual, but the network timer must not slow).
- Sound pitch variation per play (`SfxPlayer`), a whoosh with the Speed Up lines.
- A "near miss" flash when Clouseau's catch reach passes within a few px of the Panther.
