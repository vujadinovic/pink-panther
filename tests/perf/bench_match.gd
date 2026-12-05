extends Node
## Performance benchmark: a local match on a map, both characters walk around (ScriptedInput).
## Run in a real window (no --fixed-fps), results are appended to a file:
##   godot --display-driver x11 --disable-vsync res://tests/perf/bench_match.tscn -- ab_off map=museum seconds=20 out=/tmp/bench.txt
## Without a display add --headless (draw calls are then 0, only script / physics time is meaningful).

var _map_id: String = "standard"
var _seconds: float = 20.0
var _out: String = ""
var _match: Match
var _frame_ms: PackedFloat32Array = PackedFloat32Array()
var _proc_ms: PackedFloat32Array = PackedFloat32Array()
var _phys_ms: PackedFloat32Array = PackedFloat32Array()
var _draws: PackedFloat32Array = PackedFloat32Array()
var _nodes: int = 0
var _elapsed: float = 0.0
var _warmup: float = 3.0
var _dir_timer: float = 0.0
var _inputs: Array[ScriptedInput] = []
var _rng := RandomNumberGenerator.new()
var _started: bool = false
## Debug: node paths (under the match) to switch off, to see what a part costs (disable=Hud,Map/World/Hazards).
var _disable: PackedStringArray = PackedStringArray()


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("map="):
			_map_id = arg.substr(4)
		elif arg.begins_with("seconds="):
			_seconds = float(arg.substr(8))
		elif arg.begins_with("disable="):
			_disable = arg.substr(8).split(",")
		elif arg.begins_with("out="):
			_out = arg.substr(4)
	_rng.seed = 12345
	_start.call_deferred()


func _start() -> void:
	MapCatalog.selected_id = _map_id
	_match = (load("res://scenes/match/match.tscn") as PackedScene).instantiate() as Match
	_match.countdown_time = 0.0
	add_child(_match)
	await get_tree().physics_frame
	await get_tree().physics_frame
	for role: StringName in [Roles.PANTHER, Roles.CLOUSEAU]:
		var c: Character = Character.find(get_tree(), role)
		var s := ScriptedInput.new()
		c.set_input(s)
		_inputs.append(s)
	for path: String in _disable:
		var n: Node = _match.get_node_or_null(path)
		if n != null:
			n.process_mode = Node.PROCESS_MODE_DISABLED
			if n is CanvasItem:
				(n as CanvasItem).visible = false
			elif n is CanvasLayer:
				(n as CanvasLayer).visible = false
	if "nogrid" in OS.get_cmdline_user_args():
		(_match.get_node("Fog") as FogOfWar).use_cell_grid = false
	_started = true


func _process(delta: float) -> void:
	if not _started:
		return
	_dir_timer -= delta
	if _dir_timer <= 0.0:
		_dir_timer = 0.8
		for s: ScriptedInput in _inputs:
			s.move = Vector2.from_angle(_rng.randf() * TAU)
			if _rng.randf() < 0.3:
				s.press_roll()
			elif _rng.randf() < 0.3:
				s.press(_rng.randi() % 3)
	_elapsed += delta
	if _elapsed < _warmup:
		return
	_frame_ms.append(delta * 1000.0)
	_proc_ms.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	_phys_ms.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	_draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	_nodes = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	if _elapsed >= _warmup + _seconds:
		_finish()


func _avg(a: PackedFloat32Array) -> float:
	var t: float = 0.0
	for v: float in a:
		t += v
	return t / maxf(float(a.size()), 1.0)


func _p95(a: PackedFloat32Array) -> float:
	var b: PackedFloat32Array = a.duplicate()
	b.sort()
	return b[int(float(b.size()) * 0.95)] if b.size() > 0 else 0.0


func _finish() -> void:
	_started = false
	var f_avg: float = _avg(_frame_ms)
	var text: String = "map=%s frames=%d fps=%.1f frame_avg_ms=%.2f frame_p95_ms=%.2f frame_max_ms=%.2f process_ms=%.3f physics_ms=%.3f draw_calls=%.0f nodes=%d\n" % [
		_map_id, _frame_ms.size(), 1000.0 / maxf(f_avg, 0.001), f_avg, _p95(_frame_ms), _max(_frame_ms),
		_avg(_proc_ms), _avg(_phys_ms), _avg(_draws), _nodes]
	var fog: FogOfWar = _match.get_node_or_null("Fog") as FogOfWar
	if fog != null and LocalView.get_view_character() != null:
		var t0: int = Time.get_ticks_usec()
		for i in 100:
			fog._visibility_polygon(LocalView.get_view_character())
		var space := fog.get_world_2d().direct_space_state
		var q := PhysicsRayQueryParameters2D.new()
		q.collision_mask = 1
		var o: Vector2 = LocalView.get_view_character().global_position
		var t1: int = Time.get_ticks_usec()
		var hits: int = 0
		for i in 100:
			for j in 160:
				q.from = o
				q.to = o + Vector2.from_angle(TAU * j / 160.0) * 512.0
				if not space.intersect_ray(q).is_empty():
					hits += 1
		print("rays_only_ms=%.3f hits=%d" % [float(Time.get_ticks_usec() - t1) / 100000.0, hits / 100])
		text = text.strip_edges() + " fog_poly_ms=%.3f\n" % (float(Time.get_ticks_usec() - t0) / 100000.0)
	print(text)
	if _out != "":
		var file := FileAccess.open(_out, FileAccess.READ_WRITE if FileAccess.file_exists(_out) else FileAccess.WRITE)
		file.seek_end()
		file.store_string(text)
		file.close()
	MapCatalog.selected_id = MapCatalog.DEFAULT_ID
	get_tree().quit(0)


func _max(a: PackedFloat32Array) -> float:
	var m: float = 0.0
	for v: float in a:
		m = maxf(m, v)
	return m
