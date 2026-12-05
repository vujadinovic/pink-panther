extends Node
## The client against the real server of part A in fake mode (it must be running; no browser, nothing saved).
## Not one of the required checks. Run: godot --headless res://tests/payments/server_e2e_test.tscn
## Another address: add `-- pay_server=http://192.168.1.10:8765`.

const START_HINT: String = "start the server: cd server && PAY_MODE=fake .venv/bin/uvicorn app.main:app --port 8765"
const PRODUCT: String = "map_gallery"
const CHARITY: String = "kids_health"
const MAP_ID: String = "gallery"
const WATCHDOG: float = 30.0

var _client: PaymentClient
## Signals of the client, in order: [name, args...].
var _events: Array[Array] = []


func _ready() -> void:
	get_tree().create_timer(WATCHDOG).timeout.connect(_fail.bind("watchdog: not finished in time"))
	_run.call_deferred()


func _run() -> void:
	PaymentStore.persist = false
	PaymentStore.reset_memory()
	var server: String = PaymentStore.get_server_url()
	var health: Array = await _http(server + "/api/v1/health", HTTPClient.METHOD_GET, "")
	if health[0] != HTTPRequest.RESULT_SUCCESS or health[1] != 200:
		_fail(START_HINT)
		return
	_client = PaymentClient.new()
	_client.open_browser = false
	_client.poll_interval = 0.2
	_client.catalog_loaded.connect(func(products: Array, charities: Array) -> void:
		_events.append(["catalog_loaded", products, charities]))
	_client.purchase_started.connect(func(id: String, pay_url: String) -> void:
		_events.append(["purchase_started", id, pay_url]))
	_client.purchase_finished.connect(func(id: String, map_id: String, status: String) -> void:
		_events.append(["purchase_finished", id, map_id, status]))
	_client.request_failed.connect(func(error_code: String, message: String) -> void:
		_events.append(["request_failed", error_code, message]))
	_client.unlocks_refreshed.connect(func(ids: PackedStringArray) -> void:
		_events.append(["unlocks_refreshed", ids]))
	add_child(_client)

	_client.fetch_catalog()
	if (await _wait_for("catalog_loaded")).is_empty():
		return
	_events.clear()
	_client.start_purchase(PRODUCT, CHARITY)
	var started: Array = await _wait_for("purchase_started")
	if started.is_empty():
		return
	var order_id: String = started[1]
	var completed: Array = await _http(server + "/api/v1/test/complete/" + order_id, HTTPClient.METHOD_POST,
			JSON.stringify({"result": "approved"}))
	if completed[0] != HTTPRequest.RESULT_SUCCESS or completed[1] != 200:
		_fail("test/complete answered %d (is the server in fake mode?)" % int(completed[1]))
		return
	var finished: Array = await _wait_for("purchase_finished")
	if finished.is_empty():
		return
	if finished != ["purchase_finished", order_id, MAP_ID, PaymentClient.STATUS_PAID]:
		_fail("first purchase: " + str(finished))
		return
	var refreshed: Array = await _wait_for("unlocks_refreshed")
	if refreshed.is_empty():
		return
	var map_ids: PackedStringArray = refreshed[1]
	if not map_ids.has(MAP_ID):
		_fail("the server's unlocks: " + str(map_ids))
		return
	_events.clear()
	_client.start_purchase(PRODUCT, CHARITY)
	var again: Array = await _wait_for("purchase_finished")
	if again.is_empty():
		return
	if again != ["purchase_finished", "", MAP_ID, PaymentClient.STATUS_PAID] or _events.size() != 1:
		_fail("second purchase (expected only the 409 path): " + str(_events))
		return
	print("PAYMENT E2E TEST: PASS")
	get_tree().quit(0)


## [result, code]
func _http(url: String, method: HTTPClient.Method, body: String) -> Array:
	var http := HTTPRequest.new()
	http.timeout = 5.0
	add_child(http)
	if http.request(url, PackedStringArray(["Content-Type: application/json"]), method, body) != OK:
		http.queue_free()
		return [HTTPRequest.RESULT_CANT_CONNECT, 0]
	var answer: Array = await http.request_completed
	http.queue_free()
	return [answer[0], answer[1]]


## The first event with this name; fails the test and returns [] when it does not come.
func _wait_for(event_name: String, limit: float = 8.0) -> Array:
	var deadline: int = Time.get_ticks_msec() + int(limit * 1000.0)
	while Time.get_ticks_msec() < deadline:
		for event: Array in _events:
			if event[0] == event_name:
				return event
		await get_tree().process_frame
	_fail("no signal %s, got %s" % [event_name, str(_events)])
	return []


func _fail(reason: String) -> void:
	print("PAYMENT E2E TEST: FAIL (%s)" % reason)
	get_tree().quit(1)
