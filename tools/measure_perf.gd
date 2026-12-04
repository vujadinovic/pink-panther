extends SceneTree
## Measures the performance of the real game at a few places of the map (needs a display, NOT headless).
## Run (vsync off, so the FPS is not capped at the monitor's 60):
##   godot --path . --disable-vsync -s res://tools/measure_perf.gd
## Prints, for each place: uncapped FPS, the time Godot spent per frame in process and in physics,
## draw calls, canvas items drawn, and then the memory totals. Compare before / after a change.

const PLACES := {
	"lobby (start)": Vector2(50, 72),
	"diamond hall (busiest: cases, 4 lasers, 2 cameras)": Vector2(50, 40),
	"gem room (W)": Vector2(12, 40),
	"ruby salon (NE)": Vector2(87, 10),
}
const SECONDS_PER_PLACE := 3.0


func _initialize() -> void:
	Engine.max_fps = 0
	var t0: int = Time.get_ticks_usec()
	var main: Node = (load("res://scenes/world/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	print("load + instantiate + ready: %.0f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	var player: Node2D = main.get_node("Level/World/Player")
	await create_timer(1.0).timeout
	for place: String in PLACES:
		player.global_position = (PLACES[place] as Vector2) * 16.0
		await create_timer(1.0).timeout
		var frames: int = 0
		var process_ms: float = 0.0
		var physics_ms: float = 0.0
		var start: int = Time.get_ticks_usec()
		while Time.get_ticks_usec() - start < SECONDS_PER_PLACE * 1_000_000.0:
			await process_frame
			frames += 1
			process_ms += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			physics_ms += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		var secs: float = (Time.get_ticks_usec() - start) / 1e6
		print("%-52s %4.0f fps | process %.2f ms | physics %.2f ms | %d draw calls | %d canvas items" % [
			place, frames / secs, process_ms / frames, physics_ms / frames,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])
	print("nodes %d | static memory %.1f MB | texture memory %.1f MB" % [
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0])
	quit()
