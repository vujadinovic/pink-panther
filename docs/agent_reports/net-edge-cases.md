# Agent report: network edge cases (branch `agent/net-edge-cases`)

Date: 2026-12-05. Base: `main` 18339d4. Worktree:
`/home/fanste/Documents/GameJam/.claude/worktrees/agent-af420a85147ca115d`. Nothing was pushed or merged.

## Summary

- New test `tests/net1/net_edge_test.tscn`: **18 network edge-case scenarios**, each one a real host process and a real
  client process (a third process in one scenario) over 127.0.0.1.
- It found **5 bugs** in `scripts/autoload/net.gd`. All are fixed in one small commit (`5a32b59`, +33 lines, no line
  removed). Each bug was reproduced on the untouched base first.
- No frozen file was changed. `net_sync.gd`, `server/` and `scripts/payments/` were not changed.
- `CLAUDE.md`: only the two lines I was allowed to change (the "host leaving is not in a test" sentence and the "More
  tests" list).

## Commits

| Commit | What |
|---|---|
| `33d525b` | `tests/net1/net_edge_test.{gd,tscn}`: the harness and the first 13 scenarios |
| `5a32b59` | `scripts/autoload/net.gd`: the fixes (details below) |
| `3f0ee2d` | test: countdown leaves, lossy UDP relay, secret exit checked on screen too |
| `2075740` | test: host MAIN MENU during the next-round load, a third computer joining |
| (last commit) | `CLAUDE.md` lines, this report |

## How to run

```bash
godot --headless res://tests/net1/net_edge_test.tscn                       # all 18, about 6-7 min, ends "NET EDGE TEST: PASS"
godot --headless res://tests/net1/net_edge_test.tscn -- list               # the scenario names
godot --headless res://tests/net1/net_edge_test.tscn -- only=lossy_link    # one scenario
```

How it works: the process you start is only the **orchestrator**. For every scenario it starts a host and a client
process (the same scene with `-- edge_role=host|client scenario=<name> port=<port>`). Every scenario has its own UDP
port, 7790 + its index (7790-7807), so it never uses 7777 or the net test's 17777, and a slow exit cannot block the next
scenario. Each process writes its own log, `user://net_edge_<scenario>_<host|client|intruder>.log` (on Linux:
`~/.local/share/godot/app_userdata/Pink Heist MP/`). The two processes sync with a small RPC on the test node
(`_rpc_flag`). Afterwards the orchestrator reads both logs:

- `EDGE FAIL: ...` (a side's own check) fails the scenario.
- **Any line with `ERROR`** (SCRIPT ERROR, USER ERROR, engine errors such as "Node not found") fails it. There is one
  exception: `N resources still in use at exit`. Every Godot test in this repo prints it when it quits, also on the
  base, so the orchestrator only reports it.
- `EDGE STATE <tag> {json}` lines that both sides print with the same tag must agree: round, series map id, map scene
  actually loaded, score, series winner, finished, active. The roles must be opposite.
- Each side must print `EDGE DONE`. A side that crashed, got stuck or hit its 140 s watchdog never does. The only
  exception is a host that the scenario kills on purpose.

## Scenarios (all PASS on the branch)

| Scenario | What happens | Checks |
|---|---|---|
| `host_leaves_playing` | host calls `Net.leave()` mid-match | client: "The host left.", the menu is open, no match / characters / cutscene stand-ins, offline peer, series stopped, back in local mode (authority, Tab), **MatchState not still PLAYING, no `match_ended` in the menu for 8 s** (the host first sets a 6 s timer so a ticking ghost match would end), orphan node count (0 every time) |
| `host_quits_playing` | the host's game quits mid-match (window closed) | the same |
| `host_killed_playing` | host process gets SIGKILL (crash, cable pulled, no goodbye packet) | the same; the client noticed it after the ENet timeout, **18-42 s** (varies per run) |
| `host_leaves_countdown` | host quits during 3, 2, 1 | the same |
| `host_leaves_cutscene` | host quits 0.8 s into the escape animation | the same + the animation and its stand-ins were running when it happened |
| `host_leaves_catch_cutscene` | the same during the catch animation | the same |
| `host_leaves_endscreen` | host presses the real MAIN MENU button on the end screen between rounds | host back in the menu; client as above |
| `client_leaves_playing` | client quits mid-match | host: `disconnect` win for the host's role, series `aborted`, `session_ended(peer_left)`, waits for a new player, NEXT ROUND hidden, MAIN MENU shown, the series director does not count down, no new round after 10 s, MAIN MENU works |
| `client_leaves_countdown` | client quits during 3, 2, 1 | the same |
| `client_leaves_endscreen` | client presses MAIN MENU on the end screen, then **joins the same host again** | host: series aborted, NEXT ROUND hidden; the rejoin starts a new series (round 1, 0-0, same roles) on both computers |
| `client_leaves_during_load` | host presses NEXT ROUND as the client quits | host is not stuck: it stays on an end screen with MAIN MENU |
| `host_menu_during_load` | host presses NEXT ROUND, then MAIN MENU 3 frames later | host ends in the menu and stays there; client gets "The host left." |
| `rematch_during_cutscene` | `Net.request_rematch()` twice in one frame during the escape animation and again 3 frames later; then in round 2 the real NEXT ROUND button `pressed` twice in one frame and once more a frame later | exactly one match loaded each time (`match_registered` count), round 2 and 3 on both computers with swapped roles, the same map (series id and the loaded scene), the same score |
| `multi_round` | 5 rounds plus a new series: next round by button, by the 9 s series timer, by `request_rematch()`, by button, then NEW SERIES; R1-R4 the Panther wins (1-0, 1-1, 2-1, 2-2), in R5 Clouseau (the client) wins twice in a row | every round on both: roles swap, own character locally controlled, view = own role, map ids and loaded scenes match, no map repeats, score after every round, series winner, NEW SERIES resets to round 1, 0-0, first role |
| `secret_exit` | round 1: host Panther takes the diamond (Random exit mode), effects on both sides for more snapshots, escape; round 2: roles swapped, diamond taken again | Clouseau's computer (client) checked **every frame and every `active_exit_changed`** until the end: `active_exit_id` stays -1, `rng_seed` stays 0, `get_active_exit_for()` returns -1, and no exit mat is drawn as active. After the end the exit may be shown (by design). Round 2: the Panther's computer (client) has the exact exit the host picked and draws it; the host's Clouseau view does not draw it |
| `lag_spikes` | both processes freeze 50-300 ms every 23 / 37 physics frames; the client freezes 1.5 s exactly as the round ends while the host presses NEXT ROUND (longer than `Net.STOP_SYNC_TIMEOUT`) | no errors, round 2 starts on both with matching state |
| `lossy_link` | the client talks to the host through a UDP relay in the orchestrator that **drops 8 % of packets each way and holds the rest 20-80 ms** (jitter, reordering). Typical run: about 8500 packets relayed, 735 dropped, ping 115-160 ms | movement both ways, a forwarded effect comes back in a snapshot, the Lasso world object appears on the host, end + escape animation, NEXT ROUND, round 2 with matching state, no errors |
| `third_player_joins` | a third process joins while a match runs | it is refused ("Could not connect", ENet MAX_CLIENTS 1), the host keeps one peer, the match runs on |

Item 7 of the task (latency / packet loss) did not need any change to the game: the relay is test code only.

## Bugs found and fixed (`5a32b59`, `scripts/autoload/net.gd`)

### 1. The client's match goes on as a "ghost" in the menu after the host left (phantom `match_ended`)

- Repro: `-- only=host_leaves_playing` (also `host_quits_playing`, `host_killed_playing`, `host_leaves_countdown`) on the
  base code.
- Log (client): `EDGE FAIL: BUG: the dead match ended by itself 1 time(s) while the menu was open (reason time_up):
  MatchState kept ticking`. In the countdown case: `BUG: MatchState is still in phase 2 (PLAYING/COUNTDOWN) in the menu`.
- Cause: `_on_server_disconnected` calls `leave()`. `leave()` calls `NetSync.end_session()`, and that makes this
  computer the authority again. Nobody resets `MatchState`, so it stays in COUNTDOWN / PLAYING and its `_process` keeps
  counting down **while the menu is open**. When the timer reaches 0 (up to 4 minutes later), the authority emits
  `match_ended(clouseau, time_up)` for a match that does not exist any more. `ABTelemetry` writes it to the A/B log as a
  real `match_ended` event (with `won` = null), so it corrupts the A/B data.
- Fix: in `_on_server_disconnected`, if a match was open, call `MatchState.reset()` (back to IDLE) right after
  `leave()`. Its signals only reach the old match scene, which is freed in the same frame. Only the client side is
  touched.

### 2. A client that joins again gets the old match's characters ("Node not found: Match/CharacterSpawner")

- Repro: `-- only=client_leaves_endscreen` on the base code: the client presses MAIN MENU on the end screen and joins
  again. The host is still on the old match's end screen, as designed.
- Log (client):
  ```
  ERROR: Node not found: "Match/CharacterSpawner" (relative to "/root").
  ERROR: Parameter "node" is null.
  ERROR: ID 2 not found in cache of peer 1.
  ERROR: Parameter "spawner" is null.
  ERROR: Condition "!pinfo.recv_nodes.has(net_id)" is true. Returning: ERR_UNAUTHORIZED
  ```
- Cause: Godot's scene replication sends every node that the host's `MultiplayerSpawner` spawned to a new peer **as
  soon as it connects**, before our `_on_peer_connected` runs, together with their synchronizer data. The new client
  is still in its menu, so it has no `Match/CharacterSpawner`. The same happens when the client quit mid-match and
  joins again. The game recovered once the new match loaded, but the errors are real and the menu got spawn messages.
- Fix: when the client leaves, `_on_peer_disconnected` calls the new `_hide_characters_from_peers()`. It sets
  `public_visibility = false` on every character's `NetSync` synchronizer. The client already does the same in
  `_rpc_stop_sync`. Godot's spawn visibility counts only the synchronizers that this peer **owns**. The departed
  client's Clouseau synchronizer is owned by the departed client, so the host first takes it over
  (`set_multiplayer_authority(1, false)`, on the synchronizer only; the character keeps its owner, and nobody drives
  it any more). With only the visibility change, one error remained. With the takeover, there are none. The next
  match makes fresh characters, so nothing else is affected.

### 3. A client leaving on the end screen did not end the series

- Repro: `client_leaves_endscreen` on the base code. Log (host): `BUG: the client left on the end screen but the
  series is not aborted (the HUD counts down to round 2)`.
- Cause: only a leave before the end goes through `request_end(..., disconnect)`, which marks the series `aborted`.
  After the round has ended, `MatchSeries` stayed "running", so the SeriesHud kept showing "Round 2 (roles swapped,
  new map) in N s", a round that can never start. CLAUDE.md says "A player leaving ends the series".
- Fix: in `_on_peer_disconnected`, if the match had already ended and the series is not finished, set
  `MatchSeries.aborted = true`. The HUD then shows "GAME OVER: THE OTHER PLAYER LEFT".

### 4. The host is stuck in an empty match when the client leaves while the next round loads

- Repro: `client_leaves_during_load` on the base code (time-up end, host presses NEXT ROUND 2 frames later, the client
  quits as it sees the end).
- Log (host): `BUG: host stuck in an empty match without NetOverlay (no MAIN MENU button) after the client left during
  the load (phase 0, 0 characters)`.
- Cause: `_load_match()` waits up to 1.15 s for the client to stop syncing. If the client disconnects during that wait,
  the host still changes to a new match scene. The session state is now HOSTING (not IN_SESSION), so
  `_on_match_registered` adds no spawner and no NetOverlay, and `Match` does not start a local game because the host is
  still networked. The result is an empty map with no button: the only way out is to close the game.
- Fix: after the wait, if `_client_id == 0`, set `_loading = false` and return. The host stays on the old end screen,
  which shows MAIN MENU and "GAME OVER: THE OTHER PLAYER LEFT" (fix 3), and waits for a new player.

### 5. MAIN MENU right after NEXT ROUND sent the host into a local match (same fix as 4)

- Repro: `host_menu_during_load` on the base code (NEXT ROUND button, then MAIN MENU 3 frames later).
- Log (host): `ERROR: Condition "!is_inside_tree()" is true. at: grab_focus`, then
  `BUG: the host left the menu again (current scene: Match (res://scenes/match/match.tscn)): the cancelled load went on`.
- Cause: `go_to_menu()` → `leave()` while `_load_match()` waits. After the wait the coroutine changed the scene to the
  match. The host was offline by then, so `Match` started a **local** game on top of the menu.
- Fix: the guard from fix 4 (`leave()` sets `_client_id = 0`).

Verification of the fixes: before the commit, the whole verify set from CLAUDE.md passed (10 s main run with
`-- ab_off` without errors, smoke, anim preview, ABIL-C, series), and so did `net_test` and all scenarios. The results
after the last commit are below.

## Not fixed (and why)

1. **A crashed host is noticed only after 18-42 s** (`host_killed_playing`). This is ENet's default peer timeout
   (`ENetPacketPeer.set_timeout`, up to 30 s plus its retries). Until then the client plays on alone with a frozen
   Panther and gets no message. This is not a bug, so I did not change it. Suggestion for NET-1: after the connection,
   call `(multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(1).set_timeout(32, 3000, 8000)` on the client
   (and for the client peer on the host). Then a dead peer is found in at most about 8 s. A Wi-Fi hiccup longer than
   that would end the match, so the team should choose the number.
2. **A remaining one-frame race in `_load_match`.** If the client disconnects in the 2 frames between the host's
   `change_scene_to_file(MATCH_SCENE)` and the new match's `_on_match_registered`, the host gets the same empty match
   as in bug 4. I could not hit this window on purpose (it is about 1-2 frames). A full fix would make
   `_on_match_registered` add the NetOverlay also in the HOSTING state, or send a host without a client back to the
   menu. That is a bigger change to the handshake, so I left it.
3. **`Net.request_rematch()` has no phase check.** If it is called while the new round is in IDLE / COUNTDOWN / PLAYING,
   `MatchSeries.prepare_next_round()` does nothing (`round_done` is false) and `_load_match()` reloads **the same
   round**. No UI can reach this: the button exists only on the end screen, the series timer only runs after the end,
   and `_loading` blocks double presses. That is why I only document it. A one-line guard would be
   `if MatchState.phase != MatchTypes.Phase.ENDED: return` in `request_rematch()`.
4. **When the host plays Clouseau (every second round), the host's computer has the secret exit in memory.** This
   comes from the design: the host judges the exit, so `MatchState.active_exit_id` is set there. The test checks that
   nothing on screen shows it (`get_active_exit_for(Clouseau)` = -1, no exit mat drawn active, the HUD pointer is
   Panther-only). Only a dedicated server or a "Panther's computer picks the exit" protocol would remove it. The
   snapshot to a Clouseau client never contains it (checked every frame).
5. **Small side effect of bug 4's situation:** `MatchSeries.prepare_next_round()` has already run when the client
   leaves during the load (the round number goes up, and `MapCatalog.selected_id` is the next map). If a new client
   then joins **without** the host going to the menu first, the new series starts on that next map instead of the
   menu's map. MAIN MENU puts the first map back (`go_to_menu`). This is harmless, so it is only noted here.
6. **A/B telemetry on the client when the host leaves mid-match:** the client logs `match_started` and never
   `match_ended`. Before the fix it logged a fake `time_up` end minutes later, which was worse. Whether the client
   should log a `disconnect` end is a data decision for the LEAD (`scripts/ab/`), so I did not decide it.
7. **`MREZA_VODIC.txt`** (NET-1's file) still says that the host leaving is not tested. I was not allowed to edit it.
   The current statement is in CLAUDE.md.
8. Every Godot run in this repo (also on the base) ends with `WARNING: N ObjectDB instances were leaked at exit` and
   `ERROR: N resources still in use at exit`. This is noise at exit, not from this work. The orchestrator reports it
   but does not fail on it. After returning to the menu, the orphan node count was **0** in every host-left scenario.

## Pending additions (frozen files)

None needed. All fixes are in `net.gd` (NET-1). They use `MatchState.reset()` and `MatchSeries.aborted`, which
already exist.

## Notes for whoever runs this next

- Each scenario starts 2-3 Godot processes. The whole suite takes about 6-7 minutes. Run it alone, not in parallel
  with `net_test` or other heavy tests, because timing-sensitive scenarios (the series timer, the ENet timeout) get
  slower under load.
- A scenario that fails prints the absolute path of the log of the side that failed. Use
  `-- only=<name>` to repeat it.
- The scratch folder on this machine is shared with other agents; my helper scripts were in
  `/tmp/claude-1000/s/837466071894/scratchpad/netedge/` (they are not needed to run the test).

## Final test results

Last run on the branch at `2075740` (game code as in `5a32b59`). The commit after it changes only CLAUDE.md and this
report.

| Command | Result |
|---|---|
| `godot --headless --quit-after 600 -- ab_off` | no errors |
| `godot --headless res://tests/smoke_test.tscn` | SMOKE TEST: PASS |
| `godot --headless --fixed-fps 60 res://scenes/characters/anim_preview.tscn -- autotest` | ANIM PREVIEW: PASS |
| `godot --headless --fixed-fps 60 res://tests/abil_c/abil_c_test.tscn` | ABIL-C TEST: PASS |
| `godot --headless res://tests/series_test.tscn` | SERIES TEST: PASS |
| `godot --headless res://tests/net1/net_test.tscn` | NET TEST: PASS |
| `godot --headless res://tests/net1/net_edge_test.tscn` | NET EDGE TEST: PASS (18 / 18, 367 s) |

Apart from the known "resources still in use at exit" line, no log has an `ERROR`. On the base (18339d4) the same
verify set also passed, with the same exit noise. On the base, the edge test fails `host_leaves_playing`,
`host_leaves_countdown`, `client_leaves_endscreen`, `client_leaves_during_load` and `host_menu_during_load` (bugs 1-5
above). `host_quits_playing` and `host_killed_playing` were not cleanly re-run on the base. They go through the same
`_on_server_disconnected` path as bug 1, so they should fail there too. No Godot process started by this work was left running.
