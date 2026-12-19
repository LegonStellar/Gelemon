extends GdUnitTestSuite
## Tests for the headless economy simulator (tools/economy_sim.gd, task P1-5).

const SHORT_RUN_MINUTES := 5.0


func before_test() -> void:
	GameState.new_game()


func after_test() -> void:
	GameState.new_game()


func test_short_run_buys_the_cheapest_first_upgrade() -> void:
	var sim := EconomySim.new()
	var result := sim.run(SHORT_RUN_MINUTES)
	assert_int(result.kills).is_greater(0)
	assert_array(sim.purchases).is_not_empty()
	assert_str(sim.purchases[0].skill).is_equal("forest_might")
	assert_float(sim.purchases[0].time).is_greater(0.0)
	assert_float(result.ended_at).is_less_equal(SHORT_RUN_MINUTES * 60.0)


func test_purchases_are_in_time_order_and_really_bought() -> void:
	var sim := EconomySim.new()
	sim.run(SHORT_RUN_MINUTES)
	var last := 0.0
	for p in sim.purchases:
		assert_float(p.time).is_greater_equal(last)
		last = p.time
	var forest_ranks := sim.purchases.filter(func(p: Dictionary) -> bool: return p.skill == "forest_might").size()
	assert_int(GameState.skill_rank(&"forest_might")).is_equal(forest_ranks)


func test_same_seed_gives_same_run() -> void:
	var a := EconomySim.new()
	a.seed_value = 7
	var first := a.run(SHORT_RUN_MINUTES)
	var b := EconomySim.new()
	b.seed_value = 7
	var second := b.run(SHORT_RUN_MINUTES)
	assert_int(second.kills).is_equal(first.kills)
	assert_array(second.purchases).is_equal(first.purchases)
	assert_array(second.creature_unlocks).is_equal(first.creature_unlocks)


func test_starter_unlock_is_recorded_at_zero() -> void:
	var sim := EconomySim.new()
	sim.run(1.0)
	assert_str(sim.creature_unlocks[0].creature).is_equal(String(GameState.STARTER_CREATURE))
	assert_float(sim.creature_unlocks[0].time).is_equal(0.0)


func test_damage_skill_makes_kills_faster() -> void:
	var sim := EconomySim.new()
	var before := sim.kill_seconds(&"mossling", false)
	GameState.add_material(&"leaf_fiber", 100)
	assert_bool(GameState.buy_skill(&"forest_might")).is_true()
	assert_float(sim.kill_seconds(&"mossling", false)).is_less(before)


func test_rainbow_enemy_takes_longer() -> void:
	var sim := EconomySim.new()
	assert_float(sim.kill_seconds(&"mossling", true)).is_greater(sim.kill_seconds(&"mossling", false))


func test_team_dps_uses_stats() -> void:
	var sim := EconomySim.new()
	var expected := Stats.team_stat(&"mossling", &"damage") * Stats.team_stat(&"mossling", &"fire_rate")
	assert_float(sim.team_dps()).is_equal_approx(expected, 0.0001)


func test_bot_stays_out_of_an_area_it_cannot_handle() -> void:
	GameState.unlock_area(&"rift")
	var sim := EconomySim.new()
	assert_str(String(sim.best_area())).is_equal("forest")


func test_purchase_gaps() -> void:
	var times: Array[float] = [30.0, 50.0, 110.0]
	assert_array(EconomySim.purchase_gaps(times, 200.0, false)).is_equal([30.0, 20.0, 60.0])
	assert_array(EconomySim.purchase_gaps(times, 200.0, true)).is_equal([30.0, 20.0, 60.0, 90.0])


func test_clock_format() -> void:
	assert_str(EconomySim.clock(0.0)).is_equal("0:00")
	assert_str(EconomySim.clock(75.0)).is_equal("1:15")
	assert_str(EconomySim.clock(3725.0)).is_equal("1:02:05")
	assert_str(EconomySim.clock(-1.0)).is_equal("-")


func test_report_has_every_section() -> void:
	var sim := EconomySim.new()
	sim.run(SHORT_RUN_MINUTES)
	var report := sim.format_report()
	for heading in ["Skill purchases", "Pacing", "Longest gap", "Rift to 100 %", "Areas", "Creatures"]:
		assert_str(report).contains(heading)


func test_run_leaves_no_signal_connections() -> void:
	var sim := EconomySim.new()
	sim.run(1.0)
	assert_bool(EventBus.creature_unlocked.is_connected(sim._on_creature_unlocked)).is_false()
