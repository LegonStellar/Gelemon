extends GdUnitTestSuite
## Area 3 (desert) data: P4-2.

const AREA_ID := &"desert"


func test_desert_area_data() -> void:
	var area := Content.area(AREA_ID)
	assert_object(area).is_not_null()
	assert_int(area.order).is_equal(3)
	assert_str(String(area.tile_ramp)).is_equal("desert")
	assert_int(area.creature_ids.size()).is_equal(7)
	assert_int(area.material_ids.size()).is_equal(3)
	assert_float(area.enemy_difficulty()).is_equal(StatMath.default_area_difficulty(3))


func test_desert_creatures_and_materials_belong_to_area() -> void:
	var area := Content.area(AREA_ID)
	for cid in area.creature_ids:
		var def := Content.creature(cid)
		assert_str(String(def.area_id)).is_equal("desert")
		assert_str(String(def.recipe.ramp)).is_equal("desert")
	for mid in area.material_ids:
		assert_str(String(Content.material(mid).area_id)).is_equal("desert")


func test_desert_creatures_look_different() -> void:
	var seen: Dictionary = {}
	for cid in Content.area(AREA_ID).creature_ids:
		var r := Content.creature(cid).recipe
		var key := "%d/%s/%d/%s" % [r.body_shape, r.size, r.eye_count, r.accessories]
		assert_bool(seen.has(key)).override_failure_message("%s looks like %s" % [cid, seen.get(key)]).is_false()
		seen[key] = cid


func test_unlock_skill_unlocks_desert() -> void:
	var area := Content.area(AREA_ID)
	var node := Content.skill(area.unlock_skill_id)
	assert_object(node).is_not_null()
	assert_int(node.effects[0].kind).is_equal(SkillEffect.Kind.AREA_UNLOCK)
	assert_str(String(node.effects[0].scope_id)).is_equal("desert")
