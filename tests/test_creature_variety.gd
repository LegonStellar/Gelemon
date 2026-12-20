extends GdUnitTestSuite
## P4-13: every creature has its own look, made only of known parts, and it fits the drawn extent.

## Largest wobble plus hit squash the view applies (see CreatureView._paint and play_hit).
const MAX_SQUASH := 1.24
const MIN_SQUASH := 0.94
## Accessories added by P4-13 (the older ones are single-purpose: mushroom_cap, leaf, ...).
const NEW_ACCESSORIES: Array[StringName] = [&"tail", &"fins", &"spines", &"ears", &"antennae", &"antlers", &"feet"]


func _recipes() -> Dictionary:
	var out: Dictionary = {}
	for id: StringName in Content.creatures:
		out[id] = Content.creature(id).recipe
	return out


## The recipe without ramp and size: two creatures with the same key look alike.
func _look_key(r: CreatureRecipe) -> String:
	var accs := r.accessories.duplicate()
	accs.sort()
	return "%d/%d/%d/%d/%d/%s" % [r.body_shape, r.eye_count, r.eye_style, r.mouth, r.marking, accs]


func test_there_are_35_creatures() -> void:
	assert_int(Content.creatures.size()).is_equal(35)


func test_recipes_only_use_known_parts() -> void:
	for id: StringName in _recipes():
		var r: CreatureRecipe = _recipes()[id]
		assert_bool(CreatureRecipe.BodyShape.values().has(r.body_shape)).is_true()
		assert_bool(CreatureRecipe.EyeStyle.values().has(r.eye_style)).is_true()
		assert_bool(CreatureRecipe.Mouth.values().has(r.mouth)).is_true()
		assert_bool(CreatureRecipe.Marking.values().has(r.marking)).is_true()
		assert_bool(Palette.RAMPS.has(r.ramp)).is_true()
		if r.accent_ramp != &"":
			assert_bool(Palette.RAMPS.has(r.accent_ramp)).override_failure_message("%s: unknown accent" % id).is_true()
		assert_int(r.accessories.size()).is_less_equal(CreatureRecipe.MAX_ACCESSORIES)
		for acc in r.accessories:
			assert_bool(CreatureRecipe.KNOWN_ACCESSORIES.has(acc)).override_failure_message("%s: unknown accessory %s" % [id, acc]).is_true()
		assert_int(r.accessories.size()).is_equal(_unique(r.accessories).size())


func _unique(list: Array[StringName]) -> Array:
	var seen: Dictionary = {}
	for x in list:
		seen[x] = true
	return seen.keys()


func test_no_two_creatures_in_an_area_share_body_shape_and_accessories() -> void:
	for area in Content.areas_in_order():
		var seen: Dictionary = {}
		for cid in area.creature_ids:
			var r := Content.creature(cid).recipe
			var accs := r.accessories.duplicate()
			accs.sort()
			var key := "%d/%s" % [r.body_shape, accs]
			assert_bool(seen.has(key)).override_failure_message("%s and %s: same shape and accessories" % [cid, seen.get(key)]).is_false()
			seen[key] = cid


func test_no_two_creatures_share_a_recipe_apart_from_ramp_and_size() -> void:
	var seen: Dictionary = {}
	for id: StringName in _recipes():
		var key := _look_key(_recipes()[id])
		assert_bool(seen.has(key)).override_failure_message("%s looks like %s" % [id, seen.get(key)]).is_false()
		seen[key] = id


func test_every_new_part_is_used_by_at_least_two_creatures() -> void:
	var uses: Dictionary = {}
	for id: StringName in _recipes():
		var r: CreatureRecipe = _recipes()[id]
		for part in [
			"shape%d" % r.body_shape, "eye%d" % r.eye_style, "mouth%d" % r.mouth, "marking%d" % r.marking,
		]:
			uses[part] = uses.get(part, 0) + 1
		for acc in r.accessories:
			uses["acc_%s" % acc] = uses.get("acc_%s" % acc, 0) + 1
	var expected: Array[String] = []
	for shape in CreatureRecipe.BodyShape.values():
		expected.append("shape%d" % shape)
	for style in CreatureRecipe.EyeStyle.values():
		expected.append("eye%d" % style)
	for mouth in CreatureRecipe.Mouth.values():
		if mouth != CreatureRecipe.Mouth.NONE:
			expected.append("mouth%d" % mouth)
	for marking in CreatureRecipe.Marking.values():
		if marking != CreatureRecipe.Marking.NONE:
			expected.append("marking%d" % marking)
	for acc in NEW_ACCESSORIES:
		expected.append("acc_%s" % acc)
	for part in expected:
		assert_int(uses.get(part, 0)).override_failure_message("%s used by %d creatures" % [part, uses.get(part, 0)]).is_greater_equal(2)


func test_buff_creatures_read_as_support() -> void:
	var count := 0
	for id: StringName in Content.creatures:
		var def := Content.creature(id)
		if def.attack_style != CreatureDef.AttackStyle.BUFF:
			continue
		count += 1
		var r := def.recipe
		assert_bool(r.eye_style in [CreatureRecipe.EyeStyle.HAPPY, CreatureRecipe.EyeStyle.SPARKLE]).override_failure_message("%s: support creatures have kind eyes" % id).is_true()
		assert_bool(r.mouth in [CreatureRecipe.Mouth.FANGS, CreatureRecipe.Mouth.TUSKS]).override_failure_message("%s: no fangs on a support creature" % id).is_false()
	assert_int(count).is_equal(5)


func test_rares_are_grander_than_the_rest_of_their_area() -> void:
	for area in Content.areas_in_order():
		for cid in area.creature_ids:
			var def := Content.creature(cid)
			if def.tier != CreatureDef.Tier.RARE:
				continue
			assert_int(def.recipe.accessories.size()).is_equal(CreatureRecipe.MAX_ACCESSORIES)
			for other_id in area.creature_ids:
				if other_id != cid:
					assert_float(def.recipe.size).override_failure_message("%s not bigger than %s" % [cid, other_id]).is_greater(Content.creature(other_id).recipe.size)


func test_every_creature_is_drawn_inside_the_extent_box() -> void:
	for id: StringName in Content.creatures:
		var box := CreatureView.measure(Content.creature(id))
		var msg := "%s draws %s" % [id, box]
		assert_float(box.size.x).override_failure_message("%s has no size" % id).is_greater(0.0)
		assert_float(box.position.x).override_failure_message(msg).is_greater_equal(-CreatureView.EXTENT_HALF_WIDTH * MIN_SQUASH - 0.001)
		assert_float(box.end.x).override_failure_message(msg).is_less_equal(CreatureView.EXTENT_HALF_WIDTH * MIN_SQUASH + 0.001)
		assert_float(box.position.y).override_failure_message(msg).is_greater_equal(-CreatureView.EXTENT_UP / MAX_SQUASH - 0.001)
		assert_float(box.end.y).override_failure_message(msg).is_less_equal(CreatureView.EXTENT_DOWN / MAX_SQUASH + 0.001)


func test_every_shape_and_part_draws_without_error() -> void:
	# Every shape with every accessory, mouth, eye style and marking, in the probing mode.
	for shape in CreatureRecipe.BodyShape.values():
		var def := CreatureDef.new()
		def.recipe = CreatureRecipe.new()
		def.recipe.body_shape = shape
		def.recipe.accessories.assign(CreatureRecipe.KNOWN_ACCESSORIES.slice(0, 3))
		for style in CreatureRecipe.EyeStyle.values():
			def.recipe.eye_style = style
			def.recipe.mouth = style % CreatureRecipe.Mouth.size()
			def.recipe.marking = style % CreatureRecipe.Marking.size()
			assert_float(CreatureView.measure(def).size.x).is_greater(0.0)
