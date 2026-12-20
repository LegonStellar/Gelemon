extends Node
## Saves GameState as versioned JSON. Autosaves every 30 s, when the window closes and
## when the app is paused. No offline progress: Gelemon only progresses while you play,
## so "saved_at" is stored for information only and never used to grant progress.
## Automatic saves (timer, window close, app pause) happen only while a game is running
## (session_active, P3-5): never on the start screen, and never before New game or Continue.

enum LoadResult { LOADED, MISSING, BAD, NEWER }

const SAVE_PATH := "user://save.json"
## 2 (P3-10): creature entries no longer have "banked_xp"; it is paid in when a v1 save loads.
## 3 (P4-10): the skill tree star. A new game owns the centre and starter area unlock nodes;
## older saves are given them when they load.
## 4 (P4-12): the forest "*_bond" nodes, which boosted one creature each, were renamed when
## they became tier and area boosts; their ranks move to the new ids (RENAMED_SKILLS_V4).
const SAVE_VERSION := 4
## Old skill id -> new skill id, for the version 3 -> 4 migration (P4-12).
const RENAMED_SKILLS_V4: Dictionary[String, String] = {
	"mossling_bond": "common_strength",
	"sproutkin_bond": "common_lessons",
	"fernfox_bond": "forest_chorus",
	"barkbeetle_bond": "uncommon_strength",
	"glowcap_bond": "uncommon_rhythm",
	"thornback_bond": "rare_strength",
	"elderwisp_bond": "rare_glimmer",
}
const AUTOSAVE_SECONDS := 30.0
## Suffix for the temp file written before the real save is replaced.
const TMP_SUFFIX := ".tmp"
## Suffix for the previous save, kept on every save so a lost new file can be recovered.
const BACKUP_SUFFIX := ".bak"
## Prefix of the suffix for a save we could not read, kept so autosave never overwrites it.
## The full name is unique: "<path>.bad-<unix ms>[-n]".
const BAD_SUFFIX := ".bad"
## Largest whole number a JSON (double) value holds exactly: 2^53.
const MAX_SAFE_INT := 9007199254740992

var _timer: Timer
## When false, nothing saves automatically. Off while GdUnit4 tests run (so tests never
## overwrite your real save), in tools that set it, and after finding a newer-version save.
var enabled: bool = true
## Folder for kept ".bad" saves. Empty means next to the save itself.
var bad_save_dir: String = ""
## Paths holding a save that must not be overwritten (newer build, or a broken save that
## could not be kept). save_game refuses to write over them.
var _locked_paths: Dictionary = {}
## True while a game is running (set by the start screen and the screen flow). Off at launch,
## so the start screen never writes a save; on after New game or Continue; off again on
## returning to the main menu.
var session_active: bool = false
## Where automatic saves go. Tests point it at a scratch file.
var autosave_path: String = SAVE_PATH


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
	if not should_autosave():
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save_game(autosave_path)


## True when automatic saves may write: saving is enabled and a game is running.
func should_autosave() -> bool:
	return enabled and session_active


func _on_autosave_timeout() -> void:
	if should_autosave():
		save_game(autosave_path)


## Builds the JSON-ready save data for the current GameState.
func make_save_data() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"saved_at": Time.get_unix_time_from_system(),
		"state": GameState.to_dict(),
	}


## Writes GameState to `path`. Returns true on success. The old save is only replaced
## once the new one is fully written, and it is kept as `<path>.bak` so load_game can
## fall back to it if the new file is lost (Godot cannot fsync).
func save_game(path: String = SAVE_PATH) -> bool:
	if _locked_paths.has(path):
		push_warning("Not saving: %s holds a save that must not be overwritten." % path)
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
	var err: Error = _rotate_in(tmp_path, path)
	if err != OK:
		push_error("Save failed: could not move temp file (%s)" % error_string(err))
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(tmp_path)
		return false
	return true


## Returns true if a save was loaded. With no save file, GameState keeps its new game.
## If `path` is missing or broken, the temp file of an interrupted save or the previous
## save (`.bak`) is used instead. A broken save is kept under a unique ".bad" name.
## A save from a newer version is left in place and saving is turned off for the session.
func load_game(path: String = SAVE_PATH) -> bool:
	var read: Dictionary = _read_save(path)
	match read.result:
		LoadResult.NEWER:
			push_error("Save file is from a newer version of Gelemon, not loading it and not saving this session.")
			_lock(path)
			return false
		LoadResult.BAD:
			push_error("Save file is broken (%s)." % read.reason)
			_keep_bad_save(path)
	if read.result != LoadResult.LOADED:
		read = _recover(path)
		if read.result != LoadResult.LOADED:
			return false
	var data: Dictionary = read.data
	GameState.from_dict(data.state)
	EventBus.game_loaded.emit()
	return true


## True if save_game refuses to write to `path` (it holds a save from a newer build, or a
## broken save that could not be kept).
func is_locked(path: String = SAVE_PATH) -> bool:
	return _locked_paths.has(path)


## Removes the save file and its temp and backup files, if any, and unlocks the path.
## Kept ".bad" files stay.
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
	if version == 1:
		_pay_banked_xp(data.state)
		version = 2
	if version == 2:
		_grant_start_skills(data.state)
		version = 3
	if version == 3:
		_rename_skills(data.state, RENAMED_SKILLS_V4)
		version = 4
	data.version = version
	return data


## Version 1 -> 2 (P3-10): XP is no longer banked for creatures off the team. Each creature's
## "banked_xp" is paid into it (levelling it up as add_xp would) and the field is dropped.
## Entries with a bad level, xp or banked_xp are left alone for state_problem to reject.
func _pay_banked_xp(state: Dictionary) -> void:
	var creature_entries: Variant = state.get("creatures")
	if not creature_entries is Dictionary:
		return
	for key: Variant in creature_entries:
		var entry: Variant = creature_entries[key]
		if not entry is Dictionary or not entry.has("banked_xp"):
			continue
		var banked: Variant = entry.banked_xp
		var level: Variant = entry.get("level", 1)
		var xp: Variant = entry.get("xp", 0.0)
		if not (_is_number(banked) and banked >= 0.0) or not _is_whole_in(level, 1, StatMath.MAX_LEVEL) \
				or not (_is_number(xp) and xp >= 0.0):
			continue
		entry.level = int(level)
		entry.xp = float(xp)
		if banked > 0.0:
			GameState.apply_xp(entry, float(banked))
		entry.erase("banked_xp")


## Version 2 -> 3 (P4-10): every game owns the skill tree's start nodes (the centre and the
## starter area's unlock node). Older saves get them at rank 1; a bad "skills" entry is left
## for state_problem to reject.
func _grant_start_skills(state: Dictionary) -> void:
	if not state.has("skills"):
		state.skills = {}
	if not state.skills is Dictionary:
		return
	for id: StringName in GameState.start_skill_ids():
		var key := String(id)
		var rank: Variant = state.skills.get(key, 0)
		if _is_number(rank) and rank < 1:
			state.skills[key] = 1


## Version 3 -> 4 (P4-12): moves the ranks of renamed skill nodes to their new ids. If a save
## somehow holds both ids, the higher rank is kept. A bad "skills" entry is left for
## state_problem to reject.
func _rename_skills(state: Dictionary, renames: Dictionary[String, String]) -> void:
	if not state.get("skills") is Dictionary:
		return
	var skills: Dictionary = state.skills
	for old_id: String in renames:
		if not skills.has(old_id):
			continue
		var rank: Variant = skills[old_id]
		skills.erase(old_id)
		var new_id: String = renames[old_id]
		var existing: Variant = skills.get(new_id, 0)
		if _is_number(rank) and _is_number(existing) and existing > rank:
			continue
		skills[new_id] = rank


## Returns "" if `state` can be given to GameState.from_dict, otherwise what is wrong.
## A state must have at least one unlocked creature and one team member.
func state_problem(state: Dictionary) -> String:
	if not state.get("creatures") is Dictionary or state.creatures.is_empty():
		return "no unlocked creatures"
	for key: Variant in state.creatures:
		var entry: Variant = state.creatures[key]
		if not key is String or not entry is Dictionary:
			return "creature entry is not an object"
		if entry.has("level") and not _is_whole_in(entry.level, 1, StatMath.MAX_LEVEL):
			return "creature level is not a whole number from 1 to %d" % StatMath.MAX_LEVEL
		for field: String in ["xp", "banked_xp"]:
			if entry.has(field) and not (_is_number(entry[field]) and entry[field] >= 0.0):
				return "creature %s is not a number >= 0" % field
		if entry.has("rainbow") and not entry.rainbow is bool:
			return "creature rainbow is not true/false"
	if state.has("team_slots") and not _is_whole_in(state.team_slots, 1, GameState.MAX_TEAM_SLOTS):
		return "team_slots is out of range"
	for field: String in ["team", "unlocked_areas"]:
		if state.has(field):
			if not state[field] is Array:
				return "%s is not a list" % field
			for item: Variant in state[field]:
				if not item is String:
					return "%s has a non-text entry" % field
	if not state.has("team"):
		return "no team"
	if state.team.size() > int(state.get("team_slots", 1)):
		return "team is longer than team_slots"
	var members: Array[String] = []
	for id: String in state.team:
		if id == "":
			continue
		if not state.creatures.has(id):
			return "team member %s is not unlocked" % id
		if members.has(id):
			return "team member %s is in more than one slot" % id
		members.append(id)
	if members.is_empty():
		return "team is empty"
	for field: String in ["materials", "skills"]:
		if state.has(field):
			if not state[field] is Dictionary:
				return "%s is not an object" % field
			for key: Variant in state[field]:
				if not key is String or not _is_whole_in(state[field][key], 0, MAX_SAFE_INT):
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
	if data.has("version") and not _is_whole_in(data.version, 1, MAX_SAFE_INT):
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


## Tries the temp file, then the previous save. The first good one is loaded and, unless
## `path` is locked, moved into place as the main save.
func _recover(path: String) -> Dictionary:
	for candidate: String in [path + TMP_SUFFIX, path + BACKUP_SUFFIX]:
		var read: Dictionary = _read_save(candidate)
		if read.result != LoadResult.LOADED:
			continue
		push_warning("Save file missing or broken, recovered it from %s." % candidate)
		if not _locked_paths.has(path):
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
			DirAccess.rename_absolute(candidate, path)
		return read
	return {"result": LoadResult.MISSING, "data": {}, "reason": ""}


## Moves `from` to `to`. An existing `to` becomes `<to>.bak` (replacing the older backup)
## and is put back if the move fails, so it is never just deleted.
func _rotate_in(from: String, to: String) -> Error:
	var backup: String = to + BACKUP_SUFFIX
	if FileAccess.file_exists(to):
		if FileAccess.file_exists(backup):
			DirAccess.remove_absolute(backup)
		var backup_err: Error = DirAccess.rename_absolute(to, backup)
		if backup_err != OK:
			return backup_err
	var err: Error = DirAccess.rename_absolute(from, to)
	if err != OK and FileAccess.file_exists(backup) and not FileAccess.file_exists(to):
		DirAccess.rename_absolute(backup, to)
	return err


## Keeps a broken save under a unique ".bad" name (in bad_save_dir if set). Moves it,
## or copies it if the move fails. If both fail, the path is locked so it is never overwritten.
func _keep_bad_save(path: String) -> bool:
	var dir: String = bad_save_dir if bad_save_dir != "" else path.get_base_dir()
	var base: String = "%s%s-%d" % [dir.path_join(path.get_file()), BAD_SUFFIX, int(Time.get_unix_time_from_system() * 1000.0)]
	var bad_path: String = base
	var n: int = 1
	while FileAccess.file_exists(bad_path):
		bad_path = "%s-%d" % [base, n]
		n += 1
	if DirAccess.rename_absolute(path, bad_path) == OK:
		return true
	if DirAccess.copy_absolute(path, bad_path) == OK:
		return true
	push_error("Could not keep the broken save %s; not saving this session so it is not overwritten." % path)
	_lock(path)
	return false


## Stops all saving to `path`, and autosave, for the rest of the session.
func _lock(path: String) -> void:
	_locked_paths[path] = true
	enabled = false


func _is_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


## True for a whole number from `low` to `high`. Keep `high` <= MAX_SAFE_INT so int() is exact.
func _is_whole_in(value: Variant, low: int, high: int) -> bool:
	if not _is_number(value):
		return false
	var f: float = float(value)
	return f == floorf(f) and f >= low and f <= high
