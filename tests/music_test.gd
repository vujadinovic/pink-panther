extends Node
## The background theme song: starts with a match, loops, stays quiet, survives a round change and fades out when the
## match is gone. Run: godot --headless --fixed-fps 60 res://tests/music_test.tscn

var _failures: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var stream := load(MusicPlayer.STREAM_PATH) as AudioStreamOggVorbis
	_check(stream != null, "the loop file does not load")
	if stream != null:
		_check(stream.get_length() > 120.0, "the loop is only %.0f s long" % stream.get_length())
	_check(get_tree().root.get_node_or_null(MusicPlayer.NODE_NAME) == null, "music before any match")
	var first := await _start_match()
	var music: MusicPlayer = get_tree().root.get_node_or_null(MusicPlayer.NODE_NAME) as MusicPlayer
	_check(music != null, "no music player after the match started")
	if music == null:
		_finish()
		return
	_check(music.playing, "the music is not playing")
	_check((music.stream as AudioStreamOggVorbis).loop, "the music does not loop")
	await _frames(150)
	_check(music.volume_db > MusicPlayer.VOLUME_DB - 1.0 and music.volume_db <= -5.0, "the music is not at its quiet level (%.1f dB)" % music.volume_db)
	# A new round (a new match scene): the same player keeps going, no restart.
	var position_before: float = music.get_playback_position()
	first.queue_free()
	await _frames(2)
	MatchState.reset()
	var second := await _start_match()
	_check(get_tree().root.get_node_or_null(MusicPlayer.NODE_NAME) == music, "a second music player was made")
	_check(music.playing and music.get_playback_position() >= position_before, "the music restarted between rounds")
	# No match for a while (the menu): it fades out and stops.
	second.queue_free()
	await _frames(2)
	MatchState.reset()
	await _frames(int((MusicPlayer.GRACE_TIME + MusicPlayer.FADE_TIME + 1.0) * 60.0))
	_check(not music.playing, "the music did not stop after the match was gone")
	_finish()


func _start_match() -> Match:
	var match_node := (load("res://scenes/match/match.tscn") as PackedScene).instantiate() as Match
	match_node.countdown_time = 0.0
	add_child(match_node)
	await _frames(5)
	return match_node


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("MUSIC TEST: PASS")
		get_tree().quit(0)
	else:
		for failure: String in _failures:
			print("  FAIL: ", failure)
		print("MUSIC TEST: FAIL (%d)" % _failures.size())
		get_tree().quit(1)
