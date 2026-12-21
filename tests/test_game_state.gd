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


func test_xp_levels_creature_off_team() -> void:
	GameState.unlock_creature(&"fernfox")
	assert_bool(GameState.is_on_team(&"fernfox")).is_false()
	var leveled: Array = []
	var xp_events: Array = []
	var on_level := func(id: StringName, lv: int) -> void: leveled.append([id, lv])
	var on_xp := func(id: StringName, xp: float, lv: int) -> void: xp_events.append([id, xp, lv])
	EventBus.creature_leveled.connect(on_level)
	EventBus.xp_changed.connect(on_xp)
	GameState.add_xp(&"fernfox", StatMath.xp_to_next(1) + 0.5)
	EventBus.creature_leveled.disconnect(on_level)
	EventBus.xp_changed.disconnect(on_xp)
	assert_int(GameState.level_of(&"fernfox")).is_equal(2)
	assert_float(GameState.creatures[&"fernfox"].xp).is_equal_approx(0.5, 0.0001)
	assert_array(leveled).is_equal([[&"fernfox", 2]])
	assert_int(xp_events.size()).is_equal(1)
	# Joining the team changes nothing: there is no banked XP to pay.
	GameState.set_team_slot(0, &"fernfox")
	assert_int(GameState.level_of(&"fernfox")).is_equal(2)
	assert_float(GameState.creatures[&"fernfox"].xp).is_equal_approx(0.5, 0.0001)


func test_defeat_off_team_gives_xp_to_that_creature() -> void:
	GameState.unlock_creature(&"fernfox")
	GameState.on_enemy_defeated(&"fernfox", false)
	assert_float(GameState.creatures[&"fernfox"].xp).is_greater(0.0)
	assert_float(GameState.creatures[GameState.STARTER_CREATURE].xp).is_equal(0.0)


func test_creature_entry_has_no_banked_xp() -> void:
	GameState.unlock_creature(&"fernfox")
	assert_bool(GameState.creatures[&"fernfox"].has("banked_xp")).is_false()
	assert_bool(GameState.to_dict().creatures[&"mossling"].has("banked_xp")).is_false()


func test_level_cap() -> void:
	GameState.add_xp(&"mossling", 1e12)
	assert_int(GameState.level_of(&"mossling")).is_equal(StatMath.MAX_LEVEL)


func test_no_duplicates_on_team() -> void:
	GameState.add_team_slot()
	GameState.set_team_slot(1, &"mossling")
	assert_array(GameState.team).is_equal([&"", &"mossling"])


func test_buy_skill_spends_and_applies() -> void:
	GameState.add_material(&"leaf_fiber", 100)
	GameState.add_material(&"amber_sap", 100)
	# second_slot sits on the forest spine, behind forest_might ... forest_reach (P4-14 star).
	assert_bool(GameState.buy_skill(&"second_slot")).is_false()
	assert_bool(GameState.buy_skill(&"forest_might")).is_true()
	var might: float = Content.skill(&"forest_might").effects[0].value_per_rank
	assert_float(Stats.team_stat(&"mossling", &"damage")).is_equal_approx(1.0 + might, 0.0001)
	var leaf_before := GameState.material_count(&"leaf_fiber")
	for id: StringName in [&"forest_rhythm", &"forest_call", &"forest_stride", &"forest_reach"]:
		assert_bool(GameState.buy_skill(id)).override_failure_message(String(id)).is_true()
	assert_int(GameState.material_count(&"leaf_fiber")).is_less(leaf_before)
	assert_bool(GameState.buy_skill(&"second_slot")).is_true()
	assert_int(GameState.team_slots).is_equal(2)
	assert_bool(GameState.buy_skill(&"second_slot")).is_false()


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
