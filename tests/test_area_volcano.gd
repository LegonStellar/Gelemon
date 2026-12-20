extends GdUnitTestSuite
## Area 4 (volcano) data: P4-3.

const AREA_ID := &"volcano"


func test_volcano_area_data() -> void:
	var area := Content.area(AREA_ID)
	assert_object(area).is_not_null()
	assert_int(area.order).is_equal(4)
	assert_str(String(area.tile_ramp)).is_equal("volcano")
	assert_int(area.creature_ids.size()).is_equal(7)
	assert_int(area.material_ids.size()).is_equal(3)
	assert_float(area.enemy_difficulty()).is_equal(StatMath.default_area_difficulty(4))


func test_volcano_creatures_and_materials_belong_to_area() -> void:
	var area := Content.area(AREA_ID)
	for cid in area.creature_ids:
		var def := Content.creature(cid)
		assert_str(String(def.area_id)).is_equal("volcano")
		assert_str(String(def.recipe.ramp)).is_equal("volcano")
	for mid in area.material_ids:
		assert_str(String(Content.material(mid).area_id)).is_equal("volcano")


func test_volcano_creatures_look_different() -> void:
	var seen: Dictionary = {}
	for cid in Content.area(AREA_ID).creature_ids:
		var r := Content.creature(cid).recipe
		var key := "%d/%s/%d/%s" % [r.body_shape, r.size, r.eye_count, r.accessories]
		assert_bool(seen.has(key)).override_failure_message("%s looks like %s" % [cid, seen.get(key)]).is_false()
		seen[key] = cid


func test_unlock_skill_unlocks_volcano() -> void:
	var area := Content.area(AREA_ID)
	var node := Content.skill(area.unlock_skill_id)
	assert_object(node).is_not_null()
	assert_int(node.effects[0].kind).is_equal(SkillEffect.Kind.AREA_UNLOCK)
	assert_str(String(node.effects[0].scope_id)).is_equal("volcano")


func test_unlock_skill_costs_sunstone_and_follows_dune_passage() -> void:
	var node := Content.skill(&"volcano_passage")
	assert_str(String(node.cost_material)).is_equal("sunstone")
	assert_bool(&"dune_passage" in node.prerequisites).is_true()


func test_volcano_has_one_buff_with_its_own_stat_mix() -> void:
	var mixes: Array[String] = []
	for cid in Content.area(AREA_ID).creature_ids:
		var def := Content.creature(cid)
		if def.is_buff():
			mixes.append(String(cid))
			assert_int(def.buffs.size()).is_equal(2)
			assert_bool(def.buffs.has(&"damage") and def.buffs.has(&"fire_rate")).is_true()
	assert_int(mixes.size()).is_equal(1)
