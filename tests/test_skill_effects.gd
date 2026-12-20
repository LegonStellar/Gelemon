extends GdUnitTestSuite


func before_test() -> void:
	GameState.new_game()


func _effect(kind: SkillEffect.Kind, per_rank: float, scope: SkillEffect.Scope = SkillEffect.Scope.ALL, scope_id: StringName = &"") -> SkillEffect:
	var e := SkillEffect.new()
	e.kind = kind
	e.value_per_rank = per_rank
	e.scope = scope
	e.scope_id = scope_id
	return e


func _grant(id: StringName, effects: Array[SkillEffect], rank: int) -> void:
	var def := SkillNodeDef.new()
	def.id = id
	def.effects = effects
	Content.skills[id] = def
	GameState.skills[id] = rank


func _tier_effect(kind: SkillEffect.Kind, per_rank: float, tier: CreatureDef.Tier, stat: StringName = &"damage") -> SkillEffect:
	var e := _effect(kind, per_rank, SkillEffect.Scope.TIER)
	e.tier = tier
	e.stat = stat
	return e


func after_test() -> void:
	for id: StringName in [&"t_spawn", &"t_spawn_area", &"t_yield", &"t_yield_area", &"t_rainbow_rift",
			&"t_rainbow_forest", &"t_tier", &"t_limit", &"t_limit_area", &"t_power", &"t_power_area"]:
		Content.skills.erase(id)
	GameState.new_game()
	Stats.refresh_buffs()


func test_spawn_interval_default() -> void:
	assert_float(Stats.spawn_interval()).is_equal_approx(StatMath.BASE_SPAWN_INTERVAL, 0.0001)


func test_spawn_rate_shortens_interval_per_rank() -> void:
	_grant(&"t_spawn", [_effect(SkillEffect.Kind.SPAWN_RATE, 0.25)], 4)
	assert_float(Stats.spawn_interval()).is_equal_approx(StatMath.BASE_SPAWN_INTERVAL / 2.0, 0.0001)


func test_spawn_interval_has_floor() -> void:
	_grant(&"t_spawn", [_effect(SkillEffect.Kind.SPAWN_RATE, 1000.0)], 1)
	assert_float(Stats.spawn_interval()).is_equal(StatMath.MIN_SPAWN_INTERVAL)


func test_material_yield_whole_and_fraction() -> void:
	var def := Content.creature(&"mossling")
	assert_int(Stats.roll_material_amount(def)).is_equal(1)
	_grant(&"t_yield", [_effect(SkillEffect.Kind.MATERIAL_YIELD, 1.0)], 1)
	assert_int(Stats.roll_material_amount(def)).is_equal(2)
	_grant(&"t_yield", [_effect(SkillEffect.Kind.MATERIAL_YIELD, 0.5)], 1)
	for i in 50:
		assert_int(Stats.roll_material_amount(def)).is_between(1, 2)


func test_material_yield_scope_applies_to_drops() -> void:
	var def := Content.creature(&"mossling")
	_grant(&"t_yield_area", [_effect(SkillEffect.Kind.MATERIAL_YIELD, 2.0, SkillEffect.Scope.AREA, &"no_such_area")], 1)
	assert_int(Stats.roll_material_amount(def)).is_equal(1)
	Content.skills[&"t_yield_area"].effects = [_tier_effect(SkillEffect.Kind.MATERIAL_YIELD, 2.0, CreatureDef.Tier.COMMON)]
	GameState.on_enemy_defeated(&"mossling", false)
	assert_int(GameState.material_count(&"leaf_fiber")).is_equal(3)


func test_area_spawn_rate_only_in_matching_area() -> void:
	_grant(&"t_spawn_area", [_effect(SkillEffect.Kind.SPAWN_RATE, 0.25, SkillEffect.Scope.AREA, &"area_a")], 4)
	assert_float(Stats.spawn_interval(&"area_a")).is_equal_approx(StatMath.BASE_SPAWN_INTERVAL / 2.0, 0.0001)
	assert_float(Stats.spawn_interval(&"area_b")).is_equal_approx(StatMath.BASE_SPAWN_INTERVAL, 0.0001)


func test_area_spawn_rate_defaults_to_current_area() -> void:
	_grant(&"t_spawn_area", [_effect(SkillEffect.Kind.SPAWN_RATE, 0.25, SkillEffect.Scope.AREA, &"area_a")], 4)
	GameState.current_area = &"area_a"
	assert_float(Stats.spawn_interval()).is_equal_approx(StatMath.BASE_SPAWN_INTERVAL / 2.0, 0.0001)
	GameState.current_area = &"area_b"
	assert_float(Stats.spawn_interval()).is_equal_approx(StatMath.BASE_SPAWN_INTERVAL, 0.0001)


func test_global_and_area_spawn_rate_stack() -> void:
	_grant(&"t_spawn", [_effect(SkillEffect.Kind.SPAWN_RATE, 0.25)], 2)
	_grant(&"t_spawn_area", [_effect(SkillEffect.Kind.SPAWN_RATE, 0.25, SkillEffect.Scope.AREA, &"area_a")], 2)
	assert_float(Stats.spawn_interval(&"area_a")).is_equal_approx(StatMath.BASE_SPAWN_INTERVAL / 2.0, 0.0001)
	assert_float(Stats.spawn_interval(&"area_b")).is_equal_approx(StatMath.BASE_SPAWN_INTERVAL / 1.5, 0.0001)


func test_area_spawn_interval_has_floor() -> void:
	_grant(&"t_spawn_area", [_effect(SkillEffect.Kind.SPAWN_RATE, 1000.0, SkillEffect.Scope.AREA, &"area_a")], 1)
	assert_float(Stats.spawn_interval(&"area_a")).is_equal(StatMath.MIN_SPAWN_INTERVAL)


func test_rainbow_chance_matches_area_scope_on_spawn_area() -> void:
	_grant(&"t_rainbow_rift", [_effect(SkillEffect.Kind.RAINBOW_CHANCE, 1.0, SkillEffect.Scope.AREA, &"rift")], 1)
	var forest_creature := Content.creature(&"mossling")
	var base := StatMath.rainbow_chance(1.0)
	var rift_boost := Content.area(&"rift").rainbow_boost
	# Rift-scoped node applies to a forest creature spawned in the rift (on top of the rift's
	# own endgame boost, P4-6)...
	assert_float(Stats.rainbow_chance(forest_creature, &"rift")).is_equal_approx(
			StatMath.rainbow_chance(2.0 * rift_boost), 0.00001)
	# ...and not in the forest.
	assert_float(Stats.rainbow_chance(forest_creature, &"forest")).is_equal_approx(base, 0.00001)


func test_forest_scoped_rainbow_does_not_apply_in_rift() -> void:
	_grant(&"t_rainbow_forest", [_effect(SkillEffect.Kind.RAINBOW_CHANCE, 1.0, SkillEffect.Scope.AREA, &"forest")], 1)
	var forest_creature := Content.creature(&"mossling")
	# Only the rift's own endgame boost (P4-6) applies there.
	assert_float(Stats.rainbow_chance(forest_creature, &"rift")).is_equal_approx(
			StatMath.rainbow_chance(Content.area(&"rift").rainbow_boost), 0.00001)
	# Without a spawn area the creature's home area is used, as before.
	assert_float(Stats.rainbow_chance(forest_creature)).is_equal_approx(StatMath.rainbow_chance(2.0), 0.00001)


# --- TIER scope (P4-12) ---

func test_tier_scope_matches_only_creatures_of_that_tier() -> void:
	var common := Content.creature(&"mossling")
	var uncommon := Content.creature(&"thornback")
	var rare := Content.creature(&"elderwisp")
	_grant(&"t_tier", [_tier_effect(SkillEffect.Kind.XP_RATE, 0.5, CreatureDef.Tier.UNCOMMON)], 2)
	assert_float(Stats.multiplier(SkillEffect.Kind.XP_RATE, uncommon)).is_equal_approx(2.0, 0.0001)
	assert_float(Stats.multiplier(SkillEffect.Kind.XP_RATE, common)).is_equal(1.0)
	assert_float(Stats.multiplier(SkillEffect.Kind.XP_RATE, rare)).is_equal(1.0)
	# No creature: only ALL scope applies.
	assert_float(Stats.multiplier(SkillEffect.Kind.XP_RATE)).is_equal(1.0)
	# In any area: tier scope does not depend on where the enemy is fought.
	assert_float(Stats.xp_for_defeat(uncommon, &"forest")).is_equal_approx(
			StatMath.xp_for_defeat(uncommon.tier) * 2.0 * Stats.area_xp_boost(&"forest"), 0.0001)


func test_tier_scope_stat_boost_applies_to_team_creatures_of_that_tier() -> void:
	_grant(&"t_tier", [_tier_effect(SkillEffect.Kind.STAT_MULT, 0.1, CreatureDef.Tier.COMMON, &"damage")], 3)
	var mossling := Content.creature(&"mossling")
	assert_float(Stats.team_stat(&"mossling", &"damage")).is_equal_approx(
			StatMath.team_stat(mossling.damage, 1, false, 1.3), 0.0001)
	GameState.unlock_creature(&"thornback")
	var thornback := Content.creature(&"thornback")
	assert_float(Stats.team_stat(&"thornback", &"damage")).is_equal_approx(
			StatMath.team_stat(thornback.damage, 1, false), 0.0001)


func test_tier_scope_never_applies_to_spawns() -> void:
	_grant(&"t_tier", [_tier_effect(SkillEffect.Kind.SPAWN_RATE, 1.0, CreatureDef.Tier.COMMON),
			_tier_effect(SkillEffect.Kind.SPAWN_LIMIT, 3.0, CreatureDef.Tier.COMMON)], 1)
	assert_float(Stats.spawn_interval()).is_equal_approx(StatMath.BASE_SPAWN_INTERVAL, 0.0001)
	assert_int(Stats.spawn_limit()).is_equal(StatMath.BASE_SPAWN_LIMIT)


# --- Spawn limit (P4-12) ---

func test_spawn_limit_default_is_base() -> void:
	assert_int(Stats.spawn_limit()).is_equal(StatMath.BASE_SPAWN_LIMIT)


func test_spawn_limit_all_scope_raises_cap_everywhere() -> void:
	_grant(&"t_limit", [_effect(SkillEffect.Kind.SPAWN_LIMIT, 1.0)], 2)
	assert_int(Stats.spawn_limit(&"forest")).is_equal(StatMath.BASE_SPAWN_LIMIT + 2)
	assert_int(Stats.spawn_limit(&"lagoon")).is_equal(StatMath.BASE_SPAWN_LIMIT + 2)


func test_spawn_limit_area_scope_only_in_that_area() -> void:
	_grant(&"t_limit_area", [_effect(SkillEffect.Kind.SPAWN_LIMIT, 1.0, SkillEffect.Scope.AREA, &"lagoon")], 3)
	assert_int(Stats.spawn_limit(&"lagoon")).is_equal(StatMath.BASE_SPAWN_LIMIT + 3)
	assert_int(Stats.spawn_limit(&"forest")).is_equal(StatMath.BASE_SPAWN_LIMIT)
	GameState.current_area = &"lagoon"
	assert_int(Stats.spawn_limit()).is_equal(StatMath.BASE_SPAWN_LIMIT + 3)
	GameState.current_area = &"forest"
	assert_int(Stats.spawn_limit()).is_equal(StatMath.BASE_SPAWN_LIMIT)


func test_spawn_limit_all_and_area_stack_and_cap() -> void:
	_grant(&"t_limit", [_effect(SkillEffect.Kind.SPAWN_LIMIT, 1.0)], 1)
	_grant(&"t_limit_area", [_effect(SkillEffect.Kind.SPAWN_LIMIT, 1.0, SkillEffect.Scope.AREA, &"forest")], 1)
	assert_int(Stats.spawn_limit(&"forest")).is_equal(StatMath.BASE_SPAWN_LIMIT + 2)
	assert_int(Stats.spawn_limit(&"lagoon")).is_equal(StatMath.BASE_SPAWN_LIMIT + 1)
	_grant(&"t_limit", [_effect(SkillEffect.Kind.SPAWN_LIMIT, 1000.0)], 1)
	assert_int(Stats.spawn_limit(&"lagoon")).is_equal(StatMath.MAX_SPAWN_LIMIT)


func test_spawn_limit_math_rounds_down_within_bounds() -> void:
	assert_int(StatMath.spawn_limit(0.0)).is_equal(StatMath.BASE_SPAWN_LIMIT)
	assert_int(StatMath.spawn_limit(1.9)).is_equal(StatMath.BASE_SPAWN_LIMIT + 1)
	var tenths := 0.0
	for i in 10:
		tenths += 0.1
	assert_int(StatMath.spawn_limit(tenths)).is_equal(StatMath.BASE_SPAWN_LIMIT + 1)
	assert_int(StatMath.spawn_limit(-5.0)).is_equal(StatMath.BASE_SPAWN_LIMIT)
	assert_int(StatMath.spawn_limit(1000.0)).is_equal(StatMath.MAX_SPAWN_LIMIT)


# --- BUFF power (P4-12) ---

## Puts the forest BUFF creature (fernfox) on the team next to mossling.
func _join_fernfox() -> void:
	GameState.unlock_creature(&"fernfox")
	GameState.add_team_slot()
	GameState.set_team_slot(GameState.team_slots - 1, &"fernfox")
	Stats.refresh_buffs()


func test_buff_power_math_grows_only_the_bonus() -> void:
	assert_float(StatMath.buff_multiplier(1.2, 1, false, 1.5)).is_equal_approx(1.3, 0.0001)
	assert_float(StatMath.buff_multiplier(1.2, 50, true, 1.1)).is_equal_approx(1.0 + 0.2 * 1.49 * 1.5 * 1.1, 0.0001)
	# A x1 boost stays at x1, whatever the power.
	assert_float(StatMath.buff_multiplier(1.0, 100, true, 3.0)).is_equal(1.0)
	assert_float(StatMath.buff_multiplier(0.8, 1, false, 3.0)).is_equal(1.0)


func test_buff_power_all_scope_strengthens_team_buff() -> void:
	_join_fernfox()
	var base: float = Content.creature(&"fernfox").buffs[&"fire_rate"]
	assert_float(Stats.team_buff_multiplier(&"fire_rate")).is_equal_approx(base, 0.0001)
	_grant(&"t_power", [_effect(SkillEffect.Kind.BUFF_POWER, 0.02)], 5)
	Stats.refresh_buffs()
	assert_float(Stats.team_buff_multiplier(&"fire_rate")).is_equal_approx(1.0 + (base - 1.0) * 1.1, 0.0001)
	# Stats fernfox does not boost stay at x1.
	assert_float(Stats.team_buff_multiplier(&"damage")).is_equal(1.0)


func test_buff_power_area_scope_matches_the_buff_creatures_home_area() -> void:
	_join_fernfox()
	var base: float = Content.creature(&"fernfox").buffs[&"fire_rate"]
	_grant(&"t_power_area", [_effect(SkillEffect.Kind.BUFF_POWER, 0.5, SkillEffect.Scope.AREA, &"lagoon")], 1)
	Stats.refresh_buffs()
	assert_float(Stats.team_buff_multiplier(&"fire_rate")).is_equal_approx(base, 0.0001)
	_grant(&"t_power_area", [_effect(SkillEffect.Kind.BUFF_POWER, 0.5, SkillEffect.Scope.AREA, &"forest")], 1)
	Stats.refresh_buffs()
	assert_float(Stats.team_buff_multiplier(&"fire_rate")).is_equal_approx(1.0 + (base - 1.0) * 1.5, 0.0001)
	# The team's home-area rule: travelling does not change it.
	GameState.current_area = &"lagoon"
	Stats.refresh_buffs()
	assert_float(Stats.team_buff_multiplier(&"fire_rate")).is_equal_approx(1.0 + (base - 1.0) * 1.5, 0.0001)


func test_buying_buff_power_refreshes_the_team_buff() -> void:
	_join_fernfox()
	var base: float = Content.creature(&"fernfox").buffs[&"fire_rate"]
	assert_float(Stats.team_buff_multiplier(&"fire_rate")).is_equal_approx(base, 0.0001)
	# The shipped forest node (P4-12), bought through GameState with its real cost.
	var node := Content.skill(&"forest_chorus")
	for pre in node.prerequisites:
		GameState.skills[pre] = 1
	GameState.add_material(node.cost_material, node.cost_at(0))
	assert_bool(GameState.buy_skill(&"forest_chorus")).is_true()
	var power: float = node.effects[0].value_per_rank
	assert_float(Stats.team_buff_multiplier(&"fire_rate")).is_equal_approx(1.0 + (base - 1.0) * (1.0 + power), 0.0001)
