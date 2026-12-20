extends GdUnitTestSuite
## P3-5: start screen menu (Continue, New game, Settings), the shared settings panel, autosave
## being off on the start screen, and the creature background pool.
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
	# Tests never save for real: put SaveManager back the way the test run has it.
	SaveManager.enabled = false
	SaveManager.session_active = false
	SaveManager.autosave_path = SaveManager.SAVE_PATH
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
	assert_bool(SaveManager.session_active).is_false()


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
	assert_bool(SaveManager.session_active).is_true()


func test_new_game_resets_progress_and_saves() -> void:
	GameState.add_material(&"leaf_fiber", 9)
	var started := [0]
	_screen.game_started.connect(func() -> void: started[0] += 1)
	_screen.start_new_game()
	assert_int(GameState.material_count(&"leaf_fiber")).is_equal(0)
	assert_int(started[0]).is_equal(1)
	assert_bool(_screen.has_save()).is_true()
	assert_bool(SaveManager.session_active).is_true()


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


func test_autosave_is_off_on_the_start_screen_until_a_game_starts() -> void:
	SaveManager.session_active = true
	var screen := _make_screen()
	assert_bool(SaveManager.session_active).is_false()
	# Even with saving enabled, neither the timer nor closing the window writes a save.
	SaveManager.enabled = true
	SaveManager.autosave_path = _save_path
	assert_bool(SaveManager.should_autosave()).is_false()
	SaveManager._on_autosave_timeout()
	SaveManager._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	assert_bool(FileAccess.file_exists(_save_path)).is_false()
	assert_bool(screen.has_save()).is_false()
	# Starting a game turns it on.
	screen.start_new_game()
	assert_bool(SaveManager.should_autosave()).is_true()
	SaveManager.delete_save(_save_path)
	SaveManager._on_autosave_timeout()
	assert_bool(FileAccess.file_exists(_save_path)).is_true()


func test_settings_panel_opens_and_esc_closes_it() -> void:
	assert_bool(_screen.is_settings_open()).is_false()
	await _press(_screen._settings_button)
	assert_bool(_screen.is_settings_open()).is_true()
	assert_object(_screen.settings_panel()).is_instanceof(SettingsPanel)
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	_screen.settings_panel()._unhandled_input(esc)
	await await_idle_frame()
	assert_bool(_screen.is_settings_open()).is_false()


func test_save_and_return_on_start_screen_saves_settings_and_closes() -> void:
	_screen.show_settings()
	_screen.settings_panel().set_volume(0.35)
	await _press(_screen.settings_panel()._return_button)
	assert_bool(_screen.is_settings_open()).is_false()
	assert_float(Settings.load_volume(_settings_path)).is_equal_approx(0.35, 0.001)
	# No game was started, so no save was written.
	assert_bool(_screen.has_save()).is_false()
	assert_bool(SaveManager.session_active).is_false()


func test_volume_is_applied_and_stored() -> void:
	_screen.show_settings()
	var panel := _screen.settings_panel()
	panel.set_volume(0.5)
	assert_float(Settings.current_volume()).is_equal_approx(0.5, 0.001)
	assert_float(Settings.load_volume(_settings_path)).is_equal_approx(0.5, 0.001)
	assert_str(panel._volume_label.text).is_equal("50 %")
	# A new panel picks up the stored volume.
	_screen.close_settings()
	_screen.show_settings()
	assert_float(_screen.settings_panel().volume()).is_equal_approx(0.5, 0.001)


func test_zero_volume_mutes() -> void:
	_screen.show_settings()
	_screen.settings_panel().set_volume(0.0)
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


func test_layout_buttons_left_and_low_title_above_hero_right() -> void:
	await await_idle_frame()
	var size := _screen.size
	var buttons := _screen._menu_panel.get_global_rect()
	var title := _screen._title.get_global_rect()
	assert_float(buttons.get_center().x).is_less(size.x / 2.0)
	assert_float(buttons.position.y).is_greater(size.y / 2.0)
	assert_float(title.end.y).is_less_equal(buttons.position.y)
	assert_float(_screen._hero.global_position.x).is_greater(size.x / 2.0)
	# The big mossling is drawn by CreatureView from its CreatureDef, at a large scale.
	assert_str(String(_screen._hero.creature.id)).is_equal("mossling")
	assert_float(_screen._hero.scale.x).is_greater(3.0)


func test_background_pool_is_area_one_on_a_new_game() -> void:
	var pool := CreatureWall.creature_pool()
	var forest := Content.area(&"forest")
	assert_int(pool.size()).is_equal(forest.creature_ids.size())
	for def in pool:
		assert_bool(forest.creature_ids.has(def.id)).is_true()
	assert_int(_screen.wall().pool.size()).is_equal(pool.size())
	assert_int(_screen.wall().tiles().size()).is_greater(0)


func test_background_pool_follows_unlocked_areas() -> void:
	GameState.unlock_area(&"rift")
	# The special area spawns every creature, so the pool is every creature once.
	assert_int(CreatureWall.creature_pool().size()).is_equal(Content.creatures.size())


func test_background_rolls_are_equal_weight_and_roll_rainbow() -> void:
	var wall := _screen.wall()
	wall.pool = CreatureWall.creature_pool()
	wall.rng.seed = 1234
	var counts: Dictionary[StringName, int] = {}
	var rainbows := 0
	var n := 28000
	for i in n:
		var pick := wall.roll()
		var def: CreatureDef = pick.creature
		counts[def.id] = counts.get(def.id, 0) + 1
		if pick.rainbow:
			rainbows += 1
	var expected := float(n) / float(wall.pool.size())
	assert_int(counts.size()).is_equal(wall.pool.size())
	for id in counts:
		assert_float(absf(counts[id] - expected) / expected).is_less(0.06)
	# Rainbow uses the game's chance (1 in 200 at the start): about 140 of 28000.
	var chance := Stats.rainbow_chance(wall.pool[0])
	assert_float(float(rainbows) / float(n)).is_between(chance * 0.6, chance * 1.4)


func test_background_rerolls_tiles_that_scroll_in() -> void:
	var wall := _screen.wall()
	await await_idle_frame()
	var tile: CreatureWall.Tile = wall.tiles()[0]
	var x := tile.position.x
	wall.scroll(x + CreatureWall.CELL + 1.0)
	assert_float(tile.position.x).is_greater(wall.size.x)
	assert_object(tile.creature).is_not_null()
	# The tile shows its new creature's part of the atlas.
	var slot := wall.slot(tile.creature.id)
	assert_vector(tile.region_rect.position).is_equal_approx(slot.position * wall.atlas().density, Vector2.ONE * 0.01)


func _press(button: Button) -> void:
	button.pressed.emit()
	await await_idle_frame()


func test_new_game_refuses_a_locked_save_and_keeps_progress() -> void:
	# As after loading a save from a newer build: the path is locked against writes.
	GameState.add_material(&"leaf_fiber", 5)
	SaveManager._lock(_save_path)
	var started := [0]
	_screen.game_started.connect(func() -> void: started[0] += 1)
	assert_bool(_screen.start_new_game()).is_false()
	assert_int(started[0]).is_equal(0)
	assert_bool(SaveManager.session_active).is_false()
	assert_str(_screen._status_label.text).is_equal(StartScreen.SAVE_LOCKED_TEXT)
	# Progress in memory was not wiped, and nothing was written.
	assert_int(GameState.material_count(&"leaf_fiber")).is_equal(5)
	assert_bool(FileAccess.file_exists(_save_path)).is_false()


func test_new_game_stays_on_menu_when_the_save_cannot_be_written() -> void:
	# A save path inside a folder that does not exist cannot be written.
	_screen.save_path = _dir.path_join("no_such_folder").path_join("save.json")
	var started := [0]
	_screen.game_started.connect(func() -> void: started[0] += 1)
	assert_bool(_screen.start_new_game()).is_false()
	assert_int(started[0]).is_equal(0)
	assert_bool(SaveManager.session_active).is_false()
	assert_str(_screen._status_label.text).is_equal(StartScreen.SAVE_FAILED_TEXT)
