class_name Roles
extends RefCounted
## The two player roles. Use these constants, never string literals.

const PANTHER: StringName = &"panther"
const CLOUSEAU: StringName = &"clouseau"
const ALL: Array[StringName] = [PANTHER, CLOUSEAU]


static func other(role: StringName) -> StringName:
	return CLOUSEAU if role == PANTHER else PANTHER


static func display_name(role: StringName) -> String:
	return "Pink Panther" if role == PANTHER else "Inspector Clouseau"
