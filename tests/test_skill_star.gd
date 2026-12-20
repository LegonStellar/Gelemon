extends GdUnitTestSuite
## P4-10: the skill tree star. Centre and starter unlock owned at the start, one arm per area,
## area unlock nodes linked to the centre, arm membership, colours and the snowflake layout.

## Arm direction by area order (DESIGN.md, Skill tree): forest down, lagoon down-right,
## desert down-left, volcano up-right, frost up-left, rift up. Axial hex steps.
const ARM_STEP_BY_ORDER := {
	1: Vector2i(0, 1),
	2: Vector2i(1, 0),
	3: Vector2i(-1, 1),
	4: Vector2i(1, -1),
	5: Vector2i(-1, 0),
	6: Vector2i(0, -1),
}
## A node must lie strictly inside its arm's 60-degree wedge (30 degrees each side of the spine).
const WEDGE_HALF_ANGLE := PI / 6.0

var _canvas: SkillTreeCanvas


func before_test() -> void:
	GameState.new_game()


# --- Start nodes ---------------------------------------------------------------

func test_new_game_owns_exactly_centre_and_starter_unlock() -> void:
	var starter_unlock := Content.areas_in_order()[0].unlock_skill_id
	assert_str(String(starter_unlock)).is_not_empty()
	assert_array(GameState.skills.keys()).contains_exactly_in_any_order([GameState.CENTRE_SKILL, starter_unlock])
	assert_int(GameState.skill_rank(GameState.CENTRE_SKILL)).is_equal(1)
	assert_int(GameState.skill_rank(starter_unlock)).is_equal(1)
	# Owning them changes nothing else: one team slot, only the starter area.
	assert_int(GameState.team_slots).is_equal(1)
	assert_array(GameState.unlocked_areas).contains_exactly([GameState.STARTER_AREA])


func test_start_nodes_are_maxed_and_cannot_be_bought() -> void:
	for id in GameState.start_skill_ids():
		var def := Content.skill(id)
		assert_object(def).is_not_null()
		assert_int(def.max_rank).is_equal(1)
		assert_bool(GameState.can_buy_skill(id)).is_false()


func test_centre_is_at_the_middle_with_no_prerequisites() -> void:
	var centre := Content.skill(GameState.CENTRE_SKILL)
	assert_object(centre).is_not_null()
	assert_vector(centre.tree_position).is_equal(Vector2i.ZERO)
	assert_array(centre.prerequisites).is_empty()
	assert_str(String(Content.arm_of(centre))).is_empty()


func test_only_the_centre_has_no_prerequisites() -> void:
	for id in Content.skills:
		if id != GameState.CENTRE_SKILL:
			assert_array(Content.skills[id].prerequisites) \
					.override_failure_message("%s has no prerequisites" % id).is_not_empty()


# --- Area unlock nodes -----------------------------------------------------------

func test_every_area_unlock_requires_only_the_centre_and_costs_previous_rare() -> void:
	var areas := Content.areas_in_order()
	for i in areas.size():
		var area := areas[i]
		var node := Content.skill(area.unlock_skill_id)
		assert_object(node).override_failure_message("%s has no unlock node" % area.id).is_not_null()
		assert_array(node.prerequisites).contains_exactly([GameState.CENTRE_SKILL])
		var unlocks: Array[StringName] = []
		for effect in node.effects:
			if effect.kind == SkillEffect.Kind.AREA_UNLOCK:
				unlocks.append(effect.scope_id)
		assert_array(unlocks).contains_exactly([area.id])
		if i == 0:
			assert_str(String(node.cost_material)).is_empty()
		else:
			var previous := areas[i - 1]
			assert_int(previous.order).is_equal(area.order - 1)
			assert_str(String(node.cost_material)) \
					.override_failure_message("%s should cost %s's rare material" % [node.id, previous.id]) \
					.is_equal(String(previous.material_ids[CreatureDef.Tier.RARE]))


func test_every_area_unlock_node_unlocks_its_area_when_bought() -> void:
	var areas := Content.areas_in_order()
	for i in range(1, areas.size()):
		var node := Content.skill(areas[i].unlock_skill_id)
		GameState.add_material(node.cost_material, node.cost_at(0))
		assert_bool(GameState.buy_skill(node.id)).is_true()
		assert_bool(GameState.unlocked_areas.has(areas[i].id)).is_true()


func test_unlock_node_belongs_to_the_arm_of_the_area_it_unlocks() -> void:
	for area in Content.areas_in_order():
		assert_str(String(Content.arm_of(Content.skill(area.unlock_skill_id)))).is_equal(String(area.id))


func test_unlock_nodes_sit_next_to_the_centre_in_their_arm_direction() -> void:
	for area in Content.areas_in_order():
		var node := Content.skill(area.unlock_skill_id)
		assert_vector(node.tree_position) \
				.override_failure_message("%s is not one step from the centre towards its arm" % node.id) \
				.is_equal(ARM_STEP_BY_ORDER[area.order])


# --- Arms ------------------------------------------------------------------------

func test_every_node_but_the_centre_belongs_to_an_area_arm() -> void:
	for id in Content.skills:
		if id == GameState.CENTRE_SKILL:
			continue
		var arm := Content.arm_of(Content.skills[id])
		assert_object(Content.area(arm)).override_failure_message("%s belongs to no area arm" % id).is_not_null()


func test_node_costing_an_area_material_is_in_that_arm() -> void:
	for id in Content.skills:
		var def: SkillNodeDef = Content.skills[id]
		if _is_unlock(def) or def.cost_material == &"":
			continue
		var mat := Content.material(def.cost_material)
		assert_str(String(Content.arm_of(def))).is_equal(String(mat.area_id))


func test_prerequisite_chain_stays_in_the_arm_and_leads_to_its_unlock_node() -> void:
	for id in Content.skills:
		var def: SkillNodeDef = Content.skills[id]
		if id == GameState.CENTRE_SKILL or _is_unlock(def):
			continue
		var arm := Content.arm_of(def)
		var unlock_id := Content.area(arm).unlock_skill_id
		var seen: Dictionary = {}
		var todo: Array[StringName] = def.prerequisites.duplicate()
		var reached := false
		while not todo.is_empty():
			var pre_id: StringName = todo.pop_back()
			if seen.has(pre_id):
				continue
			seen[pre_id] = true
			var pre := Content.skill(pre_id)
			assert_str(String(Content.arm_of(pre))) \
					.override_failure_message("%s (%s arm) requires %s from another arm" % [id, arm, pre_id]) \
					.is_equal(String(arm))
			if pre_id == unlock_id:
				reached = true
				continue
			todo.append_array(pre.prerequisites)
		assert_bool(reached).override_failure_message("%s does not lead back to %s" % [id, unlock_id]).is_true()


func test_team_slot_two_is_in_the_starter_arm() -> void:
	var slot_nodes: Array[StringName] = []
	for id in Content.skills:
		for effect in Content.skills[id].effects:
			if effect.kind == SkillEffect.Kind.TEAM_SLOT and Content.arm_of(Content.skills[id]) == GameState.STARTER_AREA:
				slot_nodes.append(id)
	assert_int(slot_nodes.size()).is_equal(1)


# --- Snowflake layout ----------------------------------------------------------------

func test_no_two_nodes_share_a_position() -> void:
	var seen: Dictionary = {}
	for id in Content.skills:
		var pos: Vector2i = Content.skills[id].tree_position
		assert_bool(seen.has(pos)).override_failure_message("%s overlaps %s" % [id, seen.get(pos)]).is_false()
		seen[pos] = id


func test_every_link_is_one_hex_step() -> void:
	for id in Content.skills:
		var def: SkillNodeDef = Content.skills[id]
		for pre_id in def.prerequisites:
			var gap := def.tree_point().distance_to(Content.skill(pre_id).tree_point())
			assert_float(gap).override_failure_message("%s -> %s is not one step" % [pre_id, id]).is_equal_approx(1.0, 0.0001)


func test_every_node_lies_inside_its_arm_wedge() -> void:
	for id in Content.skills:
		var def: SkillNodeDef = Content.skills[id]
		if id == GameState.CENTRE_SKILL:
			continue
		var area := Content.area(Content.arm_of(def))
		var spine := SkillNodeDef.axial_to_tree(ARM_STEP_BY_ORDER[area.order])
		var angle := absf(spine.angle_to(def.tree_point()))
		assert_float(angle).override_failure_message("%s is outside the %s arm" % [id, area.id]).is_less(WEDGE_HALF_ANGLE)


func test_axial_neighbours_are_one_unit_apart_at_60_degrees() -> void:
	var dirs: Array[Vector2] = []
	for order in ARM_STEP_BY_ORDER:
		var p := SkillNodeDef.axial_to_tree(ARM_STEP_BY_ORDER[order])
		assert_float(p.length()).is_equal_approx(1.0, 0.0001)
		dirs.append(p)
	# Forest is straight down, rift straight up.
	assert_vector(dirs[0]).is_equal_approx(Vector2.DOWN, Vector2.ONE * 0.0001)
	assert_vector(dirs[5]).is_equal_approx(Vector2.UP, Vector2.ONE * 0.0001)
	for i in dirs.size():
		for j in range(i + 1, dirs.size()):
			var angle := rad_to_deg(absf(dirs[i].angle_to(dirs[j])))
			assert_float(fmod(angle + 0.001, 60.0)).is_less(0.01)


func test_starter_arm_is_mirrored() -> void:
	# Every side branch has a twin on the other side of the spine.
	var positions: Dictionary = {}
	for id in Content.skills:
		var def: SkillNodeDef = Content.skills[id]
		if Content.arm_of(def) == GameState.STARTER_AREA:
			positions[def.tree_point().snapped(Vector2.ONE * 0.001)] = id
	for p: Vector2 in positions:
		var twin := Vector2(-p.x, p.y).snapped(Vector2.ONE * 0.001)
		assert_bool(positions.has(twin)).override_failure_message("%s has no mirror twin" % positions[p]).is_true()


# --- Canvas ----------------------------------------------------------------------

func test_fill_colour_is_the_arm_area_colour() -> void:
	var canvas := _make_canvas()
	assert_object(canvas.fill_colour(Content.skill(GameState.CENTRE_SKILL))).is_equal(Palette.SKILL_CENTRE_FILL)
	for id in Content.skills:
		var def: SkillNodeDef = Content.skills[id]
		var area := Content.area(Content.arm_of(def))
		if area == null:
			continue
		assert_object(canvas.fill_colour(def)).is_equal(Palette.shade(area.tile_ramp, Palette.SKILL_FILL_SHADE))


func test_arm_colours_differ() -> void:
	var canvas := _make_canvas()
	var seen: Dictionary = {}
	for area in Content.areas_in_order():
		var colour := canvas.fill_colour(Content.skill(area.unlock_skill_id))
		assert_bool(seen.has(colour)).override_failure_message("%s shares a colour" % area.id).is_false()
		seen[colour] = true
	assert_bool(seen.has(Palette.SKILL_CENTRE_FILL)).is_false()


func test_min_zoom_fits_the_whole_star() -> void:
	var canvas := _make_canvas()
	canvas.zoom_at(canvas.size / 2.0, 0.0001)
	assert_float(canvas.zoom).is_equal(canvas.min_zoom())
	canvas.origin = canvas.size / 2.0
	for id in Content.skills:
		var pos := canvas.node_screen_pos(Content.skills[id])
		assert_bool(Rect2(Vector2.ZERO, canvas.size).has_point(pos)) \
				.override_failure_message("%s is off screen at min zoom" % id).is_true()


func test_pan_is_limited_but_reaches_every_node() -> void:
	var canvas := _make_canvas()
	canvas.origin = Vector2(1e6, -1e6)
	canvas.clamp_origin()
	var limit := canvas.star_radius() * SkillTreeCanvas.NODE_SPACING * canvas.zoom
	assert_float(canvas.origin.x).is_equal_approx(canvas.size.x / 2.0 + limit, 0.01)
	assert_float(canvas.origin.y).is_equal_approx(canvas.size.y / 2.0 - limit, 0.01)
	# Any node can be put in the middle of the view.
	for id in Content.skills:
		var def: SkillNodeDef = Content.skills[id]
		canvas.origin = canvas.size / 2.0 - def.tree_point() * SkillTreeCanvas.NODE_SPACING * canvas.zoom
		canvas.clamp_origin()
		assert_vector(canvas.node_screen_pos(def)).is_equal_approx(canvas.size / 2.0, Vector2.ONE * 0.01)


func _make_canvas() -> SkillTreeCanvas:
	var canvas: SkillTreeCanvas = auto_free(SkillTreeCanvas.new())
	canvas.size = Vector2(800, 600)
	add_child(canvas)
	return canvas


func _is_unlock(def: SkillNodeDef) -> bool:
	for effect in def.effects:
		if effect.kind == SkillEffect.Kind.AREA_UNLOCK:
			return true
	return false
