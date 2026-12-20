extends GdUnitTestSuite
## P3-8: tiered base HP, the area step and the rift following it.

const BASE_HP_BY_TIER: Array[float] = [3.0, 6.0, 12.0]


func before_test() -> void:
	GameState.new_game()


func test_forest_creatures_have_tiered_base_hp() -> void:
	for def in Content.spawn_pool(&"forest"):
		assert_float(def.hp).is_equal(BASE_HP_BY_TIER[def.tier])


func test_step_is_four_and_drives_difficulty() -> void:
	assert_float(StatMath.AREA_DIFFICULTY_STEP).is_equal(4.0)
	assert_float(StatMath.default_area_difficulty(1)).is_equal(1.0)
	assert_float(StatMath.default_area_difficulty(2)).is_equal(4.0)
	assert_float(StatMath.default_area_difficulty(6)).is_equal(1024.0)


func test_rift_is_order_six_and_uses_the_default_difficulty() -> void:
	var rift := Content.area(&"rift")
	assert_int(rift.order).is_equal(6)
	assert_float(rift.difficulty).is_equal(0.0)
	assert_float(rift.enemy_difficulty()).is_equal(StatMath.default_area_difficulty(6))
	assert_float(Content.area(&"forest").enemy_difficulty()).is_equal(1.0)


func test_enemy_difficulty_follows_a_retuned_step() -> void:
	var area := AreaDef.new()
	area.order = 6
	var step := StatMath.AREA_DIFFICULTY_STEP
	assert_float(area.enemy_difficulty()).is_equal_approx(pow(step, 5), 0.001)
	area.difficulty = 7.0
	assert_float(area.enemy_difficulty()).is_equal(7.0)


func test_rift_enemy_hp_scales_with_the_step() -> void:
	var common := Content.creature(&"mossling")
	var hp := Stats.enemy_hp(common.id, &"rift", false)
	assert_float(hp).is_equal_approx(common.hp * pow(StatMath.AREA_DIFFICULTY_STEP, 5), 0.001)
