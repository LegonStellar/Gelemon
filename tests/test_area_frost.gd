extends GdUnitTestSuite
## Area 5 (frost) data: P4-4.

const AREA_ID := &"frost"


func test_frost_area_data() -> void:
	var area := Content.area(AREA_ID)
	assert_object(area).is_not_null()
	assert_int(area.order).is_equal(5)
	assert_str(String(area.tile_ramp)).is_equal("frost")
	assert_int(area.creature_ids.size()).is_equal(7)
	assert_int(area.material_ids.size()).is_equal(3)
	assert_float(area.enemy_difficulty()).is_equal(StatMath.default_area_difficulty(5))


func test_frost_creatures_and_materials_belong_to_area() -> void:
	var area := Content.area(AREA_ID)
	for cid in area.creature_ids:
		var def := Content.creature(cid)
		assert_str(String(def.area_id)).is_equal("frost")
		assert_str(String(def.recipe.ramp)).is_equal("frost")
	for mid in area.material_ids:
		assert_str(String(Content.material(mid).area_id)).is_equal("frost")


func test_frost_creatures_look_different() -> void:
	var seen: Dictionary = {}
	for cid in Content.area(AREA_ID).creature_ids:
		var r := Content.creature(cid).recipe
		var key := "%d/%s/%d/%s" % [r.body_shape, r.size, r.eye_count, r.accessories]
		assert_bool(seen.has(key)).override_failure_message("%s looks like %s" % [cid, seen.get(key)]).is_false()
		seen[key] = cid


func test_unlock_skill_unlocks_frost() -> void:
	var area := Content.area(AREA_ID)
	var node := Content.skill(area.unlock_skill_id)
	assert_object(node).is_not_null()
	assert_int(node.effects[0].kind).is_equal(SkillEffect.Kind.AREA_UNLOCK)
	assert_str(String(node.effects[0].scope_id)).is_equal("frost")


func test_frost_has_one_buff_with_own_stat_mix() -> void:
	var buffs: Array[StringName] = []
	for cid in Content.area(AREA_ID).creature_ids:
		if Content.creature(cid).attack_style == CreatureDef.AttackStyle.BUFF:
			buffs.append(cid)
	assert_int(buffs.size()).is_equal(1)
	var stats: Array = Content.creature(buffs[0]).buffs.keys()

	assert_array(stats).contains_exactly_in_any_order([&"damage", &"move_speed"])


func test_frost_passage_requires_previous_unlock() -> void:
	var node := Content.skill(&"frost_passage")
	assert_bool(&"dune_passage" in node.prerequisites).is_true()
