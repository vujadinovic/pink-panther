extends Node
## PaymentStore and PaymentClient against a mock server (no real server, no browser, nothing saved).
## Run: godot --headless res://tests/payments/payment_client_test.tscn

const MockPayServer := preload("res://tests/payments/mock_pay_server.gd")
const DEAD_URL: String = "http://127.0.0.1:1"
const ORDER_ID: String = "PH9A0C44E1B27F3D80"
const PAY_URL: String = "http://127.0.0.1:8765/pay/PH9A0C44E1B27F3D80"
const CATALOG: String = "GET /api/v1/catalog"
const CREATE: String = "POST /api/v1/orders"
const CHECK: String = "GET /api/v1/orders/" + ORDER_ID
const UNLOCKS: String = "GET /api/v1/unlocks"
const WATCHDOG: float = 30.0

var _failures: Array[String] = []
var _server: MockPayServer
var _client: PaymentClient
## Signals of the current client, in order: [name, args...].
var _events: Array[Array] = []


func _ready() -> void:
	get_tree().create_timer(WATCHDOG).timeout.connect(_on_watchdog)
	_run.call_deferred()


func _run() -> void:
	PaymentStore.persist = false
	PaymentStore.reset_memory()
	_server = MockPayServer.new()
	add_child(_server)
	if not _server.start():
		_check(false, "the mock server found no free port")
		_report()
		return
	_test_store()
	await _test_catalog()
	await _test_paid()
	await _test_declined()
	await _test_expired_and_flaky()
	await _test_already_unlocked()
	await _test_errors()
	await _test_server_down()
	await _test_unlocks()
	await _test_cancel()
	await _test_timeout()
	_report()


func _test_store() -> void:
	var id: String = PaymentStore.get_customer_id()
	_check(id.length() == 32 and id.is_valid_hex_number() and id == id.to_lower(), "customer id: " + id)
	_check(PaymentStore.get_customer_id() == id, "customer id changed")
	_check(PaymentStore.get_server_url() == PaymentStore.DEFAULT_SERVER_URL, "server url: " + PaymentStore.get_server_url())
	_check(not PaymentStore.is_unlocked("gallery"), "gallery unlocked at the start")
	PaymentStore.mark_unlocked("gallery")
	PaymentStore.mark_unlocked("gallery")
	_check(PaymentStore.is_unlocked("gallery"), "mark_unlocked")
	_check(PaymentStore.get_unlocked_maps() == PackedStringArray(["gallery"]), "duplicate map")
	PaymentStore.set_unlocked_maps(PackedStringArray())
	_check(not PaymentStore.is_unlocked("gallery"), "set_unlocked_maps([])")


func _test_catalog() -> void:
	_new_case()
	_server.set_route(CATALOG, [[200, _catalog()]])
	_client.fetch_catalog()
	await _wait_for("catalog_loaded")
	var event: Array = _event("catalog_loaded")
	if not event.is_empty():
		var products: Array = event[1]
		var charities: Array = event[2]
		_check(products.size() == 1 and charities.size() == 3, "catalog: %d / %d" % [products.size(), charities.size()])
	_check(_events.size() == 1, "catalog signals: " + str(_events))
	await _frames(2)
	_check(_client.get_child_count() == 0, "the HTTPRequest child stays")


func _test_paid() -> void:
	_new_case()
	_server.set_route(CREATE, [[201, _order()]])
	_server.set_route(CHECK, [_status("pending"), _status("pending"), _status("paid")])
	_server.set_route(UNLOCKS, [[200, _unlocks(["gallery"])]])
	_client.start_purchase("map_gallery", "kids_health")
	_check(_client.is_busy(), "not busy while creating")
	_client.start_purchase("map_gallery", "food_aid")
	await _wait_for("purchase_started")
	_check(_event("purchase_started") == ["purchase_started", ORDER_ID, PAY_URL], "started: " + str(_events))
	_check(_client.get_pending_order_id() == ORDER_ID, "pending order id")
	await _wait_for("purchase_finished")
	_check(_event("purchase_finished") == ["purchase_finished", ORDER_ID, "gallery", "paid"], "paid: " + str(_events))
	_check(PaymentStore.is_unlocked("gallery"), "paid but locked")
	_check(not _client.is_busy() and _client.get_pending_order_id() == "", "busy after paid")
	await _wait_for("unlocks_refreshed")
	_check(_server.count(CREATE) == 1, "a second purchase was not ignored")
	_check(_server.count(CHECK) == 3, "checks: %d" % _server.count(CHECK))
	for request: Dictionary in _server.requests:
		if request["method"] != "POST":
			continue
		var sent: Variant = JSON.parse_string(str(request["body"]))
		var expected: Dictionary = {
			"customer_id": PaymentStore.get_customer_id(), "product_id": "map_gallery", "charity_id": "kids_health",
		}
		_check(sent == expected, "POST body: " + str(request["body"]))
		_check(str(request["headers"]).contains("Content-Type: application/json"), "POST content type")


func _test_declined() -> void:
	_new_case()
	_server.set_route(CREATE, [[201, _order()]])
	_server.set_route(CHECK, [_status("failed", "Declined")])
	_client.poll_interval = 100.0
	_client.start_purchase("map_gallery", "kids_homes")
	await _wait_for("purchase_started")
	_client.check_now()
	_client.check_now()
	await _wait_for("purchase_finished")
	_check(_event("purchase_finished") == ["purchase_finished", ORDER_ID, "gallery", "failed"], "failed: " + str(_events))
	_check(_client.get_last_message() == "Declined", "message: " + _client.get_last_message())
	_check(_server.count(CHECK) == 1, "check_now sent two checks at once")
	_check(not PaymentStore.is_unlocked("gallery"), "declined but unlocked")


## Errors while polling do not end the order.
func _test_expired_and_flaky() -> void:
	_new_case()
	_server.set_route(CREATE, [[201, _order()]])
	_server.set_route(CHECK, [
		[500, {"error": "internal_error", "message": "Oops"}], [200, "not json"],
		_status("expired", "The payment was not finished in time."),
	])
	_client.start_purchase("map_gallery", "food_aid")
	await _wait_for("purchase_finished")
	_check(_event("purchase_finished") == ["purchase_finished", ORDER_ID, "gallery", "expired"], "expired: " + str(_events))
	_check(_event("request_failed").is_empty(), "a poll error was reported")


func _test_already_unlocked() -> void:
	# A fresh client has no catalog yet: it has to find the map of the product itself.
	_new_case()
	_server.set_route(CATALOG, [[200, _catalog()]])
	_server.set_route(CREATE, [[409, {"error": "already_unlocked", "message": "You already have this map."}]])
	_client.start_purchase("map_gallery", "kids_health")
	await _wait_for("purchase_finished")
	_check(_events == [["purchase_finished", "", "gallery", "paid"]], "409: " + str(_events))
	_check(PaymentStore.is_unlocked("gallery"), "409 but locked")
	_check(not _client.is_busy(), "busy after 409")


func _test_errors() -> void:
	_new_case()
	_server.set_route(CREATE, [[502, {"error": "gateway_error", "message": "Invalid merchant"}]])
	_client.start_purchase("map_gallery", "kids_health")
	await _wait_for("request_failed")
	_check(_events == [["request_failed", "gateway_error", "Invalid merchant"]], "502: " + str(_events))
	_check(_client.get_last_message() == "Invalid merchant", "502 message")
	_check(not _client.is_busy(), "busy after 502")
	_new_case()
	_server.set_route(CREATE, [[201, {"order_id": ORDER_ID}]])
	_client.start_purchase("map_gallery", "kids_health")
	await _wait_for("request_failed")
	_check(_event("request_failed").slice(0, 2) == ["request_failed", "bad_response"], "incomplete order: " + str(_events))
	_new_case()
	_server.set_route(CATALOG, [[200, "<html>"]])
	_client.fetch_catalog()
	await _wait_for("request_failed")
	_check(_event("request_failed").slice(0, 2) == ["request_failed", "bad_response"], "html catalog: " + str(_events))


func _test_server_down() -> void:
	_new_case()
	_client.server_url = DEAD_URL
	_client.fetch_catalog()
	await _wait_for("request_failed")
	_check(_event("request_failed").slice(0, 2) == ["request_failed", "server_unreachable"], "down: " + str(_events))
	_events.clear()
	PaymentStore.mark_unlocked("gallery")
	_client.refresh_unlocks()
	await _seconds(1.0)
	_check(_events.is_empty(), "refresh_unlocks while down: " + str(_events))
	_check(PaymentStore.is_unlocked("gallery"), "the cache was lost while the server is down")
	_client.start_purchase("map_gallery", "kids_health")
	await _wait_for("request_failed")
	_check(not _client.is_busy(), "busy after a dead server")


func _test_unlocks() -> void:
	_new_case()
	_server.set_route(UNLOCKS, [[200, _unlocks(["gallery"])]])
	_client.refresh_unlocks()
	await _wait_for("unlocks_refreshed")
	_check(_event("unlocks_refreshed") == ["unlocks_refreshed", PackedStringArray(["gallery"])], "unlocks: " + str(_events))
	_check(PaymentStore.is_unlocked("gallery"), "refreshed but locked")
	var path: String = "" if _server.requests.is_empty() else str(_server.requests[0]["path"])
	_check(path == "/api/v1/unlocks?customer_id=" + PaymentStore.get_customer_id(), "unlocks path: " + path)


func _test_cancel() -> void:
	_new_case()
	_server.set_route(CREATE, [[201, _order()]])
	_server.set_route(CHECK, [_status("pending"), _status("paid")])
	_client.start_purchase("map_gallery", "kids_health")
	await _wait_for("purchase_started")
	_client.cancel_purchase()
	_check(not _client.is_busy() and _client.get_pending_order_id() == "", "busy after cancel")
	await _seconds(1.0)
	_check(_event("purchase_finished").is_empty(), "finished after cancel: " + str(_events))
	# Cancel while the order is still being created: not even purchase_started.
	_events.clear()
	_client.start_purchase("map_gallery", "kids_health")
	_client.cancel_purchase()
	await _seconds(0.5)
	_check(_events.is_empty(), "signals after an early cancel: " + str(_events))


func _test_timeout() -> void:
	_new_case()
	_server.set_route(CREATE, [[201, _order()]])
	_server.set_route(CHECK, [_status("pending")])
	_client.poll_timeout = 0.5
	_client.start_purchase("map_gallery", "kids_health")
	await _wait_for("purchase_finished")
	_check(_event("purchase_finished") == ["purchase_finished", ORDER_ID, "gallery", "timeout"], "timeout: " + str(_events))
	_check(not _client.is_busy(), "busy after timeout")


## A new client, an empty mock server and nothing unlocked.
func _new_case() -> void:
	if _client != null:
		_client.queue_free()
	_server.clear()
	_events.clear()
	PaymentStore.set_unlocked_maps(PackedStringArray())
	_client = PaymentClient.new()
	_client.server_url = _server.get_url()
	_client.open_browser = false
	_client.poll_interval = 0.1
	_client.request_timeout = 3.0
	_client.catalog_loaded.connect(func(products: Array, charities: Array) -> void:
		_events.append(["catalog_loaded", products, charities]))
	_client.purchase_started.connect(func(order_id: String, pay_url: String) -> void:
		_events.append(["purchase_started", order_id, pay_url]))
	_client.purchase_finished.connect(func(order_id: String, map_id: String, status: String) -> void:
		_events.append(["purchase_finished", order_id, map_id, status]))
	_client.request_failed.connect(func(error_code: String, message: String) -> void:
		_events.append(["request_failed", error_code, message]))
	_client.unlocks_refreshed.connect(func(map_ids: PackedStringArray) -> void:
		_events.append(["unlocks_refreshed", map_ids]))
	add_child(_client)


## The first event with this name ([] when none).
func _event(event_name: String) -> Array:
	for event: Array in _events:
		if event[0] == event_name:
			return event
	return []


func _wait_for(event_name: String, limit: float = 5.0) -> void:
	var deadline: int = Time.get_ticks_msec() + int(limit * 1000.0)
	while _event(event_name).is_empty() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	_check(not _event(event_name).is_empty(), "no signal %s, got %s" % [event_name, str(_events)])


func _seconds(duration: float) -> void:
	await get_tree().create_timer(duration).timeout


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


static func _catalog() -> Dictionary:
	return {
		"mode": "fake",
		"products": [
			{"product_id": "map_gallery", "map_id": "gallery", "title": "Gallery", "amount": "199.00", "currency": "RSD"},
		],
		"charities": [
			{"charity_id": "kids_health", "title": "Treatment of children with cancer"},
			{"charity_id": "kids_homes", "title": "Children without parental care"},
			{"charity_id": "food_aid", "title": "Food aid"},
		],
	}


static func _order() -> Dictionary:
	return {
		"order_id": ORDER_ID, "status": "pending", "map_id": "gallery", "amount": "199.00", "currency": "RSD",
		"pay_url": PAY_URL,
	}


static func _status(status: String, message: String = "") -> Array:
	return [200, {"order_id": ORDER_ID, "status": status, "map_id": "gallery", "message": message}]


static func _unlocks(map_ids: Array) -> Dictionary:
	return {"customer_id": PaymentStore.get_customer_id(), "map_ids": map_ids}


func _on_watchdog() -> void:
	_check(false, "watchdog: the test did not finish in %d s" % int(WATCHDOG))
	_report()


func _report() -> void:
	if _failures.is_empty():
		print("PAYMENT CLIENT TEST: PASS")
		get_tree().quit(0)
	else:
		for failure: String in _failures:
			print("  FAIL: ", failure)
		print("PAYMENT CLIENT TEST: FAIL (%d)" % _failures.size())
		get_tree().quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
