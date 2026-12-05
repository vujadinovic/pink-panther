class_name PaymentStore
extends RefCounted
## STUB (step 0 of docs/payten/plan/PLAN.md). Part B fills in the bodies; the names, arguments,
## return types and constants below are the contract with part C (docs/payten/plan/UGOVOR.md, section 7)
## and must not change.
##
## What this computer knows about payments: its customer id, the payment server's address and the maps
## the server said are unlocked (a cache in user://payments.cfg). The server decides; this is only its
## last answer, so the game also works while the server is down.

const FILE_PATH: String = "user://payments.cfg"
const DEFAULT_SERVER_URL: String = "http://127.0.0.1:8765"
## Command line after `--`: `pay_server=http://192.168.1.10:8765` picks another server.
const CMDLINE_SERVER_PREFIX: String = "pay_server="

## Tests set this to false: nothing is read from or written to FILE_PATH, the state lives in memory only.
static var persist: bool = true


## This computer's customer id: 32 lowercase hex characters, made once and saved.
static func get_customer_id() -> String:
	return ""


## The server's base URL, without a trailing slash: command line, then FILE_PATH, then DEFAULT_SERVER_URL.
static func get_server_url() -> String:
	return DEFAULT_SERVER_URL


## True when the server said this map is unlocked on this computer (cached).
static func is_unlocked(_map_id: String) -> bool:
	return false


## Every unlocked map id (cached).
static func get_unlocked_maps() -> PackedStringArray:
	return PackedStringArray()


## Add one map (a paid order). Saves when `persist`.
static func mark_unlocked(_map_id: String) -> void:
	pass


## Replace the whole list with the server's answer. Saves when `persist`.
static func set_unlocked_maps(_map_ids: PackedStringArray) -> void:
	pass


## Tests: forget everything in memory (the next call starts empty, or reads FILE_PATH again when `persist`).
static func reset_memory() -> void:
	pass
