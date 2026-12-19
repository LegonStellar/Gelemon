extends GdUnitTestSuite
## P3-5: screen switching in Main: arena -> skill tree -> team / area select, and back.

const MAIN_SCENE := preload("res://scenes/main/main.tscn")

var _main: Main


func before_test() -> void:
	GameState.new_game()
	_main = auto_free(MAIN_SCENE.instantiate())
	add_child(_main)


func _press(button: Button) -> void:
	button.pressed.emit()
	await await_idle_frame()


func test_starts_on_the_arena() -> void:
	assert_int(_main.current_screen()).is_equal(Main.Screen.ARENA)
	assert_object(_main.arena).is_not_null()
	assert_bool(_main.arena.is_inside_tree()).is_true()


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
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	_main.skill_tree._unhandled_input(esc)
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


func test_area_select_opens_from_skill_tree() -> void:
	_main.open_skill_tree()
	_main.skill_tree.areas_requested.emit()
	await await_idle_frame()
	assert_int(_main.current_screen()).is_equal(Main.Screen.AREAS)
	(_main.overlay as AreaSelect).close_requested.emit()
	await await_idle_frame()
	assert_int(_main.current_screen()).is_equal(Main.Screen.SKILL_TREE)


func test_choosing_an_area_returns_to_its_arena() -> void:
	var target: AreaDef = Content.areas_in_order()[1]
	GameState.unlock_area(target.id)
	_main.open_skill_tree()
	_main.open_area_select()
	assert_bool((_main.overlay as AreaSelect).choose_area(target.id)).is_true()
	await await_idle_frame()
	assert_int(_main.current_screen()).is_equal(Main.Screen.ARENA)
	assert_str(String(_main.arena.area_id)).is_equal(String(target.id))


func test_only_one_screen_receives_esc() -> void:
	_main.open_skill_tree()
	_main.open_team()
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	# The hidden skill tree ignores Esc; only the team screen acts on it.
	_main.skill_tree._unhandled_input(esc)
	await await_idle_frame()
	assert_int(_main.current_screen()).is_equal(Main.Screen.TEAM)
