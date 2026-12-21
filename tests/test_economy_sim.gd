extends GdUnitTestSuite
## Tests for the headless economy simulator (tools/economy_sim.gd, task P1-5, reworked in P4-7).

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
	var hit_before := sim.best_hit()
	GameState.add_material(&"leaf_fiber", 1000)
	for i in 3:
		assert_bool(GameState.buy_skill(&"forest_might")).is_true()
	assert_float(sim.best_hit()).is_greater(hit_before)
	# A small boost may not save a whole hit, so the kill is never slower.
	assert_float(sim.kill_seconds(&"mossling", false)).is_less_equal(before)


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
	# The next skills cost forest materials, which only the forest drops.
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


## P4-7: once every rank is bought, the bot plays where missing creatures and rainbows come fastest.
func test_bot_hunts_missing_rainbows_when_every_skill_is_bought() -> void:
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
	for heading in ["Skill purchases", "Pacing", "Longest mid/late gap", "Rift opens", "Rift to 100 %", "Time to 100 %", "Areas", "Creatures", "Final team"]:
		assert_str(report).contains(heading)


func test_run_leaves_no_signal_connections() -> void:
	var sim := EconomySim.new()
	sim.run(1.0)
	assert_bool(EventBus.creature_unlocked.is_connected(sim._on_creature_unlocked)).is_false()


## P4-7: the model's field cap is the Spawner's own cap, Stats.spawn_limit(): 5 at the start,
## raised by SPAWN_LIMIT ranks, never above StatMath.MAX_SPAWN_LIMIT (20).
func test_spawn_cap_is_the_spawners_limit() -> void:
	var sim := EconomySim.new()
	assert_int(sim._spawn_cap()).is_equal(StatMath.BASE_SPAWN_LIMIT)
	var def := _fixture_limit_skill()
	GameState.skills[def.id] = 2
	assert_int(sim._spawn_cap()).is_equal(StatMath.BASE_SPAWN_LIMIT + 2)
	assert_int(sim._spawn_cap()).is_equal(Stats.spawn_limit())
	GameState.skills[def.id] = 100
	assert_int(sim._spawn_cap()).is_equal(StatMath.MAX_SPAWN_LIMIT)


func test_run_never_puts_more_enemies_on_the_board_than_the_limit() -> void:
	var sim := EconomySim.new()
	sim.run(SHORT_RUN_MINUTES)
	assert_int(sim.max_field_seen).is_greater(0)
	assert_int(sim.max_field_seen).is_less_equal(Stats.spawn_limit())
	assert_int(sim.max_field_seen).is_less_equal(StatMath.MAX_SPAWN_LIMIT)


func _fixture_limit_skill() -> SkillNodeDef:
	var effect := SkillEffect.new()
	effect.kind = SkillEffect.Kind.SPAWN_LIMIT
	effect.value_per_rank = 1.0
	var def := SkillNodeDef.new()
	def.id = &"t_sim_limit"
	def.effects = [effect]
	Content.skills[def.id] = def
	return def


## P4-7: the area numbers the simulator caches are the game's own (Stats), in every area.
func test_area_numbers_come_from_stats() -> void:
	var sim := EconomySim.new()
	for area in Content.areas_in_order():
		var info := sim._area_info(area.id)
		assert_float(info.interval).is_equal_approx(Stats.spawn_interval(area.id), 0.000001)
		assert_int(info.limit).is_equal(Stats.spawn_limit())
		assert_float(info.rainbow).is_equal_approx(Stats.rainbow_chance(null, area.id), 0.0000001)
		for def: CreatureDef in info.pool:
			var per: Dictionary = info.per_creature[def.id]
			assert_float(per.xp).is_equal_approx(Stats.xp_for_defeat(def, area.id), 0.000001)
			assert_float(per.hp).is_equal_approx(Stats.enemy_hp(def.id, area.id, false), 0.000001)
			assert_float(per.rift).is_equal_approx(Stats.rift_drop_chance(def, false, area.id), 0.000001)
			assert_float(per.rift_rainbow).is_equal_approx(Stats.rift_drop_chance(def, true, area.id), 0.000001)
			assert_float(per.yield).is_equal_approx(
					Stats.multiplier(SkillEffect.Kind.MATERIAL_YIELD, def, &"", area.id) * Stats.area_yield_boost(area.id), 0.000001)


## The per-tier shortcut in _area_info must still match Stats once tier and area skills are owned.
func test_area_numbers_match_stats_with_every_skill_owned() -> void:
	for id in Content.skills:
		GameState.skills[id] = Content.skill(id).max_rank
	test_area_numbers_come_from_stats()


## The rift's rainbow chance is Stats.rainbow_chance for the rift (its boost included), and the
## spawn weights are Stats.spawn_tier_weights() split within each tier.
func test_rift_uses_the_real_rainbow_chance_and_mix() -> void:
	var sim := EconomySim.new()
	var info := sim._area_info(&"rift")
	assert_float(info.rainbow).is_greater(StatMath.BASE_RAINBOW_CHANCE)
	assert_float(info.rainbow).is_equal_approx(StatMath.area_rainbow_chance(0.0, Content.area(&"rift").rainbow_boost), 0.0000001)
	var by_tier: Array[float] = [0.0, 0.0, 0.0]
	var pool: Array[CreatureDef] = info.pool
	for i in pool.size():
		by_tier[pool[i].tier] += info.weights[i]
	for tier in 3:
		assert_float(by_tier[tier]).is_equal_approx(Stats.spawn_tier_weights()[tier], 0.0001)


## The cached team stats match Stats.team_stat for every member, BUFFs included.
func test_cached_team_stats_match_stats() -> void:
	for id in [&"fernfox", &"elderwisp", &"sproutkin", &"tidesinger"]:
		GameState.unlock_creature(id)
	for i in 3:
		GameState.add_team_slot()
	GameState.set_team_slot(1, &"fernfox")
	GameState.set_team_slot(2, &"elderwisp")
	GameState.set_team_slot(3, &"tidesinger")
	GameState.creatures[&"elderwisp"].level = 40
	GameState.make_rainbow(&"fernfox")
	GameState.add_material(&"leaf_fiber", 1000)
	GameState.buy_skill(&"forest_might")
	Stats.refresh_buffs()
	var sim := EconomySim.new()
	var members := GameState.team_members()
	var attackers := sim.attackers_of(members)
	for a in attackers:
		assert_float(a.rate).is_equal_approx(Stats.team_stat(a.id, &"fire_rate"), 0.000001)
		assert_float(a.range).is_equal_approx(Stats.team_stat(a.id, &"attack_range"), 0.000001)
		assert_float(a.on_target).is_equal_approx(Stats.team_stat(a.id, &"damage"), 0.000001)
	assert_int(attackers.size()).is_equal(2)


## A defeat through the simulator's cached path gives what GameState.on_enemy_defeated gives.
func test_fast_defeat_matches_the_game() -> void:
	GameState.unlock_creature(&"sproutkin")
	var sim := EconomySim.new()
	sim._running = true
	var xp_before: float = GameState.creatures[&"sproutkin"].xp
	sim._defeat(&"sproutkin", false)
	var fast_xp: float = GameState.creatures[&"sproutkin"].xp - xp_before
	var fast_fiber := GameState.material_count(&"leaf_fiber")
	sim._running = false
	GameState.on_enemy_defeated(&"sproutkin", false)
	assert_float(GameState.creatures[&"sproutkin"].xp - xp_before - fast_xp).is_equal_approx(fast_xp, 0.000001)
	assert_int(GameState.material_count(&"leaf_fiber")).is_equal(fast_fiber * 2)


## Hits to kill use the best attacker's damage per hit and the area's HP (P4-7 report).
func test_hits_to_kill_at_the_start() -> void:
	var sim := EconomySim.new()
	var hp := Stats.enemy_hp(&"mossling", &"forest", false)
	assert_float(sim.hits_to_kill(&"mossling", &"forest")).is_equal(ceilf(hp / Stats.team_stat(&"mossling", &"damage")))
	assert_float(sim.best_hit()).is_equal_approx(Stats.team_stat(&"mossling", &"damage"), 0.000001)


func test_area_unlocks_record_hits() -> void:
	var sim := EconomySim.new()
	sim._running = true
	sim._on_area_unlocked(&"lagoon")
	sim._running = false
	var entry: Dictionary = sim.area_unlocks[0]
	assert_float(entry.common_hits).is_equal(sim.hits_to_kill(&"bubblet", &"lagoon"))
	assert_float(entry.rare_hits).is_equal(sim.hits_to_kill(&"lumenray", &"lagoon"))
	assert_float(entry.previous_common_hits).is_equal(sim.hits_to_kill(&"barkbeetle", &"forest"))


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
