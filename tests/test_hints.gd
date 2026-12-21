extends GdUnitTestSuite
## P5-3: first-time hints: move, first unlock, first skill, first team change.

const MAIN_SCENE := preload("res://scenes/main/main.tscn")
const TEST_ROOT := "user://test_hints"

var _dir: String = ""
var _main: Main


func before() -> void:
	_dir = TEST_ROOT.path_join("h_%d_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec(), randi()])
	DirAccess.make_dir_recursive_absolute(_dir)


func after() -> void:
	for file: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(file))
	DirAccess.remove_absolute(_dir)
	DirAccess.remove_absolute(TEST_ROOT)


func before_test() -> void:
	GameState.new_game()
	DirAccess.remove_absolute(_settings())
	_main = auto_free(MAIN_SCENE.instantiate())
	_main.save_path = _dir.path_join("save.json")
	_main.settings_path = _settings()
	add_child(_main)


func after_test() -> void:
	SaveManager.session_active = false


func _settings() -> String:
	return _dir.path_join("settings.cfg")


func test_every_hint_has_text() -> void:
	for id: StringName in [Hints.MOVE, Hints.FIRST_UNLOCK, Hints.FIRST_SKILL, Hints.FIRST_TEAM_CHANGE]:
		assert_str(Hints.text_of(id)).is_not_empty()
	assert_str(Hints.text_of(&"nope")).is_empty()


func test_seen_is_stored_and_keeps_other_settings() -> void:
	var path := _dir.path_join("keep.cfg")
	Settings.save_volume(0.5, path)
	assert_bool(Hints.is_seen(Hints.MOVE, path)).is_false()
	assert_bool(Hints.mark_seen(Hints.MOVE, path)).is_true()
	assert_bool(Hints.is_seen(Hints.MOVE, path)).is_true()
	assert_bool(Hints.is_seen(Hints.FIRST_SKILL, path)).is_false()
	assert_float(Settings.load_volume(path)).is_equal_approx(0.5, 0.001)
	DirAccess.remove_absolute(path)


func test_move_hint_shows_on_first_arena_only() -> void:
	assert_object(_main.hint).is_not_null()
	assert_str(_main.hint.text()).is_equal(Hints.text_of(Hints.MOVE))
	_main.open_arena()
	assert_object(_main.hint).is_null()


func test_skill_and_team_hints_show_once() -> void:
	_main.open_skill_tree()
	assert_str(_main.hint.text()).is_equal(Hints.text_of(Hints.FIRST_SKILL))
	_main.open_team()
	assert_str(_main.hint.text()).is_equal(Hints.text_of(Hints.FIRST_TEAM_CHANGE))
	_main.open_skill_tree()
	assert_object(_main.hint).is_null()
	_main.open_team()
	assert_object(_main.hint).is_null()


func test_first_unlock_hint() -> void:
	_main.open_arena()
	GameState.unlock_creature(&"fernfox")
	assert_str(_main.hint.text()).is_equal(Hints.text_of(Hints.FIRST_UNLOCK))
	_main.open_arena()
	GameState.unlock_creature(&"sprigling")
	assert_object(_main.hint).is_null()


func test_seen_hint_is_not_shown_again_in_a_new_main() -> void:
	var second: Main = auto_free(MAIN_SCENE.instantiate())
	second.settings_path = _settings()
	second.save_path = _dir.path_join("save2.json")
	add_child(second)
	assert_object(second.hint).is_null()


func test_banner_dismiss_frees_it() -> void:
	var banner := _main.hint
	banner.dismiss()
	await await_millis(600)
	assert_bool(is_instance_valid(banner)).is_false()


func test_team_hint_text_mentions_dragging() -> void:
	assert_str(Hints.text_of(Hints.FIRST_TEAM_CHANGE).to_lower()).contains("drag")


func test_unlock_during_move_hint_is_queued_and_shown_after() -> void:
	assert_str(_main.hint.text()).is_equal(Hints.text_of(Hints.MOVE))
	GameState.unlock_creature(&"fernfox")
	# The move hint stays, and the unlock hint is not yet marked seen.
	assert_str(_main.hint.text()).is_equal(Hints.text_of(Hints.MOVE))
	assert_bool(Hints.is_seen(Hints.FIRST_UNLOCK, _settings())).is_false()
	_main.hint.dismiss()
	await await_millis(700)
	assert_object(_main.hint).is_not_null()
	assert_str(_main.hint.text()).is_equal(Hints.text_of(Hints.FIRST_UNLOCK))
	assert_bool(Hints.is_seen(Hints.FIRST_UNLOCK, _settings())).is_true()


func test_queue_is_cleared_on_screen_change() -> void:
	GameState.unlock_creature(&"fernfox")
	_main.open_skill_tree()
	assert_str(_main.hint.text()).is_equal(Hints.text_of(Hints.FIRST_SKILL))
	assert_bool(Hints.is_seen(Hints.FIRST_UNLOCK, _settings())).is_false()


func test_open_team_without_skill_tree_does_not_mark_skill_hint() -> void:
	assert_object(_main.skill_tree).is_null()
	_main.open_team()
	assert_bool(Hints.is_seen(Hints.FIRST_SKILL, _settings())).is_false()
	assert_str(_main.hint.text()).is_equal(Hints.text_of(Hints.FIRST_TEAM_CHANGE))
	assert_object(_main.arena).is_null()
