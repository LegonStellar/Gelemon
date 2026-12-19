extends GdUnitTestSuite
## P3-5: start screen menu (Continue, New game, Settings) and the volume setting.
## Works in its own folder under user://, never on the real save or settings file.

const TEST_ROOT := "user://test_start"

var _dir: String = ""
var _save_path: String = ""
var _settings_path: String = ""
var _volume_before: float = 1.0
var _screen: StartScreen


func before() -> void:
	var run_id: String = "%d_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec(), randi()]
	_dir = TEST_ROOT.path_join("start_" + run_id)
	DirAccess.make_dir_recursive_absolute(_dir)
	_save_path = _dir.path_join("save.json")
	_settings_path = _dir.path_join("settings.cfg")


func after() -> void:
	DirAccess.remove_absolute(_dir)
	DirAccess.remove_absolute(TEST_ROOT)


func before_test() -> void:
	_volume_before = Settings.current_volume()
	GameState.new_game()
	_screen = _make_screen()


func after_test() -> void:
	Settings.apply_volume(_volume_before)
	SaveManager.delete_save(_save_path)
	for file: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(file))


func _make_screen() -> StartScreen:
	var screen: StartScreen = auto_free(load("res://scenes/start/start_screen.tscn").instantiate())
	screen.save_path = _save_path
	screen.settings_path = _settings_path
	add_child(screen)
	return screen


func test_continue_disabled_without_a_save() -> void:
	assert_bool(_screen.has_save()).is_false()
	assert_bool(_screen._continue_button.disabled).is_true()
	assert_bool(_screen.continue_game()).is_false()
	assert_str(_screen._status_label.text).is_not_empty()


func test_continue_loads_the_save_and_starts() -> void:
	GameState.add_material(&"leaf_fiber", 42)
	assert_bool(SaveManager.save_game(_save_path)).is_true()
	GameState.new_game()
	_screen.refresh()
	assert_bool(_screen._continue_button.disabled).is_false()
	var started := [0]
	_screen.game_started.connect(func() -> void: started[0] += 1)
	assert_bool(_screen.continue_game()).is_true()
	assert_int(GameState.material_count(&"leaf_fiber")).is_equal(42)
	assert_int(started[0]).is_equal(1)


func test_new_game_resets_progress_and_saves() -> void:
	GameState.add_material(&"leaf_fiber", 9)
	var started := [0]
	_screen.game_started.connect(func() -> void: started[0] += 1)
	_screen.start_new_game()
	assert_int(GameState.material_count(&"leaf_fiber")).is_equal(0)
	assert_int(started[0]).is_equal(1)
	assert_bool(_screen.has_save()).is_true()


func test_new_game_asks_first_when_a_save_exists() -> void:
	assert_bool(SaveManager.save_game(_save_path)).is_true()
	var started := [0]
	_screen.game_started.connect(func() -> void: started[0] += 1)
	_screen._on_new_game_pressed()
	assert_int(started[0]).is_equal(0)
	assert_bool(_screen._confirm.visible).is_true()
	_screen._confirm.hide()


func test_starting_does_not_switch_scene_inside_a_test() -> void:
	var scene_before := get_tree().current_scene
	_screen.start_new_game()
	await await_idle_frame()
	assert_object(get_tree().current_scene).is_same(scene_before)


func test_settings_panel_toggles() -> void:
	assert_bool(_screen.is_settings_open()).is_false()
	_screen.show_settings()
	assert_bool(_screen.is_settings_open()).is_true()
	assert_bool(_screen._menu_box.visible).is_false()
	_screen.show_menu()
	assert_bool(_screen.is_settings_open()).is_false()


func test_volume_is_applied_and_stored() -> void:
	_screen.set_volume(0.5)
	assert_float(Settings.current_volume()).is_equal_approx(0.5, 0.001)
	assert_float(Settings.load_volume(_settings_path)).is_equal_approx(0.5, 0.001)
	assert_str(_screen._volume_label.text).is_equal("50 %")
	# A new start screen picks up the stored volume.
	var again := _make_screen()
	assert_float(again._volume_slider.value).is_equal_approx(0.5, 0.001)


func test_zero_volume_mutes() -> void:
	_screen.set_volume(0.0)
	assert_bool(AudioServer.is_bus_mute(Settings.MASTER_BUS)).is_true()
	assert_float(Settings.current_volume()).is_equal(0.0)
	Settings.apply_volume(0.3)
	assert_bool(AudioServer.is_bus_mute(Settings.MASTER_BUS)).is_false()


func test_settings_defaults_and_bad_values() -> void:
	assert_float(Settings.load_volume(_dir.path_join("missing.cfg"))).is_equal(Settings.DEFAULT_VOLUME)
	var config := ConfigFile.new()
	config.set_value(Settings.SECTION, Settings.KEY_VOLUME, "loud")
	config.save(_settings_path)
	assert_float(Settings.load_volume(_settings_path)).is_equal(Settings.DEFAULT_VOLUME)
	config.set_value(Settings.SECTION, Settings.KEY_VOLUME, 7.0)
	config.save(_settings_path)
	assert_float(Settings.load_volume(_settings_path)).is_equal(1.0)
