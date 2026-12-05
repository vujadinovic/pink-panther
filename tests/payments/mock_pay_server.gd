extends Node
## A tiny HTTP/1.1 server on 127.0.0.1 that plays the payment server in tests: the test sets the answers,
## and reads back the requests that arrived. One request per connection.

const FIRST_PORT: int = 18765
const PORT_TRIES: int = 50

## Every request received: {"method": String, "path": String (with the query), "body": String, "headers": String}.
var requests: Array[Dictionary] = []

var _server: TCPServer = TCPServer.new()
var _port: int = 0
## "METHOD /path" (no query) -> Array of [code, body]; used in order, the last one repeats.
var _routes: Dictionary = {}
## Connections being read: {"peer": StreamPeerTCP, "data": PackedByteArray}.
var _connections: Array[Dictionary] = []


## Listen on the first free port from FIRST_PORT. False when there is none.
func start() -> bool:
	for offset in PORT_TRIES:
		if _server.listen(FIRST_PORT + offset, "127.0.0.1") == OK:
			_port = FIRST_PORT + offset
			return true
	return false


func get_url() -> String:
	return "http://127.0.0.1:%d" % _port


## Answer `route` ("GET /api/v1/catalog") with these [code, body] pairs; body: Dictionary (sent as JSON)
## or String (sent as it is).
func set_route(route: String, answers: Array) -> void:
	_routes[route] = answers.duplicate()


func clear() -> void:
	_routes.clear()
	requests.clear()


## How many requests arrived for this route.
func count(route: String) -> int:
	var found: int = 0
	for request: Dictionary in requests:
		if _route_of(request) == route:
			found += 1
	return found


func _exit_tree() -> void:
	_server.stop()


func _process(_delta: float) -> void:
	while _server.is_connection_available():
		_connections.append({"peer": _server.take_connection(), "data": PackedByteArray()})
	for i in range(_connections.size() - 1, -1, -1):
		if _serve(_connections[i]):
			_connections.remove_at(i)


## Read what arrived; answer when the request is complete. True when the connection is done.
func _serve(connection: Dictionary) -> bool:
	var peer: StreamPeerTCP = connection["peer"]
	peer.poll()
	if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return true
	var data: PackedByteArray = connection["data"]
	var available: int = peer.get_available_bytes()
	if available > 0:
		var chunk: Array = peer.get_data(available)
		var bytes: PackedByteArray = chunk[1]
		data.append_array(bytes)
		connection["data"] = data
	# The test's requests are ASCII, so a character index is a byte index.
	var text: String = data.get_string_from_ascii()
	var head_end: int = text.find("\r\n\r\n")
	if head_end < 0:
		return false
	var head: String = text.substr(0, head_end)
	var length: int = 0
	for line: String in head.split("\r\n"):
		if line.to_lower().begins_with("content-length:"):
			length = line.get_slice(":", 1).strip_edges().to_int()
	var body_start: int = head_end + 4
	if data.size() < body_start + length:
		return false
	var request_line: PackedStringArray = head.get_slice("\r\n", 0).split(" ")
	var request: Dictionary = {
		"method": request_line[0],
		"path": request_line[1],
		"headers": head,
		"body": data.slice(body_start, body_start + length).get_string_from_utf8(),
	}
	requests.append(request)
	_answer(peer, _route_of(request))
	return true


func _answer(peer: StreamPeerTCP, route: String) -> void:
	var answer: Array = [404, {"error": "not_found", "message": "No such route."}]
	if _routes.has(route):
		var answers: Array = _routes[route]
		answer = answers[0]
		if answers.size() > 1:
			answers.remove_at(0)
	var body: String = JSON.stringify(answer[1]) if answer[1] is Dictionary else str(answer[1])
	var payload: PackedByteArray = body.to_utf8_buffer()
	var head: String = "HTTP/1.1 %d X\r\nContent-Type: application/json\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" \
			% [int(answer[0]), payload.size()]
	var response: PackedByteArray = head.to_ascii_buffer()
	response.append_array(payload)
	peer.put_data(response)
	peer.disconnect_from_host()


static func _route_of(request: Dictionary) -> String:
	return "%s %s" % [request["method"], str(request["path"]).get_slice("?", 0)]
