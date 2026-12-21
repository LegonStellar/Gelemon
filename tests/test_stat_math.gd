extends GdUnitTestSuite


func test_level_multiplier_bounds() -> void:
	assert_float(StatMath.level_multiplier(1)).is_equal(1.0)
	assert_float(StatMath.level_multiplier(100)).is_equal_approx(4.96, 0.0001)
	assert_float(StatMath.level_multiplier(500)).is_equal(StatMath.level_multiplier(100))


func test_xp_to_next_grows_and_stops_at_cap() -> void:
	assert_float(StatMath.xp_to_next(2)).is_greater(StatMath.xp_to_next(1))
	assert_bool(is_inf(StatMath.xp_to_next(StatMath.MAX_LEVEL))).is_true()


func test_rainbow_boosts_team_and_enemy() -> void:
	assert_float(StatMath.team_stat(10.0, 1, true)).is_equal(15.0)
	assert_float(StatMath.enemy_hp(10.0, 1.0, true)).is_equal(30.0)


func test_area_difficulty_rises() -> void:
	assert_float(StatMath.default_area_difficulty(1)).is_equal(1.0)
	assert_float(StatMath.default_area_difficulty(2)).is_equal_approx(StatMath.AREA_DIFFICULTY_STEP, 0.0001)


func test_rainbow_chance_is_clamped() -> void:
	assert_float(StatMath.rainbow_chance(1.0)).is_equal_approx(0.005, 0.00001)
	# P4-14: never above 1 in 100.
	assert_float(StatMath.rainbow_chance(1000.0)).is_equal(StatMath.MAX_RAINBOW_CHANCE)
	assert_float(StatMath.rainbow_chance(2.0)).is_equal_approx(StatMath.MAX_RAINBOW_CHANCE, 0.0000001)
	assert_float(StatMath.rainbow_chance(-1.0)).is_equal(0.0)
