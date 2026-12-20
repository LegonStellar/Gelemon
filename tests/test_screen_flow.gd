extends GdUnitTestSuite
## P3-5: screen switching in Main: arena -> skill tree -> team, the area bar, the settings
## panel from the arena and the skill tree, and "Save and return to main menu".

const MAIN_SCENE := preload("res://scenes/main/main.tscn")
const TEST_ROOT := "user://test_flow"

var _dir: String = ""
var _main: Main
var _volume_before: float = 1.0


func before() -> void:
	var run_id: String = "%d_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec(), randi()]
	_dir = TEST_ROOT.path_join("flow_" + run_id)
	DirAccess.make_dir_recursive_absolute(_dir)


func after() -> void:
	DirAccess.remove_absolute(_dir)
	DirAccess.remove_absolute(TEST_ROOT)


func before_test() -> void:
	_volume_before = Settings.current_volume()
	GameState.new_game()
	_main = auto_free(MAIN_SCENE.instantiate())
	_main.save_path = _dir.path_join("save.json")
	_main.settings_path = _dir.path_join("settings.cfg")
	add_child(_main)


func after_test() -> void:
	Settings.apply_volume(_volume_before)
	SaveManager.session_active = false
	SaveManager.delete_save(_main.save_path)
	for file: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(file))


func _press(button: Button) -> void:
	button.pressed.emit()
	await await_idle_frame()


func _esc() -> InputEventAction:
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	return esc


func test_starts_on_the_arena_with_autosave_on() -> void:
	assert_int(_main.current_screen()).is_equal(Main.Screen.ARENA)
	assert_object(_main.arena).is_not_null()
	assert_bool(_main.arena.is_inside_tree()).is_true()
	assert_bool(SaveManager.session_active).is_true()


func test_arena_button_opens_the_skill_tree_and_frees_the_arena() -> void:
	var old_arena := _main.arena
	await _press(_main.arena.hud._skill_tree_button)
	assert_int(_main.current_screen()).is_equal(Main.Screen.SKILL_TREE)
	assert_object(_main.arena).is_null()
	assert_bool(is_instance_valid(old_arena) and old_arena.is_inside_tree()).is_false()


func test_closing_the_skill_tree_reloads_the_arena() -> void:
	var old_arena := _main.arena
	_main.open_skill_tree()
	_main.skill_tree.close_requested.emit()
	await await_idle_frame()
	assert_int(_main.current_screen()).is_equal(Main.Screen.ARENA)
	assert_object(_main.arena).is_not_same(old_arena)
	assert_object(_main.skill_tree).is_null()


func test_skill_tree_close_button_and_esc() -> void:
	_main.open_skill_tree()
	await _press(_main.skill_tree._close_button)
	assert_int(_main.current_screen()).is_equal(Main.Screen.ARENA)
	_main.open_skill_tree()
	_main.skill_tree._unhandled_input(_esc())
	await await_idle_frame()
	assert_int(_main.current_screen()).is_equal(Main.Screen.ARENA)


func test_team_screen_opens_from_skill_tree_and_closes_back_to_it() -> void:
	_main.open_skill_tree()
	var tree := _main.skill_tree
	_main.skill_tree.team_requested.emit()
	await await_idle_frame()
	assert_int(_main.current_screen()).is_equal(Main.Screen.TEAM)
	assert_bool(tree.visible).is_false()
	(_main.overlay as TeamScreen).close_requested.emit()
	await await_idle_frame()
	assert_int(_main.current_screen()).is_equal(Main.Screen.SKILL_TREE)
	# The same skill tree comes back, with its view kept.
	assert_object(_main.skill_tree).is_same(tree)
	assert_bool(tree.visible).is_true()
	assert_object(_main.overlay).is_null()


func test_team_change_shows_in_the_reloaded_arena() -> void:
	GameState.add_team_slot()
	GameState.unlock_creature(&"fernfox")
	_main.open_skill_tree()
	_main.open_team()
	(_main.overlay as TeamScreen).place_in_slot(&"fernfox", -1, 1)
	_main.open_skill_tree()
	_main.open_arena()
	assert_object(_main.arena.team.unit_for(&"fernfox")).is_not_null()


func test_area_bar_travel_reloads_the_arena_there() -> void:
	var target: AreaDef = Content.areas_in_order()[1]
	GameState.unlock_area(target.id)
	var old_arena := _main.arena
	_main.arena.hud._area_bar.button_for(target.id).pressed.emit()
	await await_idle_frame()
	assert_int(_main.current_screen()).is_equal(Main.Screen.ARENA)
	assert_object(_main.arena).is_not_same(old_arena)
	assert_str(String(_main.arena.area_id)).is_equal(String(target.id))


func test_only_one_screen_receives_esc() -> void:
	_main.open_skill_tree()
	_main.open_team()
	# The hidden skill tree ignores Esc; only the team screen acts on it.
	_main.skill_tree._unhandled_input(_esc())
	await await_idle_frame()
	assert_int(_main.current_screen()).is_equal(Main.Screen.TEAM)


func test_cog_in_arena_opens_settings_and_pauses_the_arena() -> void:
	await _press(_main.arena.hud._cog_button)
	assert_object(_main.settings).is_not_null()
	assert_bool(_main.settings.is_inside_tree()).is_true()
	assert_int(_main.arena.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	assert_int(_main.current_screen()).is_equal(Main.Screen.ARENA)
	# Esc closes the panel and the arena runs again.
	_main.settings._unhandled_input(_esc())
	await await_idle_frame()
	assert_object(_main.settings).is_null()
	assert_int(_main.arena.process_mode).is_equal(Node.PROCESS_MODE_INHERIT)


func test_cog_in_skill_tree_opens_settings_over_it() -> void:
	_main.open_skill_tree()
	_main.skill_tree.settings_requested.emit()
	await await_idle_frame()
	assert_object(_main.settings).is_not_null()
	assert_int(_main.current_screen()).is_equal(Main.Screen.SKILL_TREE)
	await _press(_main.settings._close_button)
	assert_object(_main.settings).is_null()
	assert_int(_main.current_screen()).is_equal(Main.Screen.SKILL_TREE)


func test_save_and_return_saves_game_and_settings() -> void:
	GameState.add_material(&"leaf_fiber", 31)
	_main.open_settings()
	_main.settings.set_volume(0.4)
	var returned := [0]
	_main.returned_to_menu.connect(func() -> void: returned[0] += 1)
	await _press(_main.settings._return_button)
	assert_int(returned[0]).is_equal(1)
	assert_bool(SaveManager.session_active).is_false()
	assert_bool(FileAccess.file_exists(_main.save_path)).is_true()
	assert_float(Settings.load_volume(_main.settings_path)).is_equal_approx(0.4, 0.001)
	GameState.new_game()
	assert_bool(SaveManager.load_game(_main.save_path)).is_true()
	assert_int(GameState.material_count(&"leaf_fiber")).is_equal(31)


func test_save_and_return_stays_in_game_when_the_save_is_locked() -> void:
	SaveManager._lock(_main.save_path)
	_main.open_settings()
	var returned := [0]
	_main.returned_to_menu.connect(func() -> void: returned[0] += 1)
	await _press(_main.settings._return_button)
	assert_int(returned[0]).is_equal(0)
	assert_bool(SaveManager.session_active).is_true()
	assert_object(_main.settings).is_not_null()
	assert_str(_main.settings.error_text()).is_equal(Main.SAVE_FAILED_TEXT)
	assert_bool(FileAccess.file_exists(_main.save_path)).is_false()


func test_save_and_return_stays_in_game_when_the_save_cannot_be_written() -> void:
	_main.save_path = _dir.path_join("no_such_folder").path_join("save.json")
	_main.open_settings()
	assert_bool(_main.save_and_return_to_menu()).is_false()
	assert_bool(SaveManager.session_active).is_true()
	assert_str(_main.settings.error_text()).is_equal(Main.SAVE_FAILED_TEXT)
