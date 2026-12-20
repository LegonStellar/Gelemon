extends GdUnitTestSuite
## P4-11: the rift drop (a rare extra drop in the special area only, chance by tier, always
## from a rainbow enemy) and the rift arm of the skill tree (about 40 final upgrades that cost it).

const ARENA_SCENE := preload("res://scenes/arena/arena.tscn")
const TEST_SKILLS: Array[StringName] = [&"t_drop_all", &"t_drop_rare"]
## Rift arm size: about 40 nodes (DESIGN.md, Skill tree), the unlock node included.
const ARM_MIN_NODES := 36
const ARM_MAX_NODES := 45


func before_test() -> void:
	GameState.new_game()


func after_test() -> void:
	for id: StringName in TEST_SKILLS:
		Content.skills.erase(id)
		GameState.skills.erase(id)


func _rift() -> AreaDef:
	for area in Content.areas_in_order():
		if area.is_special:
			return area
	return null


func _drop_id() -> StringName:
	return Content.rift_drop_id(_rift().id)


func _go_to_rift() -> void:
	GameState.unlock_area(_rift().id)
	assert_bool(GameState.travel_to(_rift().id)).is_true()


## A creature of `tier` from the first main area.
func _creature_of_tier(tier: int) -> CreatureDef:
	for id in Content.areas_in_order()[0].creature_ids:
		var def := Content.creature(id)
		if def.tier == tier:
			return def
	return null


func _grant(id: StringName, per_rank: float, scope: SkillEffect.Scope, tier: int = 0) -> void:
	var effect := SkillEffect.new()
	effect.kind = SkillEffect.Kind.RIFT_DROP_CHANCE
	effect.value_per_rank = per_rank
	effect.scope = scope
	effect.tier = tier as CreatureDef.Tier
	var def := SkillNodeDef.new()
	def.id = id
	def.effects = [effect]
	Content.skills[id] = def
	GameState.skills[id] = 1


# --- Data ---------------------------------------------------------------------------

func test_rift_drop_is_the_special_area_only_material() -> void:
	var rift := _rift()
	assert_int(rift.material_ids.size()).is_equal(1)
	var drop := Content.material(rift.material_ids[0])
	assert_object(drop).is_not_null()
	assert_str(String(drop.area_id)).is_equal(String(rift.id))
	assert_str(String(Content.rift_drop_id(rift.id))).is_equal(String(drop.id))
	for area in Content.areas_in_order():
		if not area.is_special:
			assert_str(String(Content.rift_drop_id(area.id))).is_empty()
	assert_str(String(Content.rift_drop_id(&"no_such_area"))).is_empty()


func test_rift_drop_has_its_own_icon() -> void:
	var drop := Content.material(_drop_id())
	assert_int(drop.icon_shape).is_equal(MaterialDef.IconShape.PRISM)
	for id: StringName in Content.materials:
		if id != drop.id:
			assert_int(Content.material(id).icon_shape).is_not_equal(MaterialDef.IconShape.PRISM)
	assert_int(MaterialView.shape_points(MaterialDef.IconShape.PRISM, MaterialView.RADIUS).size()).is_greater_equal(3)


# --- Chance -------------------------------------------------------------------------

func test_base_chance_by_tier() -> void:
	assert_float(StatMath.rift_drop_chance(CreatureDef.Tier.COMMON, false)).is_equal_approx(0.02, 0.000001)
	assert_float(StatMath.rift_drop_chance(CreatureDef.Tier.UNCOMMON, false)).is_equal_approx(0.05, 0.000001)
	assert_float(StatMath.rift_drop_chance(CreatureDef.Tier.RARE, false)).is_equal_approx(0.10, 0.000001)
	for tier in 3:
		assert_float(StatMath.rift_drop_chance(tier, true)).is_equal(1.0)
	# Skills multiply the chance, and it never goes above 1.
	assert_float(StatMath.rift_drop_chance(CreatureDef.Tier.COMMON, false, 2.0)).is_equal_approx(0.04, 0.000001)
	assert_float(StatMath.rift_drop_chance(CreatureDef.Tier.RARE, false, 100.0)).is_equal(1.0)


func test_chance_is_zero_outside_the_rift() -> void:
	for area in Content.areas_in_order():
		for tier in 3:
			var def := _creature_of_tier(tier)
			var chance := Stats.rift_drop_chance(def, false, area.id)
			if area.is_special:
				assert_float(chance).is_equal_approx(StatMath.RIFT_DROP_CHANCE_BY_TIER[tier], 0.000001)
			else:
				assert_float(chance).is_equal(0.0)
				assert_float(Stats.rift_drop_chance(def, true, area.id)).is_equal(0.0)


func test_rift_drop_chance_skill_all_and_tier_scope() -> void:
	var rift := _rift()
	var common := _creature_of_tier(CreatureDef.Tier.COMMON)
	var rare := _creature_of_tier(CreatureDef.Tier.RARE)
	_grant(&"t_drop_all", 1.0, SkillEffect.Scope.ALL)
	assert_float(Stats.rift_drop_chance(common, false, rift.id)).is_equal_approx(0.04, 0.000001)
	assert_float(Stats.rift_drop_chance(rare, false, rift.id)).is_equal_approx(0.20, 0.000001)
	_grant(&"t_drop_rare", 1.0, SkillEffect.Scope.TIER, CreatureDef.Tier.RARE)
	# The TIER effect boosts only rare enemies.
	assert_float(Stats.rift_drop_chance(common, false, rift.id)).is_equal_approx(0.04, 0.000001)
	assert_float(Stats.rift_drop_chance(rare, false, rift.id)).is_equal_approx(0.30, 0.000001)
	# Still nothing outside the rift.
	assert_float(Stats.rift_drop_chance(rare, false, &"forest")).is_equal(0.0)


# --- Defeats ------------------------------------------------------------------------

func test_rainbow_enemy_in_the_rift_always_drops_one_alongside_the_normal_drop() -> void:
	_go_to_rift()
	var def := _creature_of_tier(CreatureDef.Tier.COMMON)
	var normal: StringName = Content.area(def.area_id).material_ids[def.tier]
	for i in 5:
		GameState.on_enemy_defeated(def.id, true)
	assert_int(GameState.material_count(_drop_id())).is_equal(5 * StatMath.RIFT_DROP_AMOUNT)
	assert_int(GameState.material_count(normal)).is_greater_equal(5)


func test_no_rift_drop_outside_the_rift() -> void:
	for i in 50:
		GameState.on_enemy_defeated(&"mossling", true)
		GameState.on_enemy_defeated(&"elderwisp", false)
	assert_bool(GameState.materials.has(_drop_id())).is_false()


func test_rift_drop_rate_matches_the_tier_chance() -> void:
	_go_to_rift()
	seed(4242)
	var rolls := 4000
	for tier in 3:
		var before := GameState.material_count(_drop_id())
		var def := _creature_of_tier(tier)
		for i in rolls:
			GameState.on_enemy_defeated(def.id, false)
		var rate := float(GameState.material_count(_drop_id()) - before) / rolls
		var expected: float = StatMath.RIFT_DROP_CHANCE_BY_TIER[tier]
		assert_float(rate).override_failure_message("tier %d rate %f, want about %f" % [tier, rate, expected]) \
				.is_between(expected * 0.6, expected * 1.4)


func test_rift_drop_flies_to_its_new_hud_counter() -> void:
	_go_to_rift()
	var arena: Arena = auto_free(ARENA_SCENE.instantiate())
	add_child(arena)
	arena.spawner.active = false
	arena.team.follow_cursor = false
	var drop_id := _drop_id()
	assert_bool(arena.hud.displayed.has(drop_id)).is_false()
	var cell: Vector2i = arena.spawner.pick_free_cell(arena)[0]
	var enemy := arena.spawner.add_enemy(Content.creature(&"mossling"), true, cell)
	enemy.take_hit(enemy.max_hp)
	var ids: Array[StringName] = []
	for drop in arena.spawner.drops():
		ids.append(drop.material_id)
	assert_array(ids).contains([drop_id])
	# Its counter is there before it lands, last in area order, and the drop flies to it.
	assert_bool(arena.hud.displayed.has(drop_id)).is_true()
	assert_str(String(arena.hud.counter_materials(_rift().id).back())).is_equal(String(drop_id))
	var corner := Vector2(arena.get_viewport().get_visible_rect().size.x - ArenaHud.MARGIN, ArenaHud.MARGIN)
	assert_bool(arena.hud.counter_screen_position(drop_id) == corner).is_false()


# --- Rift arm -----------------------------------------------------------------------

func _arm_nodes() -> Array[SkillNodeDef]:
	var out: Array[SkillNodeDef] = []
	for id in Content.skills:
		var def: SkillNodeDef = Content.skills[id]
		if Content.arm_of(def) == _rift().id:
			out.append(def)
	return out


func test_rift_arm_has_about_40_nodes_all_costing_the_rift_drop() -> void:
	var unlock_id := _rift().unlock_skill_id
	var nodes := _arm_nodes()
	assert_int(nodes.size()).is_between(ARM_MIN_NODES, ARM_MAX_NODES)
	for def in nodes:
		if def.id == unlock_id:
			continue
		assert_str(String(def.cost_material)).override_failure_message("%s does not cost the rift drop" % def.id) \
				.is_equal(String(_drop_id()))
	# Nothing outside the arm costs the rift drop.
	for id in Content.skills:
		var def: SkillNodeDef = Content.skills[id]
		if def.cost_material == _drop_id():
			assert_str(String(Content.arm_of(def))).is_equal(String(_rift().id))


func test_rift_arm_boosts_every_game_stat() -> void:
	var found: Dictionary = {}
	for def in _arm_nodes():
		for effect in def.effects:
			if effect.kind == SkillEffect.Kind.STAT_MULT:
				found[effect.stat] = true
			else:
				found[effect.kind] = true
	for stat in Stats.TEAM_STATS:
		assert_bool(found.has(stat)).override_failure_message("no rift node boosts %s" % stat).is_true()
	var kinds: Array[SkillEffect.Kind] = [SkillEffect.Kind.XP_RATE, SkillEffect.Kind.MATERIAL_YIELD,
			SkillEffect.Kind.RAINBOW_CHANCE, SkillEffect.Kind.SPAWN_RATE, SkillEffect.Kind.SPAWN_LIMIT,
			SkillEffect.Kind.BUFF_POWER, SkillEffect.Kind.RIFT_DROP_CHANCE]
	for kind in kinds:
		assert_bool(found.has(kind)).override_failure_message("no rift node has kind %s" % SkillEffect.Kind.keys()[kind]).is_true()


func test_rift_drop_chance_effects_use_all_or_tier_scope() -> void:
	for id in Content.skills:
		for effect in Content.skills[id].effects:
			if effect.kind == SkillEffect.Kind.RIFT_DROP_CHANCE:
				assert_int(effect.scope).override_failure_message("%s: rift drop chance with AREA scope" % id) \
						.is_not_equal(SkillEffect.Scope.AREA)


func test_buying_a_rift_drop_chance_node_raises_the_chance() -> void:
	var id: StringName = &""
	for def in _arm_nodes():
		for effect in def.effects:
			if effect.kind == SkillEffect.Kind.RIFT_DROP_CHANCE and effect.scope == SkillEffect.Scope.ALL and def.prerequisites.size() > 0:
				id = def.id
				break
		if id != &"":
			break
	assert_str(String(id)).is_not_empty()
	var def := Content.skill(id)
	var common := _creature_of_tier(CreatureDef.Tier.COMMON)
	var before := Stats.rift_drop_chance(common, false, _rift().id)
	# Own its prerequisites and pay for one rank in rift drops.
	for pre in def.prerequisites:
		GameState.skills[pre] = 1
	GameState.add_material(_drop_id(), def.cost_at(0))
	assert_bool(GameState.buy_skill(id)).is_true()
	assert_float(Stats.rift_drop_chance(common, false, _rift().id)).is_greater(before)
