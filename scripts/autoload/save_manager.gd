extends Node
## Saves GameState as versioned JSON. Autosaves every 30 s, when the window closes and
## when the app is paused. No offline progress: Gelemon only progresses while you play,
## so "saved_at" is stored for information only and never used to grant progress.

const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 1
const AUTOSAVE_SECONDS := 30.0
## Suffix for the temp file written before the real save is replaced.
const TMP_SUFFIX := ".tmp"
## Suffix for a save we could not read, kept so autosave never overwrites it.
const BAD_SUFFIX := ".bad"

var _timer: Timer
## Off while GdUnit4 tests run, so tests never overwrite your real save.
var enabled: bool = true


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
	save_game()


## Builds the JSON-ready save data for the current GameState.
func make_save_data() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"saved_at": Time.get_unix_time_from_system(),
		"state": GameState.to_dict(),
	}


## Writes GameState to `path`. Returns true on success.
## Writes a temp file first so a crash mid-save never corrupts the real save.
func save_game(path: String = SAVE_PATH) -> bool:
	var tmp_path: String = path + TMP_SUFFIX
	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_error("Save failed: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(make_save_data(), "\t"))
	file.close()
	var err: Error = DirAccess.rename_absolute(tmp_path, path)
	if err != OK and FileAccess.file_exists(path):
		# Some platforms refuse to rename over an existing file.
		DirAccess.remove_absolute(path)
		err = DirAccess.rename_absolute(tmp_path, path)
	if err != OK:
		push_error("Save failed: could not move temp file (%s)" % error_string(err))
		return false
	return true


## Returns true if a save was loaded. With no save file, GameState keeps its new game.
## A save that cannot be read is kept as `<path>.bad` and GameState is left untouched.
func load_game(path: String = SAVE_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY or typeof(parsed.get("state")) != TYPE_DICTIONARY:
		push_error("Save file is not valid save JSON, starting a new game.")
		_keep_bad_save(path)
		return false
	var data: Dictionary = parsed
	if int(data.get("version", 1)) > SAVE_VERSION:
		push_error("Save file is from a newer version of Gelemon (v%d), starting a new game." % int(data.version))
		_keep_bad_save(path)
		return false
	data = migrate(data)
	GameState.from_dict(data.state)
	EventBus.game_loaded.emit()
	return true


## Removes the save file and its temp file, if any.
func delete_save(path: String = SAVE_PATH) -> void:
	for p: String in [path, path + TMP_SUFFIX]:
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


func _keep_bad_save(path: String) -> void:
	var bad_path: String = path + BAD_SUFFIX
	if FileAccess.file_exists(bad_path):
		DirAccess.remove_absolute(bad_path)
	DirAccess.rename_absolute(path, bad_path)
