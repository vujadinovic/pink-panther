class_name MatchTypes
extends RefCounted
## Enums and constants shared by MatchState, Match, HUD and network code.

enum Phase { IDLE, COUNTDOWN, PLAYING, ENDED }
enum ExitMode { FIXED, RANDOM }

const REASON_CAUGHT: StringName = &"caught"        ## Clouseau touched the Panther.
const REASON_TIME_UP: StringName = &"time_up"      ## The match timer ran out.
const REASON_ESCAPED: StringName = &"escaped"      ## The Panther reached the active exit with the diamond.
const REASON_DISCONNECT: StringName = &"disconnect" ## The other peer left (NET-1).

## Effect parameter keys understood by the foundation (see MatchState.request_effect).
const PARAM_SPEED_MULT: StringName = &"speed_mult"   ## float, multiplies max speed
const PARAM_ROOTED: StringName = &"rooted"           ## bool, cannot move
const PARAM_SILENCED: StringName = &"silenced"       ## bool, cannot use abilities
const PARAM_REVEALED: StringName = &"revealed"       ## bool, visible to the opponent through walls
const PARAM_INVISIBLE: StringName = &"invisible"     ## bool, hidden from the opponent even in sight
const PARAM_UNCATCHABLE: StringName = &"uncatchable" ## bool, a touch does not catch
const PARAM_VISION_TILES: StringName = &"vision_tiles" ## float, sight radius in tiles (the smallest active one wins)
