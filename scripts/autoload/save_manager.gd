extends Node
## Saves GameState as versioned JSON. Autosaves every 30 s and when the window closes.
## No offline progress: Gelemon only progresses while you play.

const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 1
const AUTOSAVE_SECONDS := 30.0

var _timer: Timer
## Off while GdUnit4 tests run, so tests never overwrite your real save.
var enabled := true


func _ready() -> void:
	for arg in OS.get_cmdline_args():
		if "gdUnit4" in arg:
			enabled = false
	if not enabled:
		return
	_timer = Timer.new()
	_timer.wait_time = AUTOSAVE_SECONDS
	_timer.autostart = true
	_timer.timeout.connect(save_game)
	add_child(_timer)
	load_game()


func _notification(what: int) -> void:
	if enabled and what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()


func save_game(path: String = SAVE_PATH) -> bool:
	var data := {"version": SAVE_VERSION, "saved_at": Time.get_unix_time_from_system(), "state": GameState.to_dict()}
	var tmp_path := path + ".tmp"
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_error("Save failed: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	# Write to a temp file first so a crash mid-save never corrupts the real save.
	return DirAccess.rename_absolute(tmp_path, path) == OK


## Returns true if a save was loaded. With no save file, GameState keeps its new game.
func load_game(path: String = SAVE_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var text := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Save file is not valid JSON, starting a new game.")
		return false
	var data := migrate(parsed)
	GameState.from_dict(data.get("state", {}))
	EventBus.game_loaded.emit()
	return true


func delete_save(path: String = SAVE_PATH) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


## Upgrades old save data one version at a time. Add a step here whenever SAVE_VERSION goes up.
func migrate(data: Dictionary) -> Dictionary:
	var version := int(data.get("version", 1))
	# Example for the future:
	# if version == 1:
	#     data.state["new_field"] = default_value
	#     version = 2
	data.version = version
	return data
