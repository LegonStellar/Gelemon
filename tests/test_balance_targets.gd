extends GdUnitTestSuite
## P4-7: the tuned balance numbers that matter (docs/DESIGN.md, Balance targets). The full
## pacing is checked with the simulator (balance-check skill); these lock in what the tuning
## relies on, so a later change that breaks a target shows up here.

## Long enough for the lagoon to open in every tested seed (it opens at about 30 to 37 minutes).
const LAGOON_RUN_MINUTES := 50.0
const SEEDS: Array[int] = [1, 2, 3]
## Enemies on the board that endgame team choice assumes: the simulator's late-game average.
const ENDGAME_FIELD := 2.0


func before_test() -> void:
	GameState.new_game()


func after_test() -> void:
	Content.reload()
	GameState.new_game()


func test_area_step_is_five() -> void:
	assert_float(StatMath.AREA_DIFFICULTY_STEP).is_equal(5.0)
	assert_float(Content.area(&"rift").enemy_difficulty()).is_equal(3125.0)


func test_xp_per_defeat_is_low_so_the_forest_does_not_outgrow_the_lagoon() -> void:
	assert_array(StatMath.XP_PER_DEFEAT).is_equal([1.0, 2.0, 5.0])


## Right after the lagoon unlocks, its commons take 3 to 5 hits from the team's best attacker,
## its rare 10 to 20, and the forest's commons one hit (DESIGN.md, Balance targets).
func test_lagoon_opens_with_three_to_five_hits_for_its_commons() -> void:
	for seed_value in SEEDS:
		var sim := EconomySim.new()
		sim.seed_value = seed_value
		sim.run(LAGOON_RUN_MINUTES)
		var lagoon: Dictionary = {}
		for u in sim.area_unlocks:
			if u.area == "lagoon":
				lagoon = u
		assert_bool(lagoon.is_empty()).override_failure_message("seed %d: lagoon never opened" % seed_value).is_false()
		assert_float(lagoon.common_hits).override_failure_message("seed %d common hits" % seed_value).is_between(3.0, 5.0)
		assert_float(lagoon.rare_hits).override_failure_message("seed %d rare hits" % seed_value).is_between(10.0, 20.0)
		assert_float(lagoon.previous_common_hits).is_equal(1.0)


## Every area after the first costs more to open than the one before, in the previous area's
## rare material (P4-7 tuned the amounts; P4-14 fixed the material).
func test_area_unlocks_get_pricier_in_area_order() -> void:
	var last := 0
	var areas := Content.areas_in_order()
	for i in range(1, areas.size()):
		var unlock := Content.skill(areas[i].unlock_skill_id)
		assert_str(String(unlock.cost_material)).is_equal(String(areas[i - 1].material_ids[CreatureDef.Tier.RARE]))
		assert_int(unlock.cost_at(0)).override_failure_message("%s" % unlock.id).is_greater(last)
		last = unlock.cost_at(0)


## Each main arm's area damage boosts grow with the area step, so a new area's creatures can
## keep up with its enemies (skill boosts add up, so later arms need bigger numbers).
func test_area_damage_boosts_grow_arm_by_arm() -> void:
	var last := 0.0
	for area in Content.areas_in_order():
		if area.is_special:
			continue
		var total := 0.0
		for def: SkillNodeDef in Content.skills.values():
			for effect in def.effects:
				if effect.kind == SkillEffect.Kind.STAT_MULT and effect.stat == &"damage" \
						and effect.scope == SkillEffect.Scope.AREA and effect.scope_id == area.id:
					total += effect.value_per_rank * def.max_rank
		assert_float(total).override_failure_message("%s area damage" % area.id).is_greater(last * 2.0)
		last = total


## With every node owned and every creature levelled and rainbow, the best team has 2 or 3
## BUFF creatures, not 4 (DESIGN.md, Balance targets).
func test_endgame_best_team_has_two_or_three_buffs() -> void:
	for id in Content.skills:
		GameState.skills[id] = Content.skill(id).max_rank
	while GameState.team_slots < GameState.MAX_TEAM_SLOTS:
		GameState.add_team_slot()
	for id in Content.creatures:
		GameState.unlock_creature(id)
		GameState.creatures[id].level = 60
		GameState.make_rainbow(id)
	var sim := EconomySim.new()
	sim.field_override = ENDGAME_FIELD
	var team := sim.best_team()
	assert_int(team.size()).is_equal(GameState.MAX_TEAM_SLOTS)
	assert_int(EconomySim.buff_count(team)).is_between(2, 3)


## The rift's rainbow boost stays below the cap (DESIGN.md: rainbow upgrades always matter there).
func test_rift_rainbow_boost_stays_below_two() -> void:
	var rift := Content.area(&"rift")
	assert_float(rift.rainbow_boost).is_greater(1.0)
	assert_float(rift.rainbow_boost).is_less(2.0)
