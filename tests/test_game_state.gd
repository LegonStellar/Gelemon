extends GdUnitTestSuite


func before_test() -> void:
	GameState.new_game()


func test_new_game_has_starter_on_team() -> void:
	assert_bool(GameState.is_unlocked(GameState.STARTER_CREATURE)).is_true()
	assert_array(GameState.team_members()).contains_exactly([GameState.STARTER_CREATURE])
	assert_int(GameState.team_slots).is_equal(1)


func test_first_defeat_unlocks_and_drops_material() -> void:
	GameState.on_enemy_defeated(&"fernfox", false)
	assert_bool(GameState.is_unlocked(&"fernfox")).is_true()
	assert_int(GameState.material_count(&"leaf_fiber")).is_greater_equal(1)


func test_rainbow_defeat_makes_rainbow() -> void:
	GameState.on_enemy_defeated(&"mossling", true)
	assert_bool(GameState.is_rainbow(&"mossling")).is_true()


func test_xp_levels_team_creature() -> void:
	GameState.add_xp(&"mossling", StatMath.xp_to_next(1))
	assert_int(GameState.level_of(&"mossling")).is_equal(2)


func test_xp_is_banked_off_team_and_paid_on_join() -> void:
	GameState.unlock_creature(&"fernfox")
	GameState.add_xp(&"fernfox", StatMath.xp_to_next(1))
	assert_int(GameState.level_of(&"fernfox")).is_equal(1)
	GameState.set_team_slot(0, &"fernfox")
	assert_int(GameState.level_of(&"fernfox")).is_equal(2)


func test_level_cap() -> void:
	GameState.add_xp(&"mossling", 1e12)
	assert_int(GameState.level_of(&"mossling")).is_equal(StatMath.MAX_LEVEL)


func test_no_duplicates_on_team() -> void:
	GameState.add_team_slot()
	GameState.set_team_slot(1, &"mossling")
	assert_array(GameState.team).is_equal([&"", &"mossling"])


func test_buy_skill_spends_and_applies() -> void:
	GameState.add_material(&"leaf_fiber", 100)
	assert_bool(GameState.buy_skill(&"second_slot")).is_true()
	assert_int(GameState.team_slots).is_equal(2)
	assert_bool(GameState.buy_skill(&"second_slot")).is_false()
	assert_bool(GameState.buy_skill(&"forest_might")).is_true()
	assert_float(Stats.team_stat(&"mossling", &"damage")).is_equal_approx(1.05, 0.0001)


func test_save_round_trip() -> void:
	GameState.add_material(&"amber_sap", 7)
	GameState.on_enemy_defeated(&"elderwisp", true)
	var data := GameState.to_dict()
	var json: Dictionary = JSON.parse_string(JSON.stringify(data))
	GameState.new_game()
	GameState.from_dict(json)
	assert_int(GameState.material_count(&"amber_sap")).is_equal(7)
	assert_bool(GameState.is_rainbow(&"elderwisp")).is_true()


func test_new_game_emits_area_changed_with_starter_area() -> void:
	GameState.unlock_area(&"rift")
	GameState.travel_to(&"rift")
	var seen: Array[StringName] = []
	var record := func(id: StringName) -> void: seen.append(id)
	EventBus.area_changed.connect(record)
	GameState.new_game()
	EventBus.area_changed.disconnect(record)
	assert_array(seen).contains_exactly([GameState.STARTER_AREA])
