extends GdUnitTestSuite
## P4-14: the rules of the skill tree's six arms (DESIGN.md, Skill tree). Radial and mirror
## symmetry, price order along every path, area > rarity > global boost chains, team slots,
## and the global caps: enemy limit 20, rainbow 1 in 100, spawn mix 50/30/20.

## Kinds that boost a "game stat" (DESIGN.md): mirrored nodes may swap one for another.
const BOOST_KINDS: Array[SkillEffect.Kind] = [SkillEffect.Kind.STAT_MULT, SkillEffect.Kind.XP_RATE,
		SkillEffect.Kind.MATERIAL_YIELD, SkillEffect.Kind.SPAWN_RATE, SkillEffect.Kind.BUFF_POWER]
## Boost kinds that also have a rarity (TIER) scope, so their chain is area > rarity > global.
const TIER_CHAIN_KINDS: Array[SkillEffect.Kind] = [SkillEffect.Kind.STAT_MULT, SkillEffect.Kind.XP_RATE,
		SkillEffect.Kind.MATERIAL_YIELD]
## Kinds that only ever use ALL scope (P4-14).
const GLOBAL_ONLY_KINDS: Array[SkillEffect.Kind] = [SkillEffect.Kind.RAINBOW_CHANCE,
		SkillEffect.Kind.SPAWN_LIMIT, SkillEffect.Kind.RARITY_SHIFT]
const SPAWN_LIMIT_PER_MAIN_ARM := 2
const SPAWN_LIMIT_RIFT_ARM := 5
## Spawn limit nodes are among this many priciest nodes of their arm.
const SPAWN_LIMIT_PRICE_RANK := 4


func before_test() -> void:
	GameState.new_game()


func after_test() -> void:
	GameState.new_game()


# --- Helpers ---------------------------------------------------------------------

func _arm_nodes(area_id: StringName) -> Array[SkillNodeDef]:
	var result: Array[SkillNodeDef] = []
	for def: SkillNodeDef in Content.skills.values():
		if Content.arm_of(def) == area_id:
			result.append(def)
	return result


func _main_areas() -> Array[AreaDef]:
	var result: Array[AreaDef] = []
	for area in Content.areas_in_order():
		if not area.is_special:
			result.append(area)
	return result


func _rift() -> AreaDef:
	for area in Content.areas_in_order():
		if area.is_special:
			return area
	return null


## Material tier of a node's cost (the rift drop counts as its MaterialDef tier).
func _tier_of(def: SkillNodeDef) -> int:
	var mat := Content.material(def.cost_material)
	return mat.tier if mat else -1


## Price key: (material tier, first-rank cost). Compare with _pricier().
func _pricier(a: SkillNodeDef, b: SkillNodeDef) -> bool:
	var ta := _tier_of(a)
	var tb := _tier_of(b)
	return ta > tb or (ta == tb and a.cost_at(0) > b.cost_at(0))


func _is_unlock(def: SkillNodeDef) -> bool:
	for effect in def.effects:
		if effect.kind == SkillEffect.Kind.AREA_UNLOCK:
			return true
	return false


## Rotates an axial position by 60 degrees `times` times (forest down -> lagoon down-right ...).
func _rotate(pos: Vector2i, times: int) -> Vector2i:
	var q := pos.x
	var r := pos.y
	for i in times:
		var s := -q - r
		var nq := -s
		r = -q
		q = nq
	return Vector2i(q, r)


## How many 60-degree turns take the forest arm onto `area`'s arm.
func _turns_to(area: AreaDef) -> int:
	var forest_step := Content.skill(Content.areas_in_order()[0].unlock_skill_id).tree_position
	var step := Content.skill(area.unlock_skill_id).tree_position
	for n in 6:
		if _rotate(forest_step, n) == step:
			return n
	return -1


## Position -> node, for one arm.
func _by_position(area_id: StringName) -> Dictionary:
	var out: Dictionary = {}
	for def in _arm_nodes(area_id):
		out[def.tree_position] = def
	return out


## Mirror of an axial position across the spine whose first step is `spine`.
func _mirror(pos: Vector2i, spine: Vector2i) -> Vector2i:
	var d := SkillNodeDef.axial_to_tree(spine).normalized()
	var p := SkillNodeDef.axial_to_tree(pos)
	var m := 2.0 * p.dot(d) * d - p
	# Back to axial: x = q * sqrt(3)/2, y = r + q/2.
	var q := roundi(m.x / SkillNodeDef.AXIAL_Q_X)
	return Vector2i(q, roundi(m.y - q * 0.5))


## The effect "type" of a node, for mirror symmetry: every effect as group + scope, where every
## game-stat boost (BOOST_KINDS) is one group, so mirrored nodes may boost different stats.
func _effect_types(def: SkillNodeDef) -> Array[String]:
	var out: Array[String] = []
	for effect in def.effects:
		var group: String = "boost" if effect.kind in BOOST_KINDS else SkillEffect.Kind.keys()[effect.kind]
		out.append("%s/%d" % [group, effect.scope])
	out.sort()
	return out


func _own_everything() -> void:
	for id in Content.skills:
		GameState.skills[id] = Content.skills[id].max_rank
	Stats.refresh_buffs()


## Summed value x max rank of every effect of `kind` in an arm.
func _arm_total(area_id: StringName, kind: SkillEffect.Kind) -> float:
	var total := 0.0
	for def in _arm_nodes(area_id):
		for effect in def.effects:
			if effect.kind == kind:
				total += effect.value_per_rank * def.max_rank
	return total


# --- Shape -------------------------------------------------------------------------

func test_every_arm_has_the_same_node_count() -> void:
	var forest_count := _arm_nodes(Content.areas_in_order()[0].id).size()
	assert_int(forest_count).is_between(36, 48)
	for area in Content.areas_in_order():
		assert_int(_arm_nodes(area.id).size()).override_failure_message("%s arm size" % area.id).is_equal(forest_count)
	# Plus the centre: nothing else.
	assert_int(Content.skills.size()).is_equal(forest_count * Content.areas.size() + 1)


func test_arms_are_radially_symmetric() -> void:
	var forest := Content.areas_in_order()[0]
	var forest_nodes := _arm_nodes(forest.id)
	for area in Content.areas_in_order():
		var turns := _turns_to(area)
		assert_int(turns).override_failure_message("%s arm is not a rotation of the forest arm" % area.id).is_not_equal(-1)
		var here := _by_position(area.id)
		for def in forest_nodes:
			var pos := _rotate(def.tree_position, turns)
			assert_bool(here.has(pos)).override_failure_message("%s arm has no node at %s (forest %s)" % [area.id, pos, def.id]).is_true()
			if not here.has(pos):
				continue
			var twin: SkillNodeDef = here[pos]
			# Same links: the rotated prerequisite is the twin's prerequisite.
			var pres: Array[Vector2i] = []
			for pre in twin.prerequisites:
				pres.append(Content.skill(pre).tree_position)
			var expected: Array[Vector2i] = []
			for pre in def.prerequisites:
				expected.append(_rotate(Content.skill(pre).tree_position, turns))
			assert_array(pres).override_failure_message("%s links differ from forest %s" % [twin.id, def.id]) \
					.contains_exactly_in_any_order(expected)


func test_every_arm_is_mirror_symmetric_with_matching_effect_types() -> void:
	for area in Content.areas_in_order():
		var spine := Content.skill(area.unlock_skill_id).tree_position
		var here := _by_position(area.id)
		for pos: Vector2i in here:
			var def: SkillNodeDef = here[pos]
			var mirror_pos := _mirror(pos, spine)
			assert_bool(here.has(mirror_pos)).override_failure_message("%s has no mirror twin" % def.id).is_true()
			if not here.has(mirror_pos):
				continue
			var twin: SkillNodeDef = here[mirror_pos]
			assert_array(_effect_types(twin)).override_failure_message("%s and its mirror %s differ in type" % [def.id, twin.id]) \
					.is_equal(_effect_types(def))
			var pres: Array[Vector2i] = []
			for pre in twin.prerequisites:
				pres.append(Content.skill(pre).tree_position)
			for pre in def.prerequisites:
				var pre_pos := Content.skill(pre).tree_position
				var want := pre_pos if Content.skill(pre).id == GameState.CENTRE_SKILL else _mirror(pre_pos, spine)
				assert_bool(pres.has(want)).override_failure_message("%s link is not mirrored by %s" % [def.id, twin.id]).is_true()


func test_every_arm_starts_at_its_unlock_node_linked_to_the_centre() -> void:
	for area in Content.areas_in_order():
		var unlock := Content.skill(area.unlock_skill_id)
		assert_array(unlock.prerequisites).contains_exactly([GameState.CENTRE_SKILL])
		# Exactly one node hangs off the unlock node (the arm's spine), and every other node of
		# the arm has its single prerequisite inside the arm.
		var children := 0
		for def in _arm_nodes(area.id):
			if def.id == unlock.id:
				continue
			assert_int(def.prerequisites.size()).override_failure_message("%s has several prerequisites" % def.id).is_equal(1)
			if def.prerequisites[0] == unlock.id:
				children += 1
		assert_int(children).override_failure_message("%s unlock children" % area.id).is_equal(1)


# --- Prices ------------------------------------------------------------------------

func test_price_rises_along_every_path() -> void:
	for def: SkillNodeDef in Content.skills.values():
		for pre_id in def.prerequisites:
			var pre := Content.skill(pre_id)
			if pre_id == GameState.CENTRE_SKILL or _is_unlock(pre):
				continue
			assert_bool(_pricier(def, pre)) \
					.override_failure_message("%s (tier %d, %d) is not pricier than %s (tier %d, %d)" % [
						def.id, _tier_of(def), def.cost_at(0), pre_id, _tier_of(pre), pre.cost_at(0)]).is_true()


func test_main_arm_materials_go_common_then_uncommon_then_rare() -> void:
	for area in _main_areas():
		var mats: Dictionary = {}
		for def in _arm_nodes(area.id):
			if _is_unlock(def):
				continue
			assert_str(String(Content.material(def.cost_material).area_id)).is_equal(String(area.id))
			mats[def.cost_material] = true
		for mat_id in area.material_ids:
			assert_bool(mats.has(mat_id)).override_failure_message("%s arm never costs %s" % [area.id, mat_id]).is_true()


func test_rift_arm_costs_the_rift_drop() -> void:
	var rift := _rift()
	for def in _arm_nodes(rift.id):
		if not _is_unlock(def):
			assert_str(String(def.cost_material)).is_equal(String(Content.rift_drop_id(rift.id)))


func test_ranks_use_the_cost_formula_and_most_nodes_are_single_rank() -> void:
	var single := 0
	for def: SkillNodeDef in Content.skills.values():
		if def.max_rank == 1:
			single += 1
		assert_float(def.cost_growth).is_between(1.1, 1.2)
		assert_int(def.cost_at(1)).is_equal(ceili(def.base_cost * pow(def.cost_growth, 1)))
	assert_int(single * 2).is_greater(Content.skills.size())


# --- Boost chains ----------------------------------------------------------------

## Area > rarity > global: a rarity boost's prerequisite is the same boost for the arm's area,
## and a global boost's prerequisite is the same boost for a rarity (or for the area, for kinds
## with no rarity scope). In the rift arm, team stats start at rarity (no creature lives in the
## rift) and BUFF power is global only.
func test_boost_chains_are_linked_area_then_rarity_then_global() -> void:
	var rift_id := _rift().id
	for def: SkillNodeDef in Content.skills.values():
		var arm := Content.arm_of(def)
		for effect in def.effects:
			if not effect.kind in BOOST_KINDS or effect.scope == SkillEffect.Scope.AREA:
				continue
			var want := -1
			if effect.scope == SkillEffect.Scope.ALL:
				want = SkillEffect.Scope.TIER if effect.kind in TIER_CHAIN_KINDS else SkillEffect.Scope.AREA
				if arm == rift_id and effect.kind == SkillEffect.Kind.BUFF_POWER:
					continue
			elif effect.scope == SkillEffect.Scope.TIER:
				if arm == rift_id and effect.kind == SkillEffect.Kind.STAT_MULT:
					continue
				want = SkillEffect.Scope.AREA
			var pre := Content.skill(def.prerequisites[0])
			var found := false
			for pre_effect in pre.effects:
				if pre_effect.kind == effect.kind and pre_effect.scope == want \
						and (effect.kind != SkillEffect.Kind.STAT_MULT or pre_effect.stat == effect.stat):
					found = true
			assert_bool(found).override_failure_message("%s (%s scope %d) does not follow the same boost one scope down" % [
				def.id, SkillEffect.Kind.keys()[effect.kind], effect.scope]).is_true()
			assert_bool(_pricier(def, pre)).override_failure_message("%s is not pricier than %s" % [def.id, pre.id]).is_true()


func test_area_boosts_name_their_own_arm() -> void:
	for def: SkillNodeDef in Content.skills.values():
		for effect in def.effects:
			if effect.scope == SkillEffect.Scope.AREA and effect.kind != SkillEffect.Kind.AREA_UNLOCK:
				assert_str(String(effect.scope_id)).override_failure_message("%s boosts another area" % def.id) \
						.is_equal(String(Content.arm_of(def)))


func test_every_main_arm_has_area_rarity_and_global_boosts() -> void:
	for area in _main_areas():
		var scopes: Dictionary = {}
		for def in _arm_nodes(area.id):
			for effect in def.effects:
				if effect.kind in BOOST_KINDS:
					scopes[effect.scope] = scopes.get(effect.scope, 0) + 1
		for scope in SkillEffect.Scope.values():
			assert_int(scopes.get(scope, 0)).override_failure_message("%s scope %d boosts" % [area.id, scope]).is_greater(1)


func test_global_only_kinds_use_all_scope() -> void:
	for def: SkillNodeDef in Content.skills.values():
		for effect in def.effects:
			if effect.kind in GLOBAL_ONLY_KINDS:
				assert_int(effect.scope).override_failure_message("%s: %s is not global" % [def.id, SkillEffect.Kind.keys()[effect.kind]]) \
						.is_equal(SkillEffect.Scope.ALL)


# --- Team slots --------------------------------------------------------------------

func test_one_team_slot_per_main_arm_rising_in_price_and_none_in_the_rift() -> void:
	var last_cost := -1
	for area in Content.areas_in_order():
		var slots: Array[SkillNodeDef] = []
		for def in _arm_nodes(area.id):
			for effect in def.effects:
				if effect.kind == SkillEffect.Kind.TEAM_SLOT:
					slots.append(def)
		if area.is_special:
			assert_array(slots).override_failure_message("the rift arm has a team slot").is_empty()
			continue
		assert_int(slots.size()).override_failure_message("%s team slots" % area.id).is_equal(1)
		var slot := slots[0]
		assert_int(slot.max_rank).is_equal(1)
		assert_str(String(slot.cost_material)).is_equal(String(area.material_ids[CreatureDef.Tier.UNCOMMON]))
		assert_int(slot.cost_at(0)).override_failure_message("%s slot is not pricier than the last" % area.id).is_greater(last_cost)
		last_cost = slot.cost_at(0)


func test_team_slots_reach_six() -> void:
	_own_everything()
	var slots := 1
	for def: SkillNodeDef in Content.skills.values():
		for effect in def.effects:
			if effect.kind == SkillEffect.Kind.TEAM_SLOT:
				slots += def.max_rank
	assert_int(slots).is_equal(GameState.MAX_TEAM_SLOTS)


# --- Enemy limit --------------------------------------------------------------------

func test_spawn_limit_is_two_per_main_arm_and_five_in_the_rift() -> void:
	for area in _main_areas():
		assert_float(_arm_total(area.id, SkillEffect.Kind.SPAWN_LIMIT)).override_failure_message(area.id) \
				.is_equal_approx(SPAWN_LIMIT_PER_MAIN_ARM, 0.000001)
	assert_float(_arm_total(_rift().id, SkillEffect.Kind.SPAWN_LIMIT)).is_equal_approx(SPAWN_LIMIT_RIFT_ARM, 0.000001)


func test_spawn_limit_reaches_twenty_with_everything_and_every_rank_counts() -> void:
	assert_int(Stats.spawn_limit()).is_equal(StatMath.BASE_SPAWN_LIMIT)
	_own_everything()
	assert_int(StatMath.MAX_SPAWN_LIMIT).is_equal(20)
	assert_int(Stats.spawn_limit()).is_equal(StatMath.MAX_SPAWN_LIMIT)
	for def: SkillNodeDef in Content.skills.values():
		for effect in def.effects:
			if effect.kind != SkillEffect.Kind.SPAWN_LIMIT:
				continue
			GameState.skills[def.id] = def.max_rank - 1
			assert_int(Stats.spawn_limit()).override_failure_message("rank %d of %s does not count" % [def.max_rank, def.id]) \
					.is_equal(StatMath.MAX_SPAWN_LIMIT - 1)
			GameState.skills[def.id] = def.max_rank


func test_spawn_limit_nodes_are_rare_and_among_the_priciest() -> void:
	for area in Content.areas_in_order():
		var nodes := _arm_nodes(area.id)
		nodes.sort_custom(func(a: SkillNodeDef, b: SkillNodeDef) -> bool: return _pricier(a, b))
		for i in nodes.size():
			for effect in nodes[i].effects:
				if effect.kind == SkillEffect.Kind.SPAWN_LIMIT:
					assert_int(_tier_of(nodes[i])).is_equal(CreatureDef.Tier.RARE)
					assert_int(i).override_failure_message("%s is not among the priciest of its arm" % nodes[i].id) \
							.is_less(SPAWN_LIMIT_PRICE_RANK)


## 20 enemies still fit: every area's board keeps FREE_TILES_PER_ENEMY free tiles for each,
## and decorations may still block some tiles (at most half of the board goes to enemies).
func test_board_keeps_free_tiles_for_the_enemy_limit() -> void:
	for area in Content.areas_in_order():
		var tiles := area.grid_size.x * area.grid_size.y
		var reserved := StatMath.MAX_SPAWN_LIMIT * ArenaDecor.FREE_TILES_PER_ENEMY
		assert_int(ArenaDecor.max_blocked(area.grid_size)).override_failure_message(area.id).is_equal(tiles - reserved)
		assert_int(reserved * 2).override_failure_message("%s board is too small for %d enemies" % [area.id, StatMath.MAX_SPAWN_LIMIT]) \
				.is_less_equal(tiles)


# --- Rainbow chance ------------------------------------------------------------------

func test_rainbow_reaches_exactly_one_in_a_hundred_with_everything() -> void:
	assert_float(Stats.rainbow_chance(null, &"forest")).is_equal_approx(StatMath.BASE_RAINBOW_CHANCE, 0.0000001)
	_own_everything()
	# The nodes add up to exactly x2 (1 in 200 -> 1 in 100): none is wasted below the cap.
	assert_float(1.0 + Stats.global_bonus(SkillEffect.Kind.RAINBOW_CHANCE)) \
			.is_equal_approx(StatMath.MAX_RAINBOW_CHANCE / StatMath.BASE_RAINBOW_CHANCE, 0.000001)
	for area in Content.areas_in_order():
		assert_float(Stats.rainbow_chance(null, area.id)).override_failure_message(area.id) \
				.is_equal_approx(StatMath.MAX_RAINBOW_CHANCE, 0.0000001)
		assert_float(Stats.rainbow_chance(null, area.id)).is_less_equal(StatMath.MAX_RAINBOW_CHANCE)


func test_rainbow_nodes_sit_in_every_arm_and_cost_rare_material() -> void:
	for area in Content.areas_in_order():
		var count := 0
		for def in _arm_nodes(area.id):
			for effect in def.effects:
				if effect.kind == SkillEffect.Kind.RAINBOW_CHANCE:
					count += 1
					assert_int(_tier_of(def)).is_equal(CreatureDef.Tier.RARE)
		assert_int(count).override_failure_message("%s rainbow nodes" % area.id).is_greater(1)


# --- Rarity mix ----------------------------------------------------------------------

func test_rarity_mix_goes_from_80_17_3_to_50_30_20() -> void:
	var start: Array[float] = [80.0, 17.0, 3.0]
	var full: Array[float] = [50.0, 30.0, 20.0]
	assert_array(Stats.spawn_tier_weights()).is_equal(start)
	_own_everything()
	assert_float(Stats.rarity_shift()).is_equal_approx(StatMath.RARITY_SHIFT_FULL, 0.000001)
	assert_array(Stats.spawn_tier_weights()).is_equal(full)


func test_rarity_nodes_sit_mid_to_late_in_every_main_arm() -> void:
	for area in _main_areas():
		var count := 0
		for def in _arm_nodes(area.id):
			for effect in def.effects:
				if effect.kind == SkillEffect.Kind.RARITY_SHIFT:
					count += 1
					assert_int(_tier_of(def)).is_greater_equal(CreatureDef.Tier.UNCOMMON)
		assert_int(count).override_failure_message("%s rarity nodes" % area.id).is_greater(0)


# --- Rift drop -----------------------------------------------------------------------

func test_rift_arm_raises_the_rift_drop_chance() -> void:
	assert_float(_arm_total(_rift().id, SkillEffect.Kind.RIFT_DROP_CHANCE)).is_greater(0.0)
	for area in _main_areas():
		assert_float(_arm_total(area.id, SkillEffect.Kind.RIFT_DROP_CHANCE)).is_equal(0.0)


func test_every_main_material_pays_for_some_node() -> void:
	var used: Dictionary = {}
	for def: SkillNodeDef in Content.skills.values():
		used[def.cost_material] = true
	for area in _main_areas():
		for mat_id in area.material_ids:
			assert_bool(used.has(mat_id)).override_failure_message("%s is never a cost" % mat_id).is_true()


## Designer (2026-12-21): rainbow upgrades always matter in the rift. It starts at about
## 1 in 180, every RAINBOW_CHANCE rank raises it whatever the buying order, and only every
## rainbow node owned reaches exactly 1 in 100.
func test_rainbow_upgrades_matter_in_the_rift() -> void:
	var rift_id := _rift().id
	var start := Stats.rainbow_chance(null, rift_id)
	assert_float(start).is_equal_approx(1.0 / 180.0, 0.000001)
	var main_first: Array[SkillNodeDef] = []
	var rift_first: Array[SkillNodeDef] = []
	for def: SkillNodeDef in Content.skills.values():
		for effect in def.effects:
			if effect.kind == SkillEffect.Kind.RAINBOW_CHANCE:
				if Content.arm_of(def) == rift_id:
					main_first.push_back(def)
					rift_first.push_front(def)
				else:
					main_first.push_front(def)
					rift_first.push_back(def)
	for order: Array[SkillNodeDef] in [main_first, rift_first]:
		GameState.new_game()
		var last := start
		var ranks := 0
		var total := 0
		for def in order:
			total += def.max_rank
		for def in order:
			for rank in def.max_rank:
				GameState.skills[def.id] = rank + 1
				ranks += 1
				var now := Stats.rainbow_chance(null, rift_id)
				assert_float(now).override_failure_message("%s rank %d does nothing in the rift" % [def.id, rank + 1]).is_greater(last)
				if ranks < total:
					assert_float(now).override_failure_message("cap reached before every rainbow rank").is_less(StatMath.MAX_RAINBOW_CHANCE)
				last = now
		assert_float(last).is_equal_approx(StatMath.MAX_RAINBOW_CHANCE, 0.0000001)
		assert_float(last).is_less_equal(StatMath.MAX_RAINBOW_CHANCE)


func test_area_rainbow_chance_math() -> void:
	# No area boost: the same as the plain multiplier rule.
	for bonus: float in [0.0, 0.25, 0.5, 1.0]:
		assert_float(StatMath.area_rainbow_chance(bonus, 1.0)).is_equal_approx(StatMath.rainbow_chance(1.0 + bonus), 0.0000001)
	assert_float(StatMath.area_rainbow_chance(0.0, 1.5)).is_equal_approx(StatMath.BASE_RAINBOW_CHANCE * 1.5, 0.0000001)
	assert_float(StatMath.area_rainbow_chance(StatMath.RAINBOW_BONUS_FULL, 1.5)).is_equal(StatMath.MAX_RAINBOW_CHANCE)
	assert_float(StatMath.area_rainbow_chance(100.0, 50.0)).is_equal(StatMath.MAX_RAINBOW_CHANCE)
