extends GdUnitTestSuite
## P4-13: every material has its own clear shape, and the 3 materials of an area form a set.


func test_no_two_materials_in_an_area_share_a_shape() -> void:
	for area in Content.areas_in_order():
		var seen: Dictionary = {}
		for mid in area.material_ids:
			var def := Content.material(mid)
			assert_bool(seen.has(def.icon_shape)).override_failure_message("%s and %s share a shape" % [mid, seen.get(def.icon_shape)]).is_false()
			seen[def.icon_shape] = mid


func test_no_two_materials_in_the_game_share_a_shape() -> void:
	var seen: Dictionary = {}
	for mid: StringName in Content.materials:
		var def := Content.material(mid)
		assert_bool(seen.has(def.icon_shape)).override_failure_message("%s and %s share a shape" % [mid, seen.get(def.icon_shape)]).is_false()
		seen[def.icon_shape] = mid


func test_every_material_uses_a_known_ramp_and_draws() -> void:
	for mid: StringName in Content.materials:
		var def := Content.material(mid)
		assert_bool(Palette.RAMPS.has(def.ramp)).is_true()
		var view: MaterialView = auto_free(MaterialView.new())
		view.material_def = def
		var body := MaterialView.shape_points(def.icon_shape, MaterialView.RADIUS)
		assert_int(body.size()).is_greater_equal(3)
		# The lit part exists, so the icon has both a shadow and a highlight.
		var inner := PackedVector2Array()
		for p in body:
			inner.append(p * 0.85 + Palette.LIGHT_DIR * MaterialView.RADIUS * 0.2)
		assert_int(Geometry2D.intersect_polygons(body, inner).size()).override_failure_message("%s has no lit part" % mid).is_greater(0)


func test_each_area_set_shares_its_ramp() -> void:
	# At least two of an area's three materials use the same ramp, so they read as a set.
	# The special area has only the rift drop (P4-11), so it has no set.
	for area in Content.areas_in_order():
		if area.is_special or area.material_ids.is_empty():
			continue
		var counts: Dictionary = {}
		for mid in area.material_ids:
			var ramp := Content.material(mid).ramp
			counts[ramp] = counts.get(ramp, 0) + 1
		var most := 0
		for n: int in counts.values():
			most = maxi(most, n)
		assert_int(most).override_failure_message("%s: no shared ramp" % area.id).is_greater_equal(2)
