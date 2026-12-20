extends GdUnitTestSuite
## P4-5: the lagoon, desert, volcano and frost arms of the skill star are filled.

const FILLED_ORDERS: Array[int] = [2, 3, 4, 5]
const MIN_ARM_NODES := 38
const MAX_ARM_NODES := 44


func _arm_nodes(area_id: StringName) -> Array[SkillNodeDef]:
	var result: Array[SkillNodeDef] = []
	for def: SkillNodeDef in Content.skills.values():
		if Content.arm_of(def) == area_id:
			result.append(def)
	return result


func _filled_areas() -> Array[AreaDef]:
	var result: Array[AreaDef] = []
	for area in Content.areas_in_order():
		if area.order in FILLED_ORDERS:
			result.append(area)
	return result


func test_each_filled_arm_has_about_forty_nodes() -> void:
	for area in _filled_areas():
		var count := _arm_nodes(area.id).size()
		assert_int(count).override_failure_message("%s arm has %d nodes" % [area.id, count]) \
				.is_between(MIN_ARM_NODES, MAX_ARM_NODES)


func test_every_main_material_pays_for_some_node() -> void:
	var used: Dictionary = {}
	for def: SkillNodeDef in Content.skills.values():
		used[def.cost_material] = true
	for area in Content.areas_in_order():
		if area.is_special:
			continue
		for mat_id in area.material_ids:
			assert_bool(used.has(mat_id)).override_failure_message("%s is never a cost" % mat_id).is_true()


func test_each_filled_arm_has_its_own_boosts_global_boosts_and_one_team_slot() -> void:
	for area in _filled_areas():
		var own := 0
		var global := 0
		var slots := 0
		for def in _arm_nodes(area.id):
			for effect in def.effects:
				if effect.kind == SkillEffect.Kind.TEAM_SLOT:
					slots += 1
				elif effect.kind != SkillEffect.Kind.AREA_UNLOCK:
					if effect.scope == SkillEffect.Scope.AREA:
						own += 1
					elif effect.scope == SkillEffect.Scope.ALL:
						global += 1
		assert_int(own).override_failure_message("%s own boosts" % area.id).is_greater(5)
		assert_int(global).override_failure_message("%s global boosts" % area.id).is_greater(5)
		assert_int(slots).is_equal(1)


func test_each_filled_arm_uses_every_effect_kind() -> void:
	for area in _filled_areas():
		var kinds: Dictionary = {}
		for def in _arm_nodes(area.id):
			for effect in def.effects:
				kinds[effect.kind] = true
		# The rift drop chance belongs to the rift arm (P4-11), which pays in the rift drop.
		for kind in SkillEffect.Kind.values():
			if kind == SkillEffect.Kind.RIFT_DROP_CHANCE:
				continue
			assert_bool(kinds.has(kind)).override_failure_message("%s lacks kind %d" % [area.id, kind]).is_true()


func test_each_filled_arm_has_tier_boosts_and_both_scopes_of_limit_and_buff() -> void:
	for area in _filled_areas():
		var tier_xp := false
		var tier_rainbow := false
		var scopes: Dictionary = {}
		for def in _arm_nodes(area.id):
			for effect in def.effects:
				if effect.scope == SkillEffect.Scope.TIER:
					tier_xp = tier_xp or effect.kind == SkillEffect.Kind.XP_RATE
					tier_rainbow = tier_rainbow or effect.kind == SkillEffect.Kind.RAINBOW_CHANCE
				if effect.kind == SkillEffect.Kind.SPAWN_LIMIT or effect.kind == SkillEffect.Kind.BUFF_POWER:
					scopes[[effect.kind, effect.scope]] = true
					if effect.kind == SkillEffect.Kind.BUFF_POWER:
						assert_float(effect.value_per_rank).is_less_equal(0.03)
		assert_bool(tier_xp).override_failure_message("%s has no tier XP node" % area.id).is_true()
		assert_bool(tier_rainbow).override_failure_message("%s has no tier rainbow node" % area.id).is_true()
		for kind in [SkillEffect.Kind.SPAWN_LIMIT, SkillEffect.Kind.BUFF_POWER]:
			for scope in [SkillEffect.Scope.ALL, SkillEffect.Scope.AREA]:
				assert_bool(scopes.has([kind, scope])).override_failure_message("%s lacks %d/%d" % [area.id, kind, scope]).is_true()


func test_five_team_slot_nodes_in_total() -> void:
	var total := 0
	for def: SkillNodeDef in Content.skills.values():
		for effect in def.effects:
			if effect.kind == SkillEffect.Kind.TEAM_SLOT:
				total += 1
	assert_int(total).is_equal(5)


func test_area_spawn_rate_nodes_name_their_own_area() -> void:
	for area in _filled_areas():
		for def in _arm_nodes(area.id):
			for effect in def.effects:
				if effect.kind == SkillEffect.Kind.SPAWN_RATE and effect.scope == SkillEffect.Scope.AREA:
					assert_str(String(effect.scope_id)).is_equal(String(area.id))


func test_each_filled_arm_spends_all_three_of_its_materials() -> void:
	for area in _filled_areas():
		var mats: Dictionary = {}
		for def in _arm_nodes(area.id):
			mats[def.cost_material] = true
		for mat_id in area.material_ids:
			assert_bool(mats.has(mat_id)).override_failure_message("%s arm never costs %s" % [area.id, mat_id]).is_true()
