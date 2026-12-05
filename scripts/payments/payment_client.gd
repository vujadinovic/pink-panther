class_name PaymentClient
extends Node
## Talks to our payment server (server/, part A) over HTTP: the catalog, creating an order, opening the
## browser on the payment page, polling the order until it is paid, and the list of unlocked maps.
## Add it to the tree before calling anything (it uses HTTPRequest children).
## Contract with the server and the menus (part C): docs/payten/plan/UGOVOR.md, sections 4 and 7.
##
## The server's address is PaymentStore.get_server_url() (`godot -- pay_server=http://192.168.1.10:8765`
## or `server_url` in user://payments.cfg); the `server_url` export overrides it (tests).
## A server that is down is a normal case: nothing here calls push_error / push_warning.

const STATUS_PENDING: String = "pending"
const STATUS_PAID: String = "paid"
const STATUS_FAILED: String = "failed"
const STATUS_EXPIRED: String = "expired"
## Client side only: polling stopped after `poll_timeout` seconds without an answer that ends the order.
const STATUS_TIMEOUT: String = "timeout"

## Client side error codes (request_failed); the server's own codes are listed in UGOVOR.md, section 4.
const ERROR_SERVER_UNREACHABLE: String = "server_unreachable"
const ERROR_BAD_RESPONSE: String = "bad_response"
const _API: String = "/api/v1"
const _ERROR_ALREADY_UNLOCKED: String = "already_unlocked"

## GET /api/v1/catalog answered. products: Array of Dictionary {product_id, map_id, title, amount, currency};
## charities: Array of Dictionary {charity_id, title}.
signal catalog_loaded(products: Array, charities: Array)
## An order exists and the browser was opened (unless open_browser is false) on pay_url.
signal purchase_started(order_id: String, pay_url: String)
## The order ended: status is STATUS_PAID, STATUS_FAILED, STATUS_EXPIRED or STATUS_TIMEOUT.
## On STATUS_PAID PaymentStore already has the map. Not emitted after cancel_purchase().
signal purchase_finished(order_id: String, map_id: String, status: String)
## fetch_catalog() or start_purchase() could not be done. error_code: a server code or ERROR_*.
signal request_failed(error_code: String, message: String)
## refresh_unlocks() got the server's list (PaymentStore already has it). Nothing is emitted on failure.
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

var _busy: bool = false
## Goes up when a purchase starts or ends: an answer that arrives for an older number is dropped.
var _purchase_serial: int = 0
## The order being polled ("" while none, also while the order is still being created).
var _order_id: String = ""
var _map_id: String = ""
var _pay_url: String = ""
var _last_message: String = ""
var _poll_in_flight: bool = false
var _polling_since_ms: int = 0
var _last_poll_ms: int = 0
## product_id -> map_id from the last catalog (a 409 answer does not name the map).
var _product_maps: Dictionary = {}


func _process(_delta: float) -> void:
	if _order_id == "" or _poll_in_flight:
		return
	var now: int = Time.get_ticks_msec()
	if now - _polling_since_ms >= int(poll_timeout * 1000.0):
		_finish_purchase(STATUS_TIMEOUT)
	elif now - _last_poll_ms >= int(poll_interval * 1000.0):
		_poll()


## GET /api/v1/catalog -> catalog_loaded or request_failed.
func fetch_catalog() -> void:
	var reply: Dictionary = await _request_catalog()
	if reply["ok"]:
		var body: Dictionary = reply["body"]
		var products: Array = body["products"]
		var charities: Array = body["charities"]
		catalog_loaded.emit(products, charities)
	else:
		_fail(reply)


## POST /api/v1/orders, then open the browser on pay_url and poll -> purchase_started, then
## purchase_finished; or request_failed. A 409 already_unlocked ends as purchase_finished(..., STATUS_PAID).
func start_purchase(product_id: String, charity_id: String) -> void:
	if _busy:
		return
	_busy = true
	_purchase_serial += 1
	var serial: int = _purchase_serial
	_last_message = ""
	var reply: Dictionary = await _request(HTTPClient.METHOD_POST, _API + "/orders", {
		"customer_id": PaymentStore.get_customer_id(),
		"product_id": product_id,
		"charity_id": charity_id,
	})
	if serial != _purchase_serial:
		return
	if not reply["ok"]:
		if reply["error"] == _ERROR_ALREADY_UNLOCKED:
			await _finish_already_unlocked(product_id, reply, serial)
		else:
			_end_purchase()
			_fail(reply)
		return
	var body: Dictionary = reply["body"]
	if not _has_strings(body, ["order_id", "map_id", "pay_url"]) or body["order_id"] == "" \
			or not _is_web_url(str(body["pay_url"])):
		_end_purchase()
		_fail(_bad_response("The server's order is incomplete."))
		return
	_order_id = body["order_id"]
	_map_id = body["map_id"]
	_pay_url = body["pay_url"]
	_poll_in_flight = false
	_polling_since_ms = Time.get_ticks_msec()
	_last_poll_ms = _polling_since_ms
	reopen_browser()
	purchase_started.emit(_order_id, _pay_url)


## Poll the pending order now (the "CHECK NOW" button).
func check_now() -> void:
	if _order_id != "" and not _poll_in_flight:
		_poll()


## Open the browser on the pending order's pay_url again.
func reopen_browser() -> void:
	if open_browser and _pay_url != "":
		OS.shell_open(_pay_url)


## Stop polling the pending order (the order itself stays on the server).
func cancel_purchase() -> void:
	_end_purchase()


## GET /api/v1/unlocks -> PaymentStore.set_unlocked_maps + unlocks_refreshed. Silent on failure.
func refresh_unlocks() -> void:
	var path: String = _API + "/unlocks?customer_id=" + PaymentStore.get_customer_id().uri_encode()
	var reply: Dictionary = await _request(HTTPClient.METHOD_GET, path)
	if not reply["ok"]:
		print_verbose("PaymentClient: unlocks not refreshed (%s)" % reply["error"])
		return
	var body: Dictionary = reply["body"]
	if not body.get("map_ids") is Array:
		print_verbose("PaymentClient: unlocks answer without map_ids")
		return
	var map_ids := PackedStringArray()
	for map_id: Variant in body["map_ids"]:
		if not map_id is String:
			print_verbose("PaymentClient: unlocks answer with a map id that is not a string")
			return
		map_ids.append(str(map_id))
	PaymentStore.set_unlocked_maps(map_ids)
	unlocks_refreshed.emit(PaymentStore.get_unlocked_maps())


## True while an order is being created or polled.
func is_busy() -> bool:
	return _busy


## The order being polled ("" when none).
func get_pending_order_id() -> String:
	return _order_id


## The server's message for the last finished or failed order ("" when none), e.g. "Declined".
func get_last_message() -> String:
	return _last_message


## One GET of the pending order. Errors (network or server) leave the order pending: the next poll tries again.
func _poll() -> void:
	_poll_in_flight = true
	_last_poll_ms = Time.get_ticks_msec()
	var serial: int = _purchase_serial
	var reply: Dictionary = await _request(HTTPClient.METHOD_GET, _API + "/orders/" + _order_id.uri_encode())
	if serial != _purchase_serial:
		return
	_poll_in_flight = false
	if not reply["ok"]:
		print_verbose("PaymentClient: order check failed (%s), trying again" % reply["error"])
		return
	var body: Dictionary = reply["body"]
	if not _has_strings(body, ["status", "message"]):
		print_verbose("PaymentClient: order answer without status / message")
		return
	var status: String = body["status"]
	if status in [STATUS_PAID, STATUS_FAILED, STATUS_EXPIRED]:
		_last_message = body["message"]
		_finish_purchase(status)


func _finish_purchase(status: String) -> void:
	var order_id: String = _order_id
	var map_id: String = _map_id
	# Ended before the signal, so a handler may start the next purchase.
	_end_purchase()
	if status == STATUS_PAID:
		PaymentStore.mark_unlocked(map_id)
		refresh_unlocks()
	purchase_finished.emit(order_id, map_id, status)


## 409: the map is already ours. Its id comes from the catalog (fetched now if we do not have it yet).
func _finish_already_unlocked(product_id: String, refusal: Dictionary, serial: int) -> void:
	if not _product_maps.has(product_id):
		var reply: Dictionary = await _request_catalog()
		if serial != _purchase_serial:
			return
		if not reply["ok"] or not _product_maps.has(product_id):
			_end_purchase()
			_fail(reply if not reply["ok"] else _bad_response("The catalog does not have this product."))
			return
	var map_id: String = _product_maps[product_id]
	_last_message = refusal["message"]
	_end_purchase()
	PaymentStore.mark_unlocked(map_id)
	purchase_finished.emit("", map_id, STATUS_PAID)


func _end_purchase() -> void:
	_purchase_serial += 1
	_busy = false
	_order_id = ""
	_map_id = ""
	_pay_url = ""
	_poll_in_flight = false


func _fail(reply: Dictionary) -> void:
	_last_message = reply["message"]
	var code: String = reply["error"]
	request_failed.emit(code, _last_message)


## GET /api/v1/catalog, checked against the contract; remembers which map each product unlocks.
func _request_catalog() -> Dictionary:
	var reply: Dictionary = await _request(HTTPClient.METHOD_GET, _API + "/catalog")
	if not reply["ok"]:
		return reply
	var body: Dictionary = reply["body"]
	if not _is_list_of(body.get("products"), ["product_id", "map_id", "title", "amount", "currency"]) \
			or not _is_list_of(body.get("charities"), ["charity_id", "title"]):
		return _bad_response("The server's catalog is incomplete.")
	_product_maps.clear()
	for product: Dictionary in body["products"]:
		_product_maps[product["product_id"]] = product["map_id"]
	return reply


## One HTTP request in its own HTTPRequest child. Returns
## {"ok": bool, "code": int, "body": Dictionary, "error": String, "message": String}.
func _request(method: HTTPClient.Method, path: String, payload: Dictionary = {}) -> Dictionary:
	var base: String = server_url if server_url != "" else PaymentStore.get_server_url()
	var url: String = base.rstrip("/") + path
	# HTTPRequest prints an engine error for an address it cannot parse.
	if not _is_web_url(url):
		return _unreachable()
	var http := HTTPRequest.new()
	http.timeout = request_timeout
	add_child(http)
	var headers := PackedStringArray()
	var data: String = ""
	if method == HTTPClient.METHOD_POST:
		headers.append("Content-Type: application/json")
		data = JSON.stringify(payload)
	if http.request(url, headers, method, data) != OK:
		http.queue_free()
		return _unreachable()
	var answer: Array = await http.request_completed
	http.queue_free()
	var result: int = answer[0]
	var code: int = answer[1]
	var raw: PackedByteArray = answer[3]
	if result != HTTPRequest.RESULT_SUCCESS:
		print_verbose("PaymentClient: %s failed, HTTPRequest result %d" % [url, result])
		return _unreachable()
	# JSON.new().parse() stays quiet on bad input (JSON.parse_string() prints an error).
	var json := JSON.new()
	if json.parse(raw.get_string_from_utf8()) != OK or not json.data is Dictionary:
		return _bad_response("The server's answer is not JSON.", code)
	var body: Dictionary = json.data
	if code >= 200 and code < 300:
		return _reply(true, code, body, "", "")
	if not _has_strings(body, ["error", "message"]):
		return _bad_response("The server answered with code %d." % code, code)
	return _reply(false, code, body, str(body["error"]), str(body["message"]))


static func _reply(ok: bool, code: int, body: Dictionary, error: String, message: String) -> Dictionary:
	return {"ok": ok, "code": code, "body": body, "error": error, "message": message}


static func _unreachable() -> Dictionary:
	return _reply(false, 0, {}, ERROR_SERVER_UNREACHABLE, "The payment server is not reachable.")


static func _bad_response(message: String, code: int = 0) -> Dictionary:
	return _reply(false, code, {}, ERROR_BAD_RESPONSE, message)


static func _is_web_url(url: String) -> bool:
	return url.begins_with("http://") or url.begins_with("https://")


static func _has_strings(body: Dictionary, keys: Array[String]) -> bool:
	for key: String in keys:
		if not body.get(key) is String:
			return false
	return true


static func _is_list_of(value: Variant, keys: Array[String]) -> bool:
	if not value is Array:
		return false
	for element: Variant in value:
		if not element is Dictionary:
			return false
		var entry: Dictionary = element
		if not _has_strings(entry, keys):
			return false
	return true
