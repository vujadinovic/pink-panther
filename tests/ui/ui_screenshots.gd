extends SceneTree
## Screenshots of every redesigned screen (design 3, "Pink Caper") at several resolutions, for review.
##   godot --display-driver x11 --disable-vsync --fixed-fps 60 --resolution 1280x720 \
##     --script res://tests/ui/ui_screenshots.gd -- ab_menu_design=design3 out=/abs/dir \
##     [res=1280x720,1920x1080,2560x1440] [only=home,hud]
## Each scene runs inside a SubViewport of the target size whose 2D canvas is stretched from 1920x1080,
## like the project's canvas_items stretch (a real window could not be bigger than the monitor).
## Shots: home, settings, setup_local, setup_host, join, lobby_join (connecting), lobby_host, hud,
## pause, end. A --script cannot name autoloads: they are looked up under the root. The forced arm
## is logged as forced=true, so the A/B analysis ignores these runs.

const BASE := Vector2i(1920, 1080)
const MENU: String = "res://scenes/net/main_menu_design3.tscn"
const MATCH: String = "res://scenes/match/match.tscn"
## Loaded late (in _match_shot), not named: these scripts use autoload names, which a --script
## can only compile once the autoloads are in the tree.
var _series: Script
var _cutscene: Script

var _out: String = "user://ui_shots"
var _sizes: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]
var _only: PackedStringArray = []
var _log: PackedStringArray = []


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			_out = a.substr(4)
		elif a.begins_with("res="):
			_sizes.clear()
			for r: String in a.substr(4).split(","):
				_sizes.append(Vector2i(int(r.get_slice("x", 0)), int(r.get_slice("x", 1))))
		elif a.begins_with("only="):
			_only = a.substr(5).split(",")
	DirAccess.make_dir_recursive_absolute(_out)
	# Do not write the test IP or names into the player's real settings / profile.
	load("res://scripts/ui/theme/ui_settings.gd").set("persist", false)
	_run.call_deferred()


func _want(shot: String) -> bool:
	return _only.is_empty() or shot in _only


func _run() -> void:
	for s: Vector2i in _sizes:
		var tag: String = "%dx%d" % [s.x, s.y]
		for shot: String in ["home", "settings", "setup_local", "setup_host", "join", "lobby_join", "lobby_host"]:
			if _want(shot):
				await _menu_shot(s, tag, shot)
		for shot: String in ["hud", "pause", "end"]:
			if _want(shot):
				await _match_shot(s, tag, shot)
	_log.append("UI SCREENSHOTS: DONE -> %s" % _out)
	var f := FileAccess.open(_out.path_join("log.txt"), FileAccess.WRITE)
	f.store_string("\n".join(_log))
	quit()


func _viewport(s: Vector2i) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = s
	vp.size_2d_override = BASE
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = false
	root.add_child(vp)
	return vp


func _frames(n: int) -> void:
	for i: int in n:
		await process_frame


func _save(vp: SubViewport, tag: String, shot: String) -> void:
	await RenderingServer.frame_post_draw
	var path: String = _out.path_join("%s_%s.png" % [shot, tag])
	vp.get_texture().get_image().save_png(path)
	_log.append("saved " + path)


func _menu_shot(s: Vector2i, tag: String, shot: String) -> void:
	var net: Node = root.get_node("Net")
	var vp := _viewport(s)
	var menu: Node = (load(MENU) as PackedScene).instantiate()
	vp.add_child(menu)
	await _frames(30)
	match shot:
		"settings":
			menu.call("go_to", &"settings")
		"setup_local":
			menu.call("go_to", &"setup", {"mode": &"local"})
		"setup_host":
			menu.call("go_to", &"setup", {"mode": &"host"})
		"join":
			menu.call("go_to", &"join")
		"lobby_join":
			menu.call("start_join", "10.255.255.1")
		"lobby_host":
			menu.call("start_host")
	await _frames(45)
	await _save(vp, tag, shot)
	net.call("leave", false)
	vp.queue_free()
	await _frames(2)


func _match_shot(s: Vector2i, tag: String, shot: String) -> void:
	var state: Node = root.get_node("MatchState")
	if _series == null:
		_series = load("res://scripts/match/match_series.gd")
		_cutscene = load("res://scripts/world/end_cutscene.gd")
	var vp := _viewport(s)
	_series.call("start_local", &"panther")
	var match_node: Node = (load(MATCH) as PackedScene).instantiate()
	vp.add_child(match_node)
	await _frames(60 * 4)  # round intro + countdown
	match shot:
		"pause":
			var pause: Node = match_node.get_node("PauseMenu")
			pause.call("open")
			await _frames(30)
			await _save(vp, tag, shot)
			pause.call("close")
		"end":
			state.call("request_end", &"panther", &"escaped")
			# The end banner waits for the end animation in real time (EndCutscene).
			var deadline: int = Time.get_ticks_msec() + 8000
			# --fixed-fps runs game time ahead of real time: sleep each frame, or the series' next
			# round (game time) would load before the banner (real time) shows.
			while not bool(_cutscene.call("banner_ready")) and Time.get_ticks_msec() < deadline:
				OS.delay_msec(16)
				await process_frame
			await _frames(45)
			await _save(vp, tag, shot)
		_:
			await _save(vp, tag, shot)
	state.call("reset")
	_series.call("stop")
	vp.queue_free()
	# A series may have loaded its next round as the tree's scene, outside the viewport.
	if current_scene != null:
		current_scene.queue_free()
	await _frames(2)
