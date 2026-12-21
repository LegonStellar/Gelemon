extends GdUnitTestSuite

const ARENA_SCENE := preload("res://scenes/arena/arena.tscn")


func before_test() -> void:
	GameState.new_game()


func _make() -> Spawner:
	var arena := ARENA_SCENE.instantiate() as Arena
	add_child(arena)
	var spawner := arena.get_node("Spawner") as Spawner
	spawner.active = false
	spawner.rng.seed = 7
	return spawner


func test_pick_spawn_tier_follows_weights() -> void:
	var all: Array[bool] = [true, true, true]
	assert_int(StatMath.pick_spawn_tier(0.0, all)).is_equal(0)
	assert_int(StatMath.pick_spawn_tier(0.79, all)).is_equal(0)
	assert_int(StatMath.pick_spawn_tier(0.85, all)).is_equal(1)
	assert_int(StatMath.pick_spawn_tier(0.999, all)).is_equal(2)
	assert_int(StatMath.pick_spawn_tier(1.0, all)).is_equal(2)


func test_pick_spawn_tier_skips_missing_tiers() -> void:
	var no_rare: Array[bool] = [true, true, false]
	assert_int(StatMath.pick_spawn_tier(0.999, no_rare)).is_equal(1)
	var none: Array[bool] = [false, false, false]
	assert_int(StatMath.pick_spawn_tier(0.5, none)).is_equal(-1)


func test_spawn_places_enemy_with_hp_on_free_tile() -> void:
	var spawner := _make()
	var enemy := spawner.spawn()
	assert_object(enemy).is_not_null()
	assert_int(spawner.enemies().size()).is_equal(1)
	var expected := Stats.enemy_hp(enemy.creature.id, GameState.current_area, enemy.is_rainbow)
	assert_float(enemy.max_hp).is_equal(expected)
	assert_vector(Vector2(enemy.cell)).is_not_equal(Vector2(-1, -1))
	assert_bool(enemy.is_in_group(Arena.ENEMY_GROUP)).is_true()


func test_spawn_cap() -> void:
	var spawner := _make()
	for i in StatMath.BASE_SPAWN_LIMIT + 5:
		spawner.spawn()
	assert_int(spawner.enemies().size()).is_equal(StatMath.BASE_SPAWN_LIMIT)
	assert_object(spawner.spawn()).is_null()


func test_no_two_enemies_share_a_tile() -> void:
	var spawner := _make()
	for i in StatMath.BASE_SPAWN_LIMIT:
		spawner.spawn()
	var seen: Dictionary = {}
	for enemy in spawner.enemies():
		assert_bool(seen.has(enemy.cell)).is_false()
		seen[enemy.cell] = true


func test_fully_occupied_grid_spawns_nothing() -> void:
	var spawner := _make()
	var arena := spawner.get_parent() as Arena
	var cells := arena.tile_cells()
	for cell in cells:
		var e := Enemy.new()
		e.setup(Content.creature(&"mossling"), false, 1.0, cell)
		spawner.add_child(e)
		spawner.enemies().append(e)
	# Cap would stop first, so check the free-cell picker directly.
	assert_int(spawner.pick_free_cell(arena).size()).is_equal(0)


func test_removed_enemy_frees_its_tile_and_cap_slot() -> void:
	var spawner := _make()
	for i in StatMath.BASE_SPAWN_LIMIT:
		spawner.spawn()
	spawner.remove_enemy(spawner.enemies()[0])
	assert_object(spawner.spawn()).is_not_null()


func test_rainbow_roll_uses_stats_chance() -> void:
	var spawner := _make()
	# Guaranteed rainbow: a huge chance bonus via a fake skill is overkill; use many spawns instead.
	var rainbow_count := 0
	var total := 4000
	for i in total:
		var enemy := spawner.spawn()
		if enemy.is_rainbow:
			rainbow_count += 1
		spawner.remove_enemy(enemy)
	var expected := Stats.rainbow_chance() * total
	assert_float(float(rainbow_count)).is_between(expected * 0.3, expected * 2.5)


func test_rainbow_enemy_has_triple_hp() -> void:
	var spawner := _make()
	for i in 3000:
		var enemy := spawner.spawn()
		if enemy.is_rainbow:
			var base := Stats.enemy_hp(enemy.creature.id, GameState.current_area, false)
			assert_float(enemy.max_hp).is_equal(base * StatMath.RAINBOW_ENEMY_HP_MULT)
			return
		spawner.remove_enemy(enemy)
	fail("no rainbow enemy in 3000 spawns")


func test_picked_creatures_belong_to_area() -> void:
	var spawner := _make()
	var ids := Content.area(GameState.current_area).creature_ids
	for i in 200:
		assert_bool(spawner.pick_creature(GameState.current_area).id in ids).is_true()


func test_timed_spawn_uses_stats_interval() -> void:
	var spawner := _make()
	spawner.active = true
	spawner._process(Stats.spawn_interval() - 0.01)
	assert_int(spawner.enemies().size()).is_equal(0)
	spawner._process(0.02)
	assert_int(spawner.enemies().size()).is_equal(1)


func test_area_change_clears_enemies() -> void:
	var spawner := _make()
	spawner.spawn()
	EventBus.area_changed.emit(GameState.current_area)
	assert_int(spawner.enemies().size()).is_equal(0)


func test_timer_keeps_overshoot() -> void:
	var spawner := _make()
	spawner.active = true
	var interval := Stats.spawn_interval()
	# 10 frames of 0.15 x interval = 1.5 intervals -> exactly 1 spawn, 0.5 left over.
	for i in 10:
		spawner._process(interval * 0.15)
	assert_int(spawner.enemies().size()).is_equal(1)
	spawner._process(interval * 0.5)
	assert_int(spawner.enemies().size()).is_equal(2)


func test_long_frame_spawns_only_once() -> void:
	var spawner := _make()
	spawner.active = true
	spawner._process(Stats.spawn_interval() * 10.0)
	assert_int(spawner.enemies().size()).is_equal(1)


func test_directly_freed_enemy_releases_cap_slot() -> void:
	var spawner := _make()
	for i in StatMath.BASE_SPAWN_LIMIT:
		spawner.spawn()
	assert_object(spawner.spawn()).is_null()
	var victim := spawner.enemies()[0]
	victim.free()
	assert_int(spawner.enemies().size()).is_equal(StatMath.BASE_SPAWN_LIMIT - 1)
	assert_object(spawner.spawn()).is_not_null()


func test_enemy_take_hit_and_is_alive() -> void:
	var spawner := _make()
	var enemy := spawner.spawn()
	assert_bool(enemy.is_alive()).is_true()
	var chip := enemy.max_hp * 0.25
	enemy.take_hit(chip)
	assert_float(enemy.hp).is_equal(enemy.max_hp - chip)
	assert_bool(enemy.is_alive()).is_true()
	enemy.take_hit(enemy.max_hp * 10.0)
	assert_float(enemy.hp).is_equal(0.0)
	assert_bool(enemy.is_alive()).is_false()
	assert_bool(is_instance_valid(enemy)).is_true()
	assert_int(spawner.enemies().size()).is_equal(1)


## P4-12: the spawn cap comes from Stats, so a SPAWN_LIMIT node raises it.
func test_spawn_limit_skill_raises_cap() -> void:
	var effect := SkillEffect.new()
	effect.kind = SkillEffect.Kind.SPAWN_LIMIT
	effect.value_per_rank = 1.0
	var def := SkillNodeDef.new()
	def.id = &"t_spawner_limit"
	def.effects = [effect]
	Content.skills[def.id] = def
	GameState.skills[def.id] = 2
	var spawner := _make()
	for i in StatMath.BASE_SPAWN_LIMIT + 5:
		spawner.spawn()
	Content.skills.erase(def.id)
	assert_int(spawner.enemies().size()).is_equal(StatMath.BASE_SPAWN_LIMIT + 2)


## P4-14: the spawner picks tiers with Stats.spawn_tier_weights(), so RARITY_SHIFT ranks make
## rare creatures spawn more often (3 % -> 20 % with the full shift).
func test_rarity_shift_makes_rares_spawn_more_often() -> void:
	var spawner := _make()
	var count_rares := func() -> int:
		var rares := 0
		for i in 3000:
			if spawner.pick_creature(GameState.current_area).tier == CreatureDef.Tier.RARE:
				rares += 1
		return rares
	var before: int = count_rares.call()
	var effect := SkillEffect.new()
	effect.kind = SkillEffect.Kind.RARITY_SHIFT
	effect.value_per_rank = StatMath.RARITY_SHIFT_FULL
	var def := SkillNodeDef.new()
	def.id = &"t_spawner_rarity"
	def.effects = [effect]
	Content.skills[def.id] = def
	GameState.skills[def.id] = 1
	var after: int = count_rares.call()
	Content.skills.erase(def.id)
	assert_int(before).is_between(30, 180)
	assert_int(after).is_between(450, 750)
