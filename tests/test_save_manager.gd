extends GdUnitTestSuite
## Saves and loads real files under user://, never the real save path.

const TEST_PATH := "user://test_save_manager.json"


func before_test() -> void:
	GameState.new_game()
	_cleanup()


func after_test() -> void:
	_cleanup()
	GameState.new_game()


func _cleanup() -> void:
	SaveManager.delete_save(TEST_PATH)
	for bad_path: String in _bad_files():
		DirAccess.remove_absolute(bad_path)
	if DirAccess.dir_exists_absolute(TEST_PATH + SaveManager.TMP_SUFFIX):
		DirAccess.remove_absolute(TEST_PATH + SaveManager.TMP_SUFFIX)


## Every kept ".bad" copy of the test save.
func _bad_files() -> Array[String]:
	var out: Array[String] = []
	var prefix: String = TEST_PATH.get_file() + SaveManager.BAD_SUFFIX
	for file_name: String in DirAccess.get_files_at(TEST_PATH.get_base_dir()):
		if file_name.begins_with(prefix):
			out.append(TEST_PATH.get_base_dir().path_join(file_name))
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


func test_save_writes_versioned_json() -> void:
	assert_bool(SaveManager.save_game(TEST_PATH)).is_true()
	assert_bool(FileAccess.file_exists(TEST_PATH)).is_true()
	assert_bool(FileAccess.file_exists(TEST_PATH + SaveManager.TMP_SUFFIX)).is_false()
	var data: Dictionary = _read_json(TEST_PATH)
	assert_int(int(data.get("version", -1))).is_equal(SaveManager.SAVE_VERSION)
	assert_bool(data.has("saved_at")).is_true()
	assert_bool(data.get("state") is Dictionary).is_true()


func test_save_and_load_round_trip() -> void:
	_make_progress()
	var before: Dictionary = GameState.to_dict()
	assert_bool(SaveManager.save_game(TEST_PATH)).is_true()
	GameState.new_game()
	assert_bool(GameState.is_unlocked(&"fernfox")).is_false()

	assert_bool(SaveManager.load_game(TEST_PATH)).is_true()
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
	SaveManager.save_game(TEST_PATH)
	GameState.new_game()
	SaveManager.load_game(TEST_PATH)
	# JSON has no ints or StringNames; GameState must get its own types back.
	assert_int(typeof(GameState.creatures[&"mossling"].level)).is_equal(TYPE_INT)
	assert_int(typeof(GameState.materials.keys()[0])).is_equal(TYPE_STRING_NAME)
	assert_int(typeof(GameState.materials[&"amber_sap"])).is_equal(TYPE_INT)
	assert_int(typeof(GameState.current_area)).is_equal(TYPE_STRING_NAME)


func test_save_overwrites_existing_file() -> void:
	SaveManager.save_game(TEST_PATH)
	GameState.add_material(&"amber_sap", 3)
	assert_bool(SaveManager.save_game(TEST_PATH)).is_true()
	GameState.new_game()
	SaveManager.load_game(TEST_PATH)
	assert_int(GameState.material_count(&"amber_sap")).is_equal(3)


func test_load_emits_game_loaded() -> void:
	SaveManager.save_game(TEST_PATH)
	var calls: Array[int] = [0]
	var on_loaded: Callable = func() -> void: calls[0] += 1
	EventBus.game_loaded.connect(on_loaded)
	SaveManager.load_game(TEST_PATH)
	EventBus.game_loaded.disconnect(on_loaded)
	assert_int(calls[0]).is_equal(1)


func test_load_without_file_keeps_new_game() -> void:
	var before: Dictionary = GameState.to_dict()
	assert_bool(SaveManager.load_game(TEST_PATH)).is_false()
	assert_dict(GameState.to_dict()).is_equal(before)


func test_corrupt_file_is_kept_and_state_untouched() -> void:
	GameState.add_material(&"amber_sap", 4)
	var before: Dictionary = GameState.to_dict()
	_write_text(TEST_PATH, "{ this is not json")
	assert_bool(SaveManager.load_game(TEST_PATH)).is_false()
	assert_dict(GameState.to_dict()).is_equal(before)
	assert_bool(FileAccess.file_exists(TEST_PATH)).is_false()
	assert_int(_bad_files().size()).is_equal(1)


func test_save_from_newer_version_is_kept_and_never_overwritten() -> void:
	var text: String = JSON.stringify({"version": SaveManager.SAVE_VERSION + 1, "state": {"team_slots": 6}})
	_write_text(TEST_PATH, text)
	assert_bool(SaveManager.load_game(TEST_PATH)).is_false()
	assert_int(GameState.team_slots).is_equal(1)
	assert_bool(SaveManager.enabled).is_false()
	# Left in place, not moved to .bad, and saving over it is refused.
	assert_int(_bad_files().size()).is_equal(0)
	assert_bool(SaveManager.save_game(TEST_PATH)).is_false()
	assert_str(FileAccess.get_file_as_string(TEST_PATH)).is_equal(text)
	# Deleting the save on purpose lifts the lock.
	SaveManager.delete_save(TEST_PATH)
	assert_bool(SaveManager.save_game(TEST_PATH)).is_true()


func test_bad_saves_never_overwrite_each_other() -> void:
	_write_text(TEST_PATH, "first broken save")
	SaveManager.load_game(TEST_PATH)
	_write_text(TEST_PATH, "second broken save")
	SaveManager.load_game(TEST_PATH)
	var kept: Array[String] = _bad_files()
	assert_int(kept.size()).is_equal(2)
	var texts: Array[String] = []
	for bad_path: String in kept:
		texts.append(FileAccess.get_file_as_string(bad_path))
	assert_array(texts).contains_exactly_in_any_order(["first broken save", "second broken save"])


func test_badly_formed_saves_are_rejected() -> void:
	var cases: Array[String] = [
		'{"version": null, "state": {}}',
		'{"version": "1", "state": {}}',
		'{"version": 0.5, "state": {}}',
		'{"state": []}',
		'{"state": {"creatures": [1, 2]}}',
		'{"state": {"creatures": {"mossling": 3}}}',
		'{"state": {"creatures": {"mossling": {"level": "high"}}}}',
		'{"state": {"creatures": {"mossling": {"level": 0}}}}',
		'{"state": {"creatures": {"mossling": {"xp": null}}}}',
		'{"state": {"creatures": {"mossling": {"rainbow": "yes"}}}}',
		'{"state": {"team": "mossling"}}',
		'{"state": {"team": [1]}}',
		'{"state": {"team_slots": 99}}',
		'{"state": {"team_slots": null}}',
		'{"state": {"materials": [3]}}',
		'{"state": {"materials": {"leaf_fiber": -1}}}',
		'{"state": {"skills": {"quick_study": "two"}}}',
		'{"state": {"unlocked_areas": "forest"}}',
		'{"state": {"current_area": 3}}',
		'{"state": {"completed": "no"}}',
	]
	var before: Dictionary = GameState.to_dict()
	for text: String in cases:
		_write_text(TEST_PATH, text)
		assert_bool(SaveManager.load_game(TEST_PATH)).override_failure_message(text).is_false()
		assert_dict(GameState.to_dict()).override_failure_message(text).is_equal(before)
		assert_bool(FileAccess.file_exists(TEST_PATH)).override_failure_message(text).is_false()
	assert_int(_bad_files().size()).is_equal(cases.size())


func test_write_failure_keeps_old_save() -> void:
	GameState.add_material(&"amber_sap", 2)
	SaveManager.save_game(TEST_PATH)
	var good: String = FileAccess.get_file_as_string(TEST_PATH)
	# A folder where the temp file should go makes the write fail.
	DirAccess.make_dir_absolute(TEST_PATH + SaveManager.TMP_SUFFIX)
	GameState.add_material(&"amber_sap", 5)
	assert_bool(SaveManager.save_game(TEST_PATH)).is_false()
	assert_str(FileAccess.get_file_as_string(TEST_PATH)).is_equal(good)


func test_overwrite_leaves_no_temp_or_backup() -> void:
	SaveManager.save_game(TEST_PATH)
	assert_bool(SaveManager.save_game(TEST_PATH)).is_true()
	assert_bool(FileAccess.file_exists(TEST_PATH + SaveManager.TMP_SUFFIX)).is_false()
	assert_bool(FileAccess.file_exists(TEST_PATH + SaveManager.BACKUP_SUFFIX)).is_false()


func test_recovers_from_temp_file_when_save_is_missing() -> void:
	GameState.add_material(&"amber_sap", 6)
	SaveManager.save_game(TEST_PATH)
	DirAccess.rename_absolute(TEST_PATH, TEST_PATH + SaveManager.TMP_SUFFIX)
	GameState.new_game()
	assert_bool(SaveManager.load_game(TEST_PATH)).is_true()
	assert_int(GameState.material_count(&"amber_sap")).is_equal(6)
	assert_bool(FileAccess.file_exists(TEST_PATH)).is_true()
	assert_bool(FileAccess.file_exists(TEST_PATH + SaveManager.TMP_SUFFIX)).is_false()


func test_recovers_from_backup_when_temp_is_truncated() -> void:
	GameState.add_material(&"amber_sap", 8)
	SaveManager.save_game(TEST_PATH)
	DirAccess.rename_absolute(TEST_PATH, TEST_PATH + SaveManager.BACKUP_SUFFIX)
	_write_text(TEST_PATH + SaveManager.TMP_SUFFIX, '{"version": 1, "sta')
	GameState.new_game()
	assert_bool(SaveManager.load_game(TEST_PATH)).is_true()
	assert_int(GameState.material_count(&"amber_sap")).is_equal(8)
	assert_bool(FileAccess.file_exists(TEST_PATH)).is_true()


func test_migrate_brings_save_to_current_version() -> void:
	var data: Dictionary = SaveManager.migrate({"state": {}})
	assert_int(int(data.version)).is_equal(SaveManager.SAVE_VERSION)


func test_load_old_save_without_version() -> void:
	var state: Dictionary = {
		"creatures": {"mossling": {"level": 3, "xp": 1.5, "banked_xp": 0.0, "rainbow": true}},
		"team": ["mossling"],
		"team_slots": 1,
		"materials": {"leaf_fiber": 12},
	}
	_write_text(TEST_PATH, JSON.stringify({"state": state}))
	assert_bool(SaveManager.load_game(TEST_PATH)).is_true()
	assert_int(GameState.level_of(&"mossling")).is_equal(3)
	assert_bool(GameState.is_rainbow(&"mossling")).is_true()
	assert_int(GameState.material_count(&"leaf_fiber")).is_equal(12)
	# Missing keys fall back to new-game defaults.
	assert_array(GameState.unlocked_areas).contains_exactly([GameState.STARTER_AREA])
	assert_int(GameState.skills.size()).is_equal(0)
