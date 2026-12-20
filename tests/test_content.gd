extends GdUnitTestSuite
## Checks every data file follows the rules in docs/DESIGN.md. Fails fast when an agent adds bad data.


func test_main_areas_have_7_creatures_4_2_1() -> void:
	for area: AreaDef in Content.areas.values():
		if area.is_special:
			assert_int(area.creature_ids.size()).override_failure_message("%s: special area lists no creatures" % area.id).is_equal(0)
			continue
		var tiers := [0, 0, 0]
		for cid in area.creature_ids:
			var c := Content.creature(cid)
			assert_object(c).override_failure_message("%s: unknown creature %s" % [area.id, cid]).is_not_null()
			if c:
				assert_str(String(c.area_id)).is_equal(String(area.id))
				tiers[c.tier] += 1
		assert_array(tiers).override_failure_message("%s tiers %s, want [4, 2, 1]" % [area.id, tiers]).is_equal([4, 2, 1])


func test_main_areas_have_3_materials_by_tier() -> void:
	for area: AreaDef in Content.areas.values():
		if area.is_special:
			continue
		assert_int(area.material_ids.size()).is_equal(3)
		for i in area.material_ids.size():
			var m := Content.material(area.material_ids[i])
			assert_object(m).override_failure_message("%s: unknown material %s" % [area.id, area.material_ids[i]]).is_not_null()
			if m:
				assert_int(m.tier).is_equal(i)


func test_creatures_are_drawable() -> void:
	for c: CreatureDef in Content.creatures.values():
		assert_object(c.recipe).override_failure_message("%s has no recipe" % c.id).is_not_null()
		if c.recipe:
			assert_bool(Palette.RAMPS.has(c.recipe.ramp)).override_failure_message("%s: unknown ramp %s" % [c.id, c.recipe.ramp]).is_true()
			assert_int(c.recipe.accessories.size()).is_less_equal(CreatureRecipe.MAX_ACCESSORIES)


func test_skill_references_exist() -> void:
	var start_ids: Array[StringName] = GameState.start_skill_ids()
	for s: SkillNodeDef in Content.skills.values():
		if s.id in start_ids:
			# P4-10: the centre and starter unlock nodes are owned from the start and cost nothing.
			assert_str(String(s.cost_material)).is_empty()
			assert_int(s.max_rank).is_equal(1)
			continue
		assert_object(Content.material(s.cost_material)).override_failure_message("%s: unknown material %s" % [s.id, s.cost_material]).is_not_null()
		for pre in s.prerequisites:
			assert_object(Content.skill(pre)).override_failure_message("%s: unknown prerequisite %s" % [s.id, pre]).is_not_null()
		assert_int(s.cost_at(0)).is_greater(0)


func test_ids_match_file_names() -> void:
	for dir_key in Content.DATA_DIRS:
		var path: String = Content.DATA_DIRS[dir_key]
		for file in DirAccess.get_files_at(path):
			if file.ends_with(".tres"):
				var res = load(path.path_join(file))
				assert_str(String(res.id)).is_equal(file.get_basename())
