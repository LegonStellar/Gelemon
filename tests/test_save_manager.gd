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
	var bad_path: String = TEST_PATH + SaveManager.BAD_SUFFIX
	if FileAccess.file_exists(bad_path):
		DirAccess.remove_absolute(bad_path)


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
	assert_bool(FileAccess.file_exists(TEST_PATH + SaveManager.BAD_SUFFIX)).is_true()


func test_save_from_newer_version_is_not_loaded() -> void:
	var data: Dictionary = {"version": SaveManager.SAVE_VERSION + 1, "state": {"team_slots": 6}}
	_write_text(TEST_PATH, JSON.stringify(data))
	assert_bool(SaveManager.load_game(TEST_PATH)).is_false()
	assert_int(GameState.team_slots).is_equal(1)
	assert_bool(FileAccess.file_exists(TEST_PATH + SaveManager.BAD_SUFFIX)).is_true()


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
