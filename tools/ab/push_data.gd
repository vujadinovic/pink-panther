extends SceneTree
## Sends this computer's A/B log to origin/main, into tools/ab/data/. Run it after a playtest:
##     godot --headless --script res://tools/ab/push_data.gd
##     godot --headless --script res://tools/ab/push_data.gd -- dry_run   (only shows what it would send)
## It works in a temporary git worktree of origin/main, so your branch and uncommitted files stay as
## they are. Every computer has its own file name, so two people never conflict. Running it again
## adds only the new lines. The repository is public: command line arguments are blanked first.

# No ABTest here: autoload names are not known while a --script file compiles.
const LOG_DIR: String = "user://ab/"
const DATA_DIR: String = "tools/ab/data"
const ATTEMPTS: int = 5

var _repo: String = ""


func _initialize() -> void:
	quit(0 if _run() else 1)


func _run() -> bool:
	_repo = ProjectSettings.globalize_path("res://").trim_suffix("/")
	OS.set_environment("GIT_TERMINAL_PROMPT", "0")  # fail instead of waiting for a password
	var logs: Dictionary = _read_logs()
	if logs.is_empty():
		print("AB PUSH: no logs in %s (play the game first)" % ProjectSettings.globalize_path(LOG_DIR))
		return true
	for name: String in logs:
		print("AB PUSH: %s, %d events" % [name, logs[name].size()])
	if "dry_run" in OS.get_cmdline_user_args():
		print("AB PUSH: dry run, nothing sent")
		return true

	var tree: String = OS.get_cache_dir().path_join("pink-heist-ab-%d" % OS.get_process_id())
	if not _git(_repo, ["fetch", "origin", "main"]):
		return false
	if not _git(_repo, ["worktree", "add", "--detach", tree, "origin/main"]):
		return false
	var sent: bool = _commit_and_push(tree, logs)
	_git(_repo, ["worktree", "remove", "--force", tree])
	if not sent:
		print("AB PUSH: FAILED, nothing was sent (your log is still on this computer)")
	return sent


## Another player may push at the same moment: then start again from the new main.
func _commit_and_push(tree: String, logs: Dictionary) -> bool:
	for attempt: int in ATTEMPTS:
		if attempt > 0:
			if not (_git(tree, ["fetch", "origin", "main"]) and _git(tree, ["reset", "--hard", "FETCH_HEAD"])):
				return false
		DirAccess.make_dir_recursive_absolute(tree.path_join(DATA_DIR))
		for name: String in logs:
			if not _merge_into(tree.path_join(DATA_DIR).path_join(name), logs[name]):
				return false
		if not _git(tree, ["add", "--", DATA_DIR]):
			return false
		if _git(tree, ["diff", "--cached", "--quiet"], true):
			print("AB PUSH: main already has all of these events")
			return true
		if not _git(tree, ["commit", "-m", "A/B data: %s" % ", ".join(logs.keys())]):
			return false
		if _git(tree, ["push", "origin", "HEAD:main"]):
			print("AB PUSH: DONE")
			return true
	return false


## file name -> lines (only whole JSON objects, command line arguments blanked).
func _read_logs() -> Dictionary:
	var logs: Dictionary = {}
	var args := RegEx.create_from_string("\"args\":\"(\\\\.|[^\"\\\\])*\"")
	for name: String in DirAccess.get_files_at(LOG_DIR):
		if not (name.begins_with("ab_events_") and name.ends_with(".jsonl")):
			continue
		var lines: PackedStringArray = []
		for line: String in _lines(LOG_DIR + name):
			lines.append(args.sub(line, "\"args\":\"\"", true))
		if not lines.is_empty():
			logs[name] = lines
	return logs


func _lines(path: String) -> PackedStringArray:
	var result: PackedStringArray = []
	var json := JSON.new()
	for raw: String in FileAccess.get_file_as_string(path).split("\n", false):
		var line: String = raw.strip_edges()
		if json.parse(line) == OK and json.data is Dictionary:
			result.append(line)
	return result


## Keeps what is already on main and appends the lines it does not have.
func _merge_into(path: String, lines: PackedStringArray) -> bool:
	var merged: PackedStringArray = _lines(path) if FileAccess.file_exists(path) else PackedStringArray()
	var seen: Dictionary = {}
	for line: String in merged:
		seen[line] = true
	for line: String in lines:
		if not seen.has(line):
			seen[line] = true
			merged.append(line)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		print("AB PUSH: cannot write %s" % path)
		return false
	file.store_string("\n".join(merged) + "\n")
	file.close()
	return true


## True if git exits with 0. `quiet`: a non-zero exit is an answer, not an error.
func _git(dir: String, args: Array, quiet: bool = false) -> bool:
	var output: Array = []
	var code: int = OS.execute("git", PackedStringArray(["-C", dir] + args), output, true)
	if code != 0 and not quiet:
		print("AB PUSH: git %s failed:\n%s" % [" ".join(PackedStringArray(args)), "".join(output)])
	return code == 0
