extends GdUnitTestSuite
## Saves and loads real files under user://, never the real save path.
## Every git worktree of this project has the same project name, so they all share one
## user:// folder. Each run of this suite works in its own folder there, so suites running
## at the same time (or files left by a crashed run) never see each other's saves.

## Parent of every per-run test folder.
const TEST_ROOT := "user://test_saves"

## Folder for this run, unique per process and run. Set in before().
var _dir: String = ""
## The save file the tests use, inside _dir. Set in before().
var _save_path: String = ""


func before() -> void:
	var run_id: String = "%d_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec(), randi()]
	_dir = TEST_ROOT.path_join("save_manager_" + run_id)
	DirAccess.make_dir_recursive_absolute(_dir)
	_save_path = _dir.path_join("test_save.json")


func after() -> void:
	_cleanup()
	DirAccess.remove_absolute(_dir)
	# Removes the shared parent only when no other run is using it.
	DirAccess.remove_absolute(TEST_ROOT)


func before_test() -> void:
	GameState.new_game()
	_cleanup()


func after_test() -> void:
	_cleanup()
	GameState.new_game()


## Empties this run's folder: the save, its temp and backup files, and kept ".bad" copies.
func _cleanup() -> void:
	SaveManager.bad_save_dir = ""
	SaveManager.delete_save(_save_path)
	for file_name: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(file_name))
	for dir_name: String in DirAccess.get_directories_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(dir_name))


## Every kept ".bad" copy of the test save.
func _bad_files() -> Array[String]:
	var out: Array[String] = []
	var prefix: String = _save_path.get_file() + SaveManager.BAD_SUFFIX
	for file_name: String in DirAccess.get_files_at(_dir):
		if file_name.begins_with(prefix):
			out.append(_dir.path_join(file_name))
	return out


func _write_text(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _read_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


func _make_progress() -> void:
	GameState.unlock_creature(&"fernfox")
	GameState.make_rainbow(&"fernfox")
	GameState.add_xp(&"mossling", StatMath.xp_to_next(1) + 1.0)
	GameState.add_material(&"leaf_fiber", 500)
	GameState.add_material(&"amber_sap", 7)
	GameState.buy_skill(&"forest_might")
	GameState.add_team_slot()
	GameState.set_team_slot(1, &"fernfox")
	GameState.unlock_area(&"rift")
	GameState.travel_to(&"rift")


func test_autosave_is_off_during_tests() -> void:
	assert_bool(SaveManager.enabled).is_false()


## P4-14: no save versioning, so no "version" key.
func test_save_writes_json_without_a_version() -> void:
	assert_bool(SaveManager.save_game(_save_path)).is_true()
	assert_bool(FileAccess.file_exists(_save_path)).is_true()
	assert_bool(FileAccess.file_exists(_save_path + SaveManager.TMP_SUFFIX)).is_false()
	var data: Dictionary = _read_json(_save_path)
	assert_bool(data.has("version")).is_false()
	assert_bool(data.has("saved_at")).is_true()
	assert_bool(data.get("state") is Dictionary).is_true()


func test_save_and_load_round_trip() -> void:
	_make_progress()
	var before: Dictionary = GameState.to_dict()
	assert_bool(SaveManager.save_game(_save_path)).is_true()
	GameState.new_game()
	assert_bool(GameState.is_unlocked(&"fernfox")).is_false()

	assert_bool(SaveManager.load_game(_save_path)).is_true()
	assert_dict(GameState.to_dict()).is_equal(before)
	assert_bool(GameState.is_rainbow(&"fernfox")).is_true()
	assert_int(GameState.level_of(&"mossling")).is_equal(2)
	assert_int(GameState.material_count(&"amber_sap")).is_equal(7)
	assert_int(GameState.skill_rank(&"forest_might")).is_equal(1)
	assert_int(GameState.team_slots).is_equal(2)
	assert_array(GameState.team_members()).contains_exactly([&"mossling", &"fernfox"])
	assert_str(String(GameState.current_area)).is_equal("rift")


func test_loaded_values_have_game_types() -> void:
	_make_progress()
	SaveManager.save_game(_save_path)
	GameState.new_game()
	SaveManager.load_game(_save_path)
	# JSON has no ints or StringNames; GameState must get its own types back.
	assert_int(typeof(GameState.creatures[&"mossling"].level)).is_equal(TYPE_INT)
	assert_int(typeof(GameState.materials.keys()[0])).is_equal(TYPE_STRING_NAME)
	assert_int(typeof(GameState.materials[&"amber_sap"])).is_equal(TYPE_INT)
	assert_int(typeof(GameState.current_area)).is_equal(TYPE_STRING_NAME)


func test_save_overwrites_existing_file() -> void:
	SaveManager.save_game(_save_path)
	GameState.add_material(&"amber_sap", 3)
	assert_bool(SaveManager.save_game(_save_path)).is_true()
	GameState.new_game()
	SaveManager.load_game(_save_path)
	assert_int(GameState.material_count(&"amber_sap")).is_equal(3)


func test_load_emits_game_loaded() -> void:
	SaveManager.save_game(_save_path)
	var calls: Array[int] = [0]
	var on_loaded: Callable = func() -> void: calls[0] += 1
	EventBus.game_loaded.connect(on_loaded)
	SaveManager.load_game(_save_path)
	EventBus.game_loaded.disconnect(on_loaded)
	assert_int(calls[0]).is_equal(1)


func test_load_without_file_keeps_new_game() -> void:
	var before: Dictionary = GameState.to_dict()
	assert_bool(SaveManager.load_game(_save_path)).is_false()
	assert_dict(GameState.to_dict()).is_equal(before)


func test_corrupt_file_is_kept_and_state_untouched() -> void:
	GameState.add_material(&"amber_sap", 4)
	var before: Dictionary = GameState.to_dict()
	_write_text(_save_path, "{ this is not json")
	assert_bool(SaveManager.load_game(_save_path)).is_false()
	assert_dict(GameState.to_dict()).is_equal(before)
	assert_bool(FileAccess.file_exists(_save_path)).is_false()
	assert_int(_bad_files().size()).is_equal(1)


## P4-14: a "version" key left in an old file means nothing; the state still loads.
func test_version_field_in_a_file_is_ignored() -> void:
	_write_text(_save_path, JSON.stringify({"version": 99, "state": _valid_state()}))
	assert_bool(SaveManager.load_game(_save_path)).is_true()
	assert_array(GameState.team_members()).contains_exactly([&"mossling", &"fernfox"])
	assert_bool(SaveManager.enabled).is_false()  # off only because tests run
	assert_bool(SaveManager.is_locked(_save_path)).is_false()


func test_bad_saves_never_overwrite_each_other() -> void:
	_write_text(_save_path, "first broken save")
	SaveManager.load_game(_save_path)
	_write_text(_save_path, "second broken save")
	SaveManager.load_game(_save_path)
	var kept: Array[String] = _bad_files()
	assert_int(kept.size()).is_equal(2)
	var texts: Array[String] = []
	for bad_path: String in kept:
		texts.append(FileAccess.get_file_as_string(bad_path))
	assert_array(texts).contains_exactly_in_any_order(["first broken save", "second broken save"])


## A small valid save state; each bad case changes one thing in it.
func _valid_state() -> Dictionary:
	return {
		"creatures": {
			"mossling": {"level": 3, "xp": 1.5, "rainbow": false},
			"fernfox": {"level": 1, "xp": 0.0, "rainbow": true},
		},
		"team": ["mossling", "fernfox"],
		"team_slots": 2,
		"materials": {"leaf_fiber": 12},
		"skills": {"forest_might": 1},
		"unlocked_areas": ["forest"],
		"current_area": "forest",
		"completed": false,
	}


func _state_with(key: String, value: Variant) -> String:
	var state: Dictionary = _valid_state()
	state[key] = value
	return JSON.stringify({"state": state})


func _creature_with(key: String, value: Variant) -> String:
	var state: Dictionary = _valid_state()
	state.creatures.mossling[key] = value
	return JSON.stringify({"state": state})


func _without(key: String) -> String:
	var state: Dictionary = _valid_state()
	state.erase(key)
	return JSON.stringify({"state": state})


func _assert_rejected(cases: Array[String]) -> void:
	var before: Dictionary = GameState.to_dict()
	for text: String in cases:
		_write_text(_save_path, text)
		assert_bool(SaveManager.load_game(_save_path)).override_failure_message(text).is_false()
		assert_dict(GameState.to_dict()).override_failure_message(text).is_equal(before)
		assert_bool(FileAccess.file_exists(_save_path)).override_failure_message(text).is_false()
	assert_int(_bad_files().size()).is_equal(cases.size())


func test_valid_base_state_loads() -> void:
	_write_text(_save_path, JSON.stringify({"state": _valid_state()}))
	assert_bool(SaveManager.load_game(_save_path)).is_true()
	assert_array(GameState.team_members()).contains_exactly([&"mossling", &"fernfox"])


func test_badly_typed_saves_are_rejected() -> void:
	var state_text: String = JSON.stringify(_valid_state())
	_assert_rejected([
		'{"state": []}',
		_state_with("creatures", [1, 2]),
		_state_with("creatures", {"mossling": 3}),
		_creature_with("level", "high"),
		_creature_with("xp", null),
		_creature_with("rainbow", "yes"),
		_state_with("team", "mossling"),
		_state_with("team", [1]),
		_state_with("team_slots", null),
		_state_with("materials", [3]),
		_state_with("skills", {"forest_might": "two"}),
		_state_with("unlocked_areas", "forest"),
		_state_with("current_area", 3),
		_state_with("completed", "no"),
	])


func test_team_must_be_unlocked_creatures_without_duplicates() -> void:
	_assert_rejected([
		_state_with("team", ["mossling", "thornback"]),
		_state_with("team", ["mossling", "mossling"]),
		_state_with("team", ["mossling", "fernfox", ""]),
	])


func test_save_needs_a_creature_and_a_team_member() -> void:
	_assert_rejected([
		'{"state": {}}',
		_state_with("creatures", {}),
		_without("creatures"),
		_without("team"),
		_state_with("team", []),
		_state_with("team", ["", ""]),
	])


func test_numbers_must_be_in_safe_range() -> void:
	var state_text: String = JSON.stringify(_valid_state())
	_assert_rejected([
		_creature_with("level", 0),
		_creature_with("level", StatMath.MAX_LEVEL + 1),
		_creature_with("level", 1e20),
		_creature_with("xp", -1.0),
		_state_with("team_slots", GameState.MAX_TEAM_SLOTS + 1),
		_state_with("team_slots", 1e20),
		_state_with("materials", {"leaf_fiber": 1e20}),
		_state_with("materials", {"leaf_fiber": -1}),
		_state_with("skills", {"forest_might": 1e20}),
	])
	# The top of the range still loads.
	_write_text(_save_path, _creature_with("level", StatMath.MAX_LEVEL))
	assert_bool(SaveManager.load_game(_save_path)).is_true()
	assert_int(GameState.level_of(&"mossling")).is_equal(StatMath.MAX_LEVEL)


func test_broken_save_falls_back_to_previous_save() -> void:
	GameState.add_material(&"amber_sap", 4)
	SaveManager.save_game(_save_path)
	GameState.add_material(&"amber_sap", 1)
	SaveManager.save_game(_save_path)
	# Power cut after the rename: the new save is empty, the previous one is the .bak.
	_write_text(_save_path, "")
	GameState.new_game()
	assert_bool(SaveManager.load_game(_save_path)).is_true()
	assert_int(GameState.material_count(&"amber_sap")).is_equal(4)
	assert_int(_bad_files().size()).is_equal(1)
	assert_bool(SaveManager.state_problem(_read_json(_save_path).get("state", {})) == "").is_true()


func test_broken_save_falls_back_to_temp_file() -> void:
	GameState.add_material(&"amber_sap", 9)
	SaveManager.save_game(_save_path)
	DirAccess.rename_absolute(_save_path, _save_path + SaveManager.TMP_SUFFIX)
	_write_text(_save_path, "{ broken")
	GameState.new_game()
	assert_bool(SaveManager.load_game(_save_path)).is_true()
	assert_int(GameState.material_count(&"amber_sap")).is_equal(9)
	assert_int(_bad_files().size()).is_equal(1)
	assert_bool(FileAccess.file_exists(_save_path + SaveManager.TMP_SUFFIX)).is_false()


func test_unkeepable_broken_save_locks_saving() -> void:
	# A missing folder makes both the move and the copy to ".bad" fail.
	SaveManager.bad_save_dir = _dir.path_join("no_such_folder")
	_write_text(_save_path, "{ broken")
	assert_bool(SaveManager.load_game(_save_path)).is_false()
	assert_bool(SaveManager.enabled).is_false()
	assert_bool(SaveManager.save_game(_save_path)).is_false()
	assert_str(FileAccess.get_file_as_string(_save_path)).is_equal("{ broken")


func test_write_failure_keeps_old_save() -> void:
	GameState.add_material(&"amber_sap", 2)
	SaveManager.save_game(_save_path)
	var good: String = FileAccess.get_file_as_string(_save_path)
	# A folder where the temp file should go makes the write fail.
	DirAccess.make_dir_absolute(_save_path + SaveManager.TMP_SUFFIX)
	GameState.add_material(&"amber_sap", 5)
	assert_bool(SaveManager.save_game(_save_path)).is_false()
	assert_str(FileAccess.get_file_as_string(_save_path)).is_equal(good)


func test_save_keeps_previous_save_as_backup() -> void:
	GameState.add_material(&"amber_sap", 1)
	SaveManager.save_game(_save_path)
	assert_bool(FileAccess.file_exists(_save_path + SaveManager.BACKUP_SUFFIX)).is_false()
	GameState.add_material(&"amber_sap", 1)
	assert_bool(SaveManager.save_game(_save_path)).is_true()
	assert_bool(FileAccess.file_exists(_save_path + SaveManager.TMP_SUFFIX)).is_false()
	var backup: Dictionary = _read_json(_save_path + SaveManager.BACKUP_SUFFIX)
	assert_int(int(backup.state.materials.amber_sap)).is_equal(1)
	assert_int(int(_read_json(_save_path).state.materials.amber_sap)).is_equal(2)
	SaveManager.delete_save(_save_path)
	assert_bool(FileAccess.file_exists(_save_path + SaveManager.BACKUP_SUFFIX)).is_false()


func test_recovers_from_temp_file_when_save_is_missing() -> void:
	GameState.add_material(&"amber_sap", 6)
	SaveManager.save_game(_save_path)
	DirAccess.rename_absolute(_save_path, _save_path + SaveManager.TMP_SUFFIX)
	GameState.new_game()
	assert_bool(SaveManager.load_game(_save_path)).is_true()
	assert_int(GameState.material_count(&"amber_sap")).is_equal(6)
	assert_bool(FileAccess.file_exists(_save_path)).is_true()
	assert_bool(FileAccess.file_exists(_save_path + SaveManager.TMP_SUFFIX)).is_false()


func test_recovers_from_backup_when_temp_is_truncated() -> void:
	GameState.add_material(&"amber_sap", 8)
	SaveManager.save_game(_save_path)
	DirAccess.rename_absolute(_save_path, _save_path + SaveManager.BACKUP_SUFFIX)
	_write_text(_save_path + SaveManager.TMP_SUFFIX, '{"sta')
	GameState.new_game()
	assert_bool(SaveManager.load_game(_save_path)).is_true()
	assert_int(GameState.material_count(&"amber_sap")).is_equal(8)
	assert_bool(FileAccess.file_exists(_save_path)).is_true()


## P4-14: missing fields fall back to new-game values.
func test_load_save_with_missing_fields() -> void:
	var state: Dictionary = {
		"creatures": {"mossling": {"level": 3, "xp": 1.5, "rainbow": true}},
		"team": ["mossling"],
		"team_slots": 1,
		"materials": {"leaf_fiber": 12},
	}
	_write_text(_save_path, JSON.stringify({"state": state}))
	assert_bool(SaveManager.load_game(_save_path)).is_true()
	assert_int(GameState.level_of(&"mossling")).is_equal(3)
	assert_bool(GameState.is_rainbow(&"mossling")).is_true()
	assert_int(GameState.material_count(&"leaf_fiber")).is_equal(12)
	assert_array(GameState.unlocked_areas).contains_exactly([GameState.STARTER_AREA])
	# A game always owns the skill tree's start nodes.
	assert_array(GameState.skills.keys()).contains_exactly_in_any_order(GameState.start_skill_ids())


## P4-14: skill ids the tree no longer has (an old save) are dropped without errors; known
## ones keep their rank, cut to the node's max rank.
func test_save_with_unknown_skill_ids_loads() -> void:
	var state: Dictionary = _valid_state()
	state.skills = {"first_slot": 1, "forest_passage": 1, "fernfox_bond": 4, "quick_study": 3,
			"forest_might": 99}
	_write_text(_save_path, JSON.stringify({"state": state}))
	assert_bool(SaveManager.load_game(_save_path)).is_true()
	assert_bool(GameState.skills.has(&"fernfox_bond")).is_false()
	assert_bool(GameState.skills.has(&"quick_study")).is_false()
	assert_int(GameState.skill_rank(&"forest_might")).is_equal(Content.skill(&"forest_might").max_rank)
	assert_int(_bad_files().size()).is_equal(0)
	# Saving again writes only known nodes.
	assert_bool(SaveManager.save_game(_save_path)).is_true()
	var saved: Dictionary = _read_json(_save_path)
	for key: String in saved.state.skills:
		assert_object(Content.skill(StringName(key))).override_failure_message(key).is_not_null()


## P4-14: save versioning and its migrations are gone.
func test_save_manager_has_no_versioning() -> void:
	var constants: Dictionary = SaveManager.get_script().get_script_constant_map()
	for name: String in ["SAVE_VERSION", "RENAMED_SKILLS_V4"]:
		assert_bool(constants.has(name)).override_failure_message(name).is_false()
	assert_bool(SaveManager.has_method("migrate")).is_false()
	assert_bool(SaveManager.LoadResult.has("NEWER")).is_false()
