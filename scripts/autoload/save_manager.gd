extends Node
## Saves GameState as versioned JSON. Autosaves every 30 s, when the window closes and
## when the app is paused. No offline progress: Gelemon only progresses while you play,
## so "saved_at" is stored for information only and never used to grant progress.

enum LoadResult { LOADED, MISSING, BAD, NEWER }

const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 1
const AUTOSAVE_SECONDS := 30.0
## Suffix for the temp file written before the real save is replaced.
const TMP_SUFFIX := ".tmp"
## Suffix for the old save while it is being replaced (only if a plain rename fails).
const BACKUP_SUFFIX := ".bak"
## Prefix of the suffix for a save we could not read, kept so autosave never overwrites it.
## The full name is unique: "<path>.bad-<unix ms>[-n]".
const BAD_SUFFIX := ".bad"

var _timer: Timer
## When false, nothing saves automatically. Off while GdUnit4 tests run (so tests never
## overwrite your real save), in tools that set it, and after finding a newer-version save.
var enabled: bool = true
## Paths holding a save from a newer build. save_game refuses to write over them.
var _locked_paths: Dictionary = {}


func _ready() -> void:
	for arg: String in OS.get_cmdline_args():
		if "gdUnit4" in arg:
			enabled = false
	if not enabled:
		return
	_timer = Timer.new()
	_timer.wait_time = AUTOSAVE_SECONDS
	_timer.autostart = true
	_timer.timeout.connect(_on_autosave_timeout)
	add_child(_timer)
	load_game()


func _notification(what: int) -> void:
	if not enabled:
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save_game()


func _on_autosave_timeout() -> void:
	if enabled:
		save_game()


## Builds the JSON-ready save data for the current GameState.
func make_save_data() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"saved_at": Time.get_unix_time_from_system(),
		"state": GameState.to_dict(),
	}


## Writes GameState to `path`. Returns true on success. The old save is only replaced
## once the new one is fully written; on any failure the old save stays as it was.
func save_game(path: String = SAVE_PATH) -> bool:
	if _locked_paths.has(path):
		push_warning("Not saving: %s holds a save from a newer version of Gelemon." % path)
		return false
	var tmp_path: String = path + TMP_SUFFIX
	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_error("Save failed: %s" % error_string(FileAccess.get_open_error()))
		return false
	var stored: bool = file.store_string(JSON.stringify(make_save_data(), "\t"))
	file.flush()
	var write_err: Error = file.get_error()
	file.close()
	if not stored or write_err != OK:
		push_error("Save failed while writing: %s" % error_string(write_err))
		DirAccess.remove_absolute(tmp_path)
		return false
	var err: Error = _replace_file(tmp_path, path)
	if err != OK:
		push_error("Save failed: could not move temp file (%s)" % error_string(err))
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(tmp_path)
		return false
	return true


## Returns true if a save was loaded. With no save file, GameState keeps its new game.
## If `path` is missing, a leftover temp or backup file from an interrupted save is used.
## A broken save is kept under a unique ".bad" name and GameState is left untouched.
## A save from a newer version is left in place and saving is turned off for the session.
func load_game(path: String = SAVE_PATH) -> bool:
	var read: Dictionary = _read_save(path)
	if read.result == LoadResult.MISSING:
		for candidate: String in [path + TMP_SUFFIX, path + BACKUP_SUFFIX]:
			var recovered: Dictionary = _read_save(candidate)
			if recovered.result == LoadResult.LOADED:
				push_warning("Save file missing, recovered it from %s." % candidate)
				DirAccess.rename_absolute(candidate, path)
				read = recovered
				break
	match read.result:
		LoadResult.MISSING:
			return false
		LoadResult.NEWER:
			push_error("Save file is from a newer version of Gelemon, not loading it and not saving this session.")
			_locked_paths[path] = true
			enabled = false
			return false
		LoadResult.BAD:
			push_error("Save file is broken (%s), starting a new game." % read.reason)
			_keep_bad_save(path)
			return false
	var data: Dictionary = read.data
	GameState.from_dict(data.state)
	EventBus.game_loaded.emit()
	return true


## Removes the save file and its temp and backup files, if any. Kept ".bad" files stay.
func delete_save(path: String = SAVE_PATH) -> void:
	_locked_paths.erase(path)
	for p: String in [path, path + TMP_SUFFIX, path + BACKUP_SUFFIX]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


## Upgrades old save data one version at a time, up to SAVE_VERSION.
## Add a step here whenever SAVE_VERSION goes up, and a test with an old save.
## A save without a "version" key is treated as version 1.
func migrate(data: Dictionary) -> Dictionary:
	var version: int = int(data.get("version", 1))
	# Example for the future:
	# if version == 1:
	#     data.state["new_field"] = default_value
	#     version = 2
	data.version = version
	return data


## Returns "" if `state` can be given to GameState.from_dict, otherwise what is wrong.
func state_problem(state: Dictionary) -> String:
	if state.has("creatures"):
		if not state.creatures is Dictionary:
			return "creatures is not an object"
		for key: Variant in state.creatures:
			var entry: Variant = state.creatures[key]
			if not key is String or not entry is Dictionary:
				return "creature entry is not an object"
			if entry.has("level") and not (_is_whole(entry.level) and entry.level >= 1):
				return "creature level is not a whole number >= 1"
			for field: String in ["xp", "banked_xp"]:
				if entry.has(field) and not _is_number(entry[field]):
					return "creature %s is not a number" % field
			if entry.has("rainbow") and not entry.rainbow is bool:
				return "creature rainbow is not true/false"
	if state.has("team_slots") and not (_is_whole(state.team_slots) \
			and state.team_slots >= 1 and state.team_slots <= GameState.MAX_TEAM_SLOTS):
		return "team_slots is out of range"
	for field: String in ["team", "unlocked_areas"]:
		if state.has(field):
			if not state[field] is Array:
				return "%s is not a list" % field
			for item: Variant in state[field]:
				if not item is String:
					return "%s has a non-text entry" % field
	if state.has("team") and state.team.size() > GameState.MAX_TEAM_SLOTS:
		return "team is too long"
	for field: String in ["materials", "skills"]:
		if state.has(field):
			if not state[field] is Dictionary:
				return "%s is not an object" % field
			for key: Variant in state[field]:
				var amount: Variant = state[field][key]
				if not key is String or not (_is_whole(amount) and amount >= 0):
					return "%s has an amount that is not a whole number >= 0" % field
	if state.has("current_area") and not state.current_area is String:
		return "current_area is not text"
	if state.has("completed") and not state.completed is bool:
		return "completed is not true/false"
	return ""


## Reads and checks one file. Returns { "result": LoadResult, "data": Dictionary, "reason": String }.
func _read_save(file_path: String) -> Dictionary:
	var out: Dictionary = {"result": LoadResult.MISSING, "data": {}, "reason": ""}
	if not FileAccess.file_exists(file_path):
		return out
	out.result = LoadResult.BAD
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(file_path))
	if not parsed is Dictionary:
		out.reason = "not a JSON object"
		return out
	var data: Dictionary = parsed
	if data.has("version") and not (_is_whole(data.version) and data.version >= 1):
		out.reason = "version is not a whole number >= 1"
		return out
	if int(data.get("version", 1)) > SAVE_VERSION:
		out.result = LoadResult.NEWER
		return out
	if not data.get("state") is Dictionary:
		out.reason = "state is not an object"
		return out
	data = migrate(data)
	var problem: String = state_problem(data.state)
	if problem != "":
		out.reason = problem
		return out
	out.result = LoadResult.LOADED
	out.data = data
	return out


## Moves `from` to `to`, replacing `to`. If a plain rename fails, the old `to` is moved
## to a backup first and put back if the move still fails, so it is never just deleted.
func _replace_file(from: String, to: String) -> Error:
	var err: Error = DirAccess.rename_absolute(from, to)
	if err == OK or not FileAccess.file_exists(to):
		return err
	var backup: String = to + BACKUP_SUFFIX
	if FileAccess.file_exists(backup):
		DirAccess.remove_absolute(backup)
	var backup_err: Error = DirAccess.rename_absolute(to, backup)
	if backup_err != OK:
		return backup_err
	err = DirAccess.rename_absolute(from, to)
	if err == OK:
		DirAccess.remove_absolute(backup)
	else:
		DirAccess.rename_absolute(backup, to)
	return err


func _keep_bad_save(path: String) -> void:
	var base: String = "%s%s-%d" % [path, BAD_SUFFIX, int(Time.get_unix_time_from_system() * 1000.0)]
	var bad_path: String = base
	var n: int = 1
	while FileAccess.file_exists(bad_path):
		bad_path = "%s-%d" % [base, n]
		n += 1
	DirAccess.rename_absolute(path, bad_path)


func _is_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


func _is_whole(value: Variant) -> bool:
	return _is_number(value) and float(value) == floorf(float(value))
