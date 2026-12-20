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


func after_test() -> void:
	for id: StringName in [&"t_spawn", &"t_spawn_area", &"t_yield", &"t_yield_area", &"t_rainbow_rift", &"t_rainbow_forest"]:
		Content.skills.erase(id)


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
	Content.skills[&"t_yield_area"].effects = [_effect(SkillEffect.Kind.MATERIAL_YIELD, 2.0, SkillEffect.Scope.CREATURE, &"mossling")]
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
