extends GdUnitTestSuite

var _screen: AreaSelect


func before_test() -> void:
	GameState.new_game()
	_screen = auto_free(load("res://scenes/area_select/area_select.tscn").instantiate())
	_screen.size = Vector2(1000, 700)
	add_child(_screen)


func test_one_row_per_area() -> void:
	assert_int(_screen._rows.size()).is_equal(Content.areas.size())


func test_starter_area_is_current_and_others_locked() -> void:
	var forest := Content.area(GameState.STARTER_AREA)
	assert_str(AreaSelect.status_text(forest)).is_equal("Current")
	assert_bool(_screen._rows[forest.id].button.disabled).is_true()
	for area in Content.areas_in_order():
		if area.id != forest.id:
			assert_str(AreaSelect.status_text(area)).starts_with("Locked")
			assert_bool(_screen._rows[area.id].button.disabled).is_true()


func test_locked_area_cannot_be_chosen() -> void:
	var locked: AreaDef = Content.areas_in_order()[1]
	assert_bool(_screen.choose_area(locked.id)).is_false()
	assert_str(String(GameState.current_area)).is_equal(String(GameState.STARTER_AREA))


func test_unlock_enables_travel() -> void:
	var target: AreaDef = Content.areas_in_order()[1]
	GameState.unlock_area(target.id)
	assert_str(AreaSelect.status_text(target)).is_equal("Unlocked")
	assert_bool(_screen._rows[target.id].button.disabled).is_false()
	var chosen: Array[StringName] = []
	_screen.area_chosen.connect(func(id: StringName) -> void: chosen.append(id))
	assert_bool(_screen.choose_area(target.id)).is_true()
	assert_str(String(GameState.current_area)).is_equal(String(target.id))
	assert_int(chosen.size()).is_equal(1)
	assert_str(AreaSelect.status_text(target)).is_equal("Current")


func test_difficulty_text() -> void:
	var rift := Content.area(&"rift")
	assert_str(AreaSelect.difficulty_text(rift)).starts_with("Enemy HP x")
	assert_str(AreaSelect.difficulty_text(Content.area(&"forest"))).is_equal("Enemy HP x1")


func test_close_button_emits() -> void:
	var count := [0]
	_screen.close_requested.connect(func() -> void: count[0] += 1)
	_screen.close_requested.emit()
	assert_int(count[0]).is_equal(1)
