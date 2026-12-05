class_name PaymentClient
extends Node
## STUB (step 0 of docs/payten/plan/PLAN.md). Part B fills in the bodies; the signals, names, arguments,
## return types, constants and exports below are the contract with part C (docs/payten/plan/UGOVOR.md,
## section 7) and must not change.
##
## Talks to our payment server (server/, part A) over HTTP: the catalog, creating an order, opening the
## browser on the payment page, polling the order until it is paid, and the list of unlocked maps.
## Add it to the tree before calling anything (it uses HTTPRequest children).

const STATUS_PENDING: String = "pending"
const STATUS_PAID: String = "paid"
const STATUS_FAILED: String = "failed"
const STATUS_EXPIRED: String = "expired"
## Client side only: polling stopped after `poll_timeout` seconds without an answer that ends the order.
const STATUS_TIMEOUT: String = "timeout"

## Client side error codes (request_failed); the server's own codes are listed in UGOVOR.md, section 4.
const ERROR_SERVER_UNREACHABLE: String = "server_unreachable"
const ERROR_BAD_RESPONSE: String = "bad_response"

## GET /api/v1/catalog answered. products: Array of Dictionary {product_id, map_id, title, amount, currency};
## charities: Array of Dictionary {charity_id, title}.
@warning_ignore("unused_signal")
signal catalog_loaded(products: Array, charities: Array)
## An order exists and the browser was opened (unless open_browser is false) on pay_url.
@warning_ignore("unused_signal")
signal purchase_started(order_id: String, pay_url: String)
## The order ended: status is STATUS_PAID, STATUS_FAILED, STATUS_EXPIRED or STATUS_TIMEOUT.
## On STATUS_PAID PaymentStore already has the map. Not emitted after cancel_purchase().
@warning_ignore("unused_signal")
signal purchase_finished(order_id: String, map_id: String, status: String)
## fetch_catalog() or start_purchase() could not be done. error_code: a server code or ERROR_*.
@warning_ignore("unused_signal")
signal request_failed(error_code: String, message: String)
## refresh_unlocks() got the server's list (PaymentStore already has it). Nothing is emitted on failure.
@warning_ignore("unused_signal")
signal unlocks_refreshed(map_ids: PackedStringArray)

## Tests set this to false: start_purchase() does not call OS.shell_open().
@export var open_browser: bool = true
## Seconds between two GET /api/v1/orders/{id} while an order is pending.
@export var poll_interval: float = 2.0
## Seconds after which polling stops with STATUS_TIMEOUT.
@export var poll_timeout: float = 900.0
## Seconds one HTTP request may take.
@export var request_timeout: float = 10.0
## Tests: another server ("" = PaymentStore.get_server_url()).
@export var server_url: String = ""


## GET /api/v1/catalog -> catalog_loaded or request_failed.
func fetch_catalog() -> void:
	pass


## POST /api/v1/orders, then open the browser on pay_url and poll -> purchase_started, then
## purchase_finished; or request_failed. A 409 already_unlocked ends as purchase_finished(..., STATUS_PAID).
func start_purchase(_product_id: String, _charity_id: String) -> void:
	pass


## Poll the pending order now (the "CHECK NOW" button).
func check_now() -> void:
	pass


## Open the browser on the pending order's pay_url again.
func reopen_browser() -> void:
	pass


## Stop polling the pending order (the order itself stays on the server).
func cancel_purchase() -> void:
	pass


## GET /api/v1/unlocks -> PaymentStore.set_unlocked_maps + unlocks_refreshed. Silent on failure.
func refresh_unlocks() -> void:
	pass


## True while an order is being created or polled.
func is_busy() -> bool:
	return false


## The order being polled ("" when none).
func get_pending_order_id() -> String:
	return ""


## The server's message for the last finished or failed order ("" when none), e.g. "Declined".
func get_last_message() -> String:
	return ""
