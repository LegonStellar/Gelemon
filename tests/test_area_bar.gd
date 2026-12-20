extends GdUnitTestSuite
## P3-5: the arena's area bar (one square per area, locked "?", unlocked tile, travel).

var _bar: AreaBar


func before_test() -> void:
	GameState.new_game()
	_bar = auto_free(AreaBar.new())
	add_child(_bar)


func _second_area() -> AreaDef:
	return Content.areas_in_order()[1]


func test_one_button_per_area_in_order() -> void:
	var areas := Content.areas_in_order()
	assert_int(_bar.button_count()).is_equal(areas.size())
	for i in areas.size():
		var button: AreaButton = _bar.get_child(i)
		assert_str(String(button.area.id)).is_equal(String(areas[i].id))
		assert_vector(button.size).is_equal(Vector2(AreaButton.SIZE, AreaButton.SIZE))


func test_start_area_is_current_others_locked() -> void:
	var start := _bar.button_for(GameState.STARTER_AREA)
	assert_bool(start.unlocked).is_true()
	assert_bool(start.current).is_true()
	assert_bool(start.disabled).is_true()
	for def in Content.areas_in_order():
		if def.id == GameState.STARTER_AREA:
			continue
		var button := _bar.button_for(def.id)
		assert_bool(button.unlocked).is_false()
		assert_bool(button.disabled).is_true()
		assert_str(button.tooltip_text).starts_with("Locked")


func test_locked_area_does_nothing() -> void:
	var chosen: Array[StringName] = []
	_bar.area_chosen.connect(func(id: StringName) -> void: chosen.append(id))
	assert_bool(_bar.choose(_second_area().id)).is_false()
	assert_bool(_bar.choose(GameState.STARTER_AREA)).is_false()
	assert_str(String(GameState.current_area)).is_equal(String(GameState.STARTER_AREA))
	assert_int(chosen.size()).is_equal(0)


func test_unlock_then_travel() -> void:
	var target := _second_area()
	GameState.unlock_area(target.id)
	var button := _bar.button_for(target.id)
	assert_bool(button.unlocked).is_true()
	assert_bool(button.disabled).is_false()
	var chosen: Array[StringName] = []
	_bar.area_chosen.connect(func(id: StringName) -> void: chosen.append(id))
	button.pressed.emit()
	assert_str(String(GameState.current_area)).is_equal(String(target.id))
	assert_array(chosen).contains_exactly([target.id])
	assert_bool(button.current).is_true()
	assert_bool(_bar.button_for(GameState.STARTER_AREA).current).is_false()
	assert_bool(_bar.button_for(GameState.STARTER_AREA).disabled).is_false()


func test_refreshes_on_game_loaded() -> void:
	var target := _second_area()
	GameState.unlocked_areas.append(target.id)
	assert_bool(_bar.button_for(target.id).unlocked).is_false()
	EventBus.game_loaded.emit()
	assert_bool(_bar.button_for(target.id).unlocked).is_true()


func test_decoration_comes_from_area_data() -> void:
	var forest := Content.area(&"forest")
	assert_int(AreaButton.decoration_kind(forest)).is_equal(ArenaDecor.Kind.TREE)
	var bare := AreaDef.new()
	assert_int(AreaButton.decoration_kind(bare)).is_equal(-1)
	var rocks := AreaDef.new()
	rocks.decorations = {"grass": 2, "rock": 1}
	assert_int(AreaButton.decoration_kind(rocks)).is_equal(ArenaDecor.Kind.ROCK)


func test_buttons_draw_without_errors() -> void:
	for def in Content.areas_in_order():
		GameState.unlock_area(def.id)
	await await_idle_frame()
	assert_int(_bar.button_count()).is_greater(0)
