extends GdUnitTestSuite
## BUFF attack style (P2-8): support creatures that multiply the attacking team members' stats.
## No shipped creature is BUFF yet, so the suite adds its own to Content and removes them after.

const BUFF_A := &"test_buff_a"
const BUFF_B := &"test_buff_b"


class FakeEnemy extends Node2D:
	var hits: Array[float] = []

	func take_hit(damage: float) -> void:
		hits.append(damage)


func before_test() -> void:
	_add_buff_creature(BUFF_A, {&"damage": 1.2, &"attack_range": 1.1})
	_add_buff_creature(BUFF_B, {&"damage": 1.5})
	GameState.new_game()
	Stats.refresh_buffs()


func after_test() -> void:
	Content.creatures.erase(BUFF_A)
	Content.creatures.erase(BUFF_B)
	GameState.new_game()
	Stats.refresh_buffs()


func _add_buff_creature(id: StringName, buffs: Dictionary) -> void:
	var def := CreatureDef.new()
	def.id = id
	def.display_name = String(id)
	def.area_id = &"forest"
	def.attack_style = CreatureDef.AttackStyle.BUFF
	def.buffs.assign(buffs)
	def.recipe = CreatureRecipe.new()
	Content.creatures[id] = def


## Unlocks `id` and puts it in a new team slot.
func _join(id: StringName) -> void:
	GameState.unlock_creature(id)
	GameState.add_team_slot()
	GameState.set_team_slot(GameState.team_slots - 1, id)


## Mossling's stat without any BUFF on the team.
func _plain(stat: StringName) -> float:
	var def := Content.creature(&"mossling")
	var base: float = def.get(stat)
	return StatMath.team_stat(base, GameState.level_of(&"mossling"), GameState.is_rainbow(&"mossling"),
			Stats.multiplier(SkillEffect.Kind.STAT_MULT, def, stat))


## XP that takes a level-1 creature to `level`.
func _xp_to(level: int) -> float:
	var total := 0.0
	for l in range(1, level):
		total += StatMath.xp_to_next(l)
	return total


# --- StatMath ---

func test_buff_multiplier_grows_only_the_bonus() -> void:
	assert_float(StatMath.buff_multiplier(1.2, 1, false)).is_equal_approx(1.2, 0.0001)
	# DESIGN.md example: level 50 -> x1.298, rainbow -> x1.447.
	assert_float(StatMath.buff_multiplier(1.2, 50, false)).is_equal_approx(1.298, 0.0001)
	assert_float(StatMath.buff_multiplier(1.2, 50, true)).is_equal_approx(1.447, 0.0001)
	var at_cap := 1.0 + 0.2 * (1.0 + StatMath.BUFF_LEVEL_STEP * (StatMath.MAX_LEVEL - 1))
	assert_float(StatMath.buff_multiplier(1.2, 500, false)).is_equal_approx(at_cap, 0.0001)


func test_buff_multiplier_never_below_one() -> void:
	assert_float(StatMath.buff_multiplier(0.8, 50, true)).is_equal(1.0)
	assert_float(StatMath.buff_multiplier(1.0, 100, true)).is_equal(1.0)


func test_buff_level_step_is_smaller_than_level_step() -> void:
	assert_float(StatMath.BUFF_LEVEL_STEP).is_equal_approx(0.01, 0.00001)
	assert_bool(StatMath.BUFF_LEVEL_STEP < StatMath.LEVEL_STEP).is_true()


func test_team_stat_applies_buff_after_everything_else() -> void:
	assert_float(StatMath.team_stat(10.0, 1, true, 2.0, 1.2)).is_equal_approx(36.0, 0.0001)
	assert_float(StatMath.team_stat(10.0, 1, false)).is_equal(10.0)


# --- Stats ---

func test_no_buff_without_buff_creature_on_team() -> void:
	GameState.unlock_creature(BUFF_A)
	assert_float(Stats.team_buff_multiplier(&"damage")).is_equal(1.0)
	assert_float(Stats.team_stat(&"mossling", &"damage")).is_equal_approx(_plain(&"damage"), 0.0001)


func test_buff_on_team_boosts_listed_stats_only() -> void:
	_join(BUFF_A)
	assert_float(Stats.team_stat(&"mossling", &"damage")).is_equal_approx(_plain(&"damage") * 1.2, 0.0001)
	assert_float(Stats.team_stat(&"mossling", &"attack_range")) \
			.is_equal_approx(_plain(&"attack_range") * 1.1, 0.0001)
	assert_float(Stats.team_stat(&"mossling", &"fire_rate")).is_equal_approx(_plain(&"fire_rate"), 0.0001)
	assert_float(Stats.team_stat(&"mossling", &"move_speed")).is_equal_approx(_plain(&"move_speed"), 0.0001)


func test_buff_leaving_team_removes_boost() -> void:
	_join(BUFF_A)
	GameState.set_team_slot(1, &"")
	assert_float(Stats.team_stat(&"mossling", &"damage")).is_equal_approx(_plain(&"damage"), 0.0001)


func test_buff_does_not_boost_creatures_off_team_or_buff_creatures() -> void:
	_join(BUFF_A)
	_join(BUFF_B)
	GameState.unlock_creature(&"sproutkin")
	var def := Content.creature(&"sproutkin")
	assert_float(Stats.team_stat(&"sproutkin", &"damage")) \
			.is_equal_approx(StatMath.team_stat(def.damage, 1, false), 0.0001)
	var buff_def := Content.creature(BUFF_A)
	assert_float(Stats.team_stat(BUFF_A, &"damage")) \
			.is_equal_approx(StatMath.team_stat(buff_def.damage, 1, false), 0.0001)


func test_several_buffs_multiply() -> void:
	_join(BUFF_A)
	_join(BUFF_B)
	assert_float(Stats.team_buff_multiplier(&"damage")).is_equal_approx(1.2 * 1.5, 0.0001)
	assert_float(Stats.team_stat(&"mossling", &"damage")) \
			.is_equal_approx(_plain(&"damage") * 1.2 * 1.5, 0.0001)


func test_buff_grows_when_buff_creature_levels_up() -> void:
	_join(BUFF_A)
	GameState.add_xp(BUFF_A, _xp_to(50))
	assert_int(GameState.level_of(BUFF_A)).is_equal(50)
	assert_float(Stats.team_buff_multiplier(&"damage")).is_equal_approx(1.298, 0.0001)


func test_buff_grows_when_buff_creature_turns_rainbow() -> void:
	_join(BUFF_A)
	assert_float(Stats.team_buff_multiplier(&"damage")).is_equal_approx(1.2, 0.0001)
	GameState.make_rainbow(BUFF_A)
	assert_float(Stats.team_buff_multiplier(&"damage")).is_equal_approx(1.3, 0.0001)


func test_buff_survives_save_and_load() -> void:
	_join(BUFF_A)
	var data := GameState.to_dict()
	GameState.new_game()
	assert_float(Stats.team_buff_multiplier(&"damage")).is_equal(1.0)
	GameState.from_dict(data)
	assert_float(Stats.team_buff_multiplier(&"damage")).is_equal_approx(1.2, 0.0001)


# --- Team units ---

func test_buff_unit_never_targets_or_fires() -> void:
	_join(BUFF_A)
	var effects: Node2D = auto_free(Node2D.new())
	add_child(effects)
	var unit: TeamUnit = auto_free(TeamUnit.new())
	unit.setup(BUFF_A)
	unit.effects_parent = effects
	add_child(unit)
	unit.set_physics_process(false)
	var monitor := {"count": 0}
	unit.attacked.connect(func(_s: CreatureDef.AttackStyle) -> void: monitor.count += 1)
	var enemy: FakeEnemy = auto_free(FakeEnemy.new())
	add_child(enemy)
	enemy.add_to_group(Arena.ENEMY_GROUP)
	enemy.global_position = Vector2(10, 0)
	var list: Array[Node2D] = [enemy]
	for i in 10:
		assert_object(unit.tick(1.0, list)).is_null()
	unit.attack(enemy, list)
	assert_int(monitor.count).is_equal(0)
	assert_int(effects.get_child_count()).is_equal(0)
	assert_array(enemy.hits).is_empty()


func test_buff_unit_follows_goal() -> void:
	_join(BUFF_A)
	var unit: TeamUnit = auto_free(TeamUnit.new())
	unit.setup(BUFF_A)
	add_child(unit)
	unit.set_physics_process(false)
	unit.goal = Vector2(1000, 0)
	unit.walk(0.5)
	assert_float(unit.global_position.x).is_equal_approx(unit.move_speed * 0.5, 0.001)


func test_squad_refreshes_attackers_when_buff_changes() -> void:
	var squad: TeamSquad = auto_free(TeamSquad.new())
	squad.follow_cursor = false
	add_child(squad)
	var before := squad.unit_for(&"mossling").damage
	_join(BUFF_A)
	assert_object(squad.unit_for(BUFF_A)).is_not_null()
	assert_float(squad.unit_for(&"mossling").damage).is_equal_approx(before * 1.2, 0.0001)
	GameState.make_rainbow(BUFF_A)
	assert_float(squad.unit_for(&"mossling").damage).is_equal_approx(before * 1.3, 0.0001)
	GameState.add_xp(BUFF_A, _xp_to(50))
	assert_float(squad.unit_for(&"mossling").damage) \
			.is_equal_approx(before * StatMath.buff_multiplier(1.2, 50, true), 0.0001)
	GameState.set_team_slot(1, &"")
	assert_float(squad.unit_for(&"mossling").damage).is_equal_approx(before, 0.0001)


func test_buffs_are_saved_as_data_in_tres() -> void:
	# user:// is shared by every worktree of this project, so the name is unique per run.
	var path := "user://test_buff_def_%d_%d.tres" % [OS.get_process_id(), Time.get_ticks_usec()]
	assert_int(ResourceSaver.save(Content.creature(BUFF_A), path)).is_equal(OK)
	var loaded: CreatureDef = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	assert_int(loaded.attack_style).is_equal(CreatureDef.AttackStyle.BUFF)
	assert_bool(loaded.is_buff()).is_true()
	assert_float(loaded.buffs[&"damage"]).is_equal_approx(1.2, 0.0001)
	assert_float(loaded.buffs[&"attack_range"]).is_equal_approx(1.1, 0.0001)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_fernfox_is_the_area_1_buff_creature() -> void:
	var fox := Content.creature(&"fernfox")
	assert_bool(fox.is_buff()).is_true()
	assert_float(fox.buffs[&"fire_rate"]).is_equal_approx(1.15, 0.0001)
	assert_float(fox.buffs[&"move_speed"]).is_equal_approx(1.1, 0.0001)
	for stat in fox.buffs:
		assert_array(Stats.TEAM_STATS).contains([stat])


func test_each_main_area_has_one_buff_creature() -> void:
	# DESIGN.md, Creatures: every main area has exactly one BUFF creature; its other creatures attack.
	# The starter must deal damage at the start of a new game.
	assert_bool(Content.creature(GameState.STARTER_CREATURE).is_buff()).is_false()
	for area_id in Content.areas:
		var area: AreaDef = Content.areas[area_id]
		if area.is_special:
			continue
		var buff_count := 0
		for id in area.creature_ids:
			var def: CreatureDef = Content.creature(id)
			if def.is_buff():
				buff_count += 1
				assert_dict(def.buffs).override_failure_message(String(id)).is_not_empty()
			else:
				assert_dict(def.buffs).override_failure_message(String(id)).is_empty()
		assert_int(buff_count).override_failure_message(String(area_id)).is_equal(1)


func test_fernfox_on_team_speeds_up_mossling() -> void:
	_join(&"fernfox")
	assert_float(Stats.team_stat(&"mossling", &"fire_rate")).is_equal_approx(_plain(&"fire_rate") * 1.15, 0.0001)
	assert_float(Stats.team_stat(&"mossling", &"move_speed")).is_equal_approx(_plain(&"move_speed") * 1.1, 0.0001)
	assert_float(Stats.team_stat(&"mossling", &"damage")).is_equal_approx(_plain(&"damage"), 0.0001)


func test_team_stat_with_matches_team_stat_for_current_team() -> void:
	_join(BUFF_A)
	GameState.make_rainbow(BUFF_A)
	var members := GameState.team_members()
	for stat in Stats.TEAM_STATS:
		assert_float(Stats.team_stat_with(&"mossling", stat, members)) \
				.is_equal_approx(Stats.team_stat(&"mossling", stat), 0.0001)
	var alone: Array[StringName] = [&"mossling"]
	assert_float(Stats.team_stat_with(&"mossling", &"damage", alone)).is_equal_approx(_plain(&"damage"), 0.0001)
