extends GdUnitTestSuite
## Tests for the headless economy simulator (tools/economy_sim.gd, task P1-5).

const SHORT_RUN_MINUTES := 5.0


func before_test() -> void:
	GameState.new_game()


func after_test() -> void:
	# Some tests add fixture definitions to Content; reload drops them again.
	Content.reload()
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


func test_team_dps_includes_buffs_and_skips_buff_members() -> void:
	GameState.unlock_creature(&"fernfox")
	GameState.add_team_slot()
	GameState.set_team_slot(1, &"fernfox")
	var sim := EconomySim.new()
	var alone: Array[StringName] = [&"mossling"]
	var plain := Stats.team_stat_with(&"mossling", &"damage", alone) \
			* Stats.team_stat_with(&"mossling", &"fire_rate", alone)
	var fire_buff := StatMath.buff_multiplier(Content.creature(&"fernfox").buffs[&"fire_rate"], 1, false)
	assert_float(sim.team_dps()).is_equal_approx(plain * fire_buff, 0.0001)
	assert_float(sim.team_dps_of(GameState.team_members())).is_equal_approx(sim.team_dps(), 0.0001)


func test_bot_values_buff_by_team_dps_gain() -> void:
	# A BUFF creature with almost no damage of its own but a big damage boost.
	var booster := CreatureDef.new()
	booster.id = &"test_booster"
	booster.area_id = &"forest"
	booster.damage = 0.1
	booster.attack_style = CreatureDef.AttackStyle.BUFF
	booster.buffs[&"damage"] = 2.0
	Content.creatures[booster.id] = booster
	GameState.unlock_creature(&"sproutkin")
	GameState.unlock_creature(booster.id)
	var sim := EconomySim.new()
	# One slot: a BUFF creature alone deals nothing, so the bot takes an attacker.
	assert_array(sim.best_team()).is_equal([&"mossling"])
	GameState.add_team_slot()
	var team := sim.best_team()
	assert_array(team).contains_exactly_in_any_order([&"mossling", booster.id])
	assert_float(sim.team_dps_of(team)).is_greater(sim.team_dps_of([&"mossling", &"sproutkin"] as Array[StringName]))


func test_bot_stays_out_of_an_area_it_cannot_handle() -> void:
	GameState.unlock_area(&"rift")
	var sim := EconomySim.new()
	assert_str(String(sim.best_area())).is_equal("forest")


func test_same_moment_purchases_merge() -> void:
	var times: Array[float] = [10.0, 10.0, 10.0, 40.0, 40.0, 95.0]
	assert_array(EconomySim.upgrade_moments(times)).is_equal([10.0, 40.0, 95.0])


func test_pacing_gaps_count_each_moment_once() -> void:
	var sim := EconomySim.new()
	for t in [10.0, 10.0, 10.0, 40.0]:
		sim.purchases.append({"time": t, "skill": "x", "rank": 1, "cost": 1, "material": "leaf_fiber"})
	sim.time = 100.0
	# Skills are still left after new_game, so the open gap to the end is included.
	assert_array(sim.to_dict().purchase_gaps).is_equal([10.0, 30.0, 60.0])


func test_real_run_has_no_zero_gaps() -> void:
	var sim := EconomySim.new()
	var result := sim.run(SHORT_RUN_MINUTES)
	for gap: float in result.purchase_gaps:
		assert_float(gap).is_greater(0.0)


func test_wanted_material_is_cheapest_buyable_skill() -> void:
	var sim := EconomySim.new()
	# Starter state: forest_might (5 leaf_fiber) is the cheapest skill without missing prerequisites.
	assert_str(String(sim.wanted_material())).is_equal("leaf_fiber")


func test_bot_goes_back_for_the_wanted_material() -> void:
	_add_fixture_area()
	GameState.unlock_area(&"fixture_meadow")
	var sim := EconomySim.new()
	# Both areas are fast enough; the cheapest wanted skill costs leaf_fiber, which only the forest drops.
	assert_float(sim.average_kill_seconds(&"forest")).is_less_equal(EconomySim.MAX_AVERAGE_KILL_SECONDS)
	assert_float(sim.average_kill_seconds(&"fixture_meadow")).is_less_equal(EconomySim.MAX_AVERAGE_KILL_SECONDS)
	assert_bool(sim.area_drops(&"forest", &"leaf_fiber")).is_true()
	assert_bool(sim.area_drops(&"fixture_meadow", &"leaf_fiber")).is_false()
	assert_str(String(sim.best_area())).is_equal("forest")


func test_bot_moves_up_when_the_higher_area_drops_the_wanted_material() -> void:
	_add_fixture_area()
	GameState.unlock_area(&"fixture_meadow")
	var skill := SkillNodeDef.new()
	skill.id = &"fixture_dew_skill"
	skill.cost_material = &"fixture_dew"
	skill.base_cost = 1
	Content.skills[skill.id] = skill
	var sim := EconomySim.new()
	assert_str(String(sim.wanted_material())).is_equal("fixture_dew")
	assert_str(String(sim.best_area())).is_equal("fixture_meadow")


func test_bot_uses_highest_fast_area_when_nothing_is_wanted() -> void:
	_add_fixture_area()
	GameState.unlock_area(&"fixture_meadow")
	for id in Content.skills:
		GameState.skills[id] = Content.skill(id).max_rank
	var sim := EconomySim.new()
	assert_str(String(sim.wanted_material())).is_equal("")
	assert_str(String(sim.best_area())).is_equal("fixture_meadow")


## A second, harder area (difficulty step StatMath.AREA_DIFFICULTY_STEP) with one creature and one material, added to
## Content in memory only. The starter is made strong enough to clear both areas quickly.
func _add_fixture_area() -> void:
	GameState.creatures[GameState.STARTER_CREATURE].level = StatMath.MAX_LEVEL
	GameState.make_rainbow(GameState.STARTER_CREATURE)
	var material := MaterialDef.new()
	material.id = &"fixture_dew"
	material.area_id = &"fixture_meadow"
	Content.materials[material.id] = material
	var creature := CreatureDef.new()
	creature.id = &"fixture_bud"
	creature.area_id = &"fixture_meadow"
	creature.hp = 10.0
	Content.creatures[creature.id] = creature
	var area := AreaDef.new()
	area.id = &"fixture_meadow"
	area.order = 2
	area.difficulty = StatMath.default_area_difficulty(2)
	area.creature_ids.assign([creature.id])
	area.material_ids.assign([material.id])
	Content.areas[area.id] = area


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


## P4-12: the model's field cap grows with SPAWN_LIMIT ranks, like the game's spawner.
func test_spawn_cap_counts_spawn_limit_skills() -> void:
	var sim := EconomySim.new()
	assert_int(sim._spawn_cap()).is_equal(EconomySim.SPAWN_CAP)
	var effect := SkillEffect.new()
	effect.kind = SkillEffect.Kind.SPAWN_LIMIT
	effect.value_per_rank = 1.0
	var def := SkillNodeDef.new()
	def.id = &"t_sim_limit"
	def.effects = [effect]
	Content.skills[def.id] = def
	GameState.skills[def.id] = 2
	assert_int(sim._spawn_cap()).is_equal(EconomySim.SPAWN_CAP + 2)


## P4-14: the model picks tiers with the game's spawn mix, which RARITY_SHIFT skills move.
func test_pool_weights_follow_the_rarity_mix() -> void:
	var sim := EconomySim.new()
	var pool := Content.spawn_pool(&"forest")
	var by_tier := func(weights: Array[float]) -> Array[float]:
		var out: Array[float] = [0.0, 0.0, 0.0]
		for i in pool.size():
			out[pool[i].tier] += weights[i]
		return out
	var start: Array[float] = by_tier.call(sim._weights_for(pool))
	for tier in 3:
		assert_float(start[tier]).is_equal_approx(StatMath.SPAWN_TIER_WEIGHTS[tier], 0.0001)
	var effect := SkillEffect.new()
	effect.kind = SkillEffect.Kind.RARITY_SHIFT
	effect.value_per_rank = StatMath.RARITY_SHIFT_FULL
	var def := SkillNodeDef.new()
	def.id = &"t_sim_rarity"
	def.effects = [effect]
	Content.skills[def.id] = def
	GameState.skills[def.id] = 1
	var full: Array[float] = by_tier.call(sim._weights_for(pool))
	for tier in 3:
		assert_float(full[tier]).is_equal_approx(StatMath.MAX_SPAWN_TIER_WEIGHTS[tier], 0.0001)


func test_run_disconnects_the_skill_listener() -> void:
	var sim := EconomySim.new()
	sim.run(1.0)
	assert_bool(EventBus.skill_bought.is_connected(sim._on_skill_bought)).is_false()
