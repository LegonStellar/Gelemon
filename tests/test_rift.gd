extends GdUnitTestSuite
## P4-6: the special area (rift): every creature spawns, drops are the home area's material,
## endgame boosts for XP, rainbow chance and yield, the completion bar and the ending screen.

const ARENA_SCENE := preload("res://scenes/arena/arena.tscn")
const MAIN_SCENE := preload("res://scenes/main/main.tscn")
const RIFT := &"rift"
const TEST_ROOT := "user://test_rift"

var _dir: String = ""


func before() -> void:
	var run_id: String = "%d_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec(), randi()]
	_dir = TEST_ROOT.path_join("rift_" + run_id)
	DirAccess.make_dir_recursive_absolute(_dir)


func after() -> void:
	for file: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(file))
	DirAccess.remove_absolute(_dir)
	DirAccess.remove_absolute(TEST_ROOT)


func before_test() -> void:
	GameState.new_game()


func after_test() -> void:
	SaveManager.session_active = false
	for id: StringName in TEST_SKILLS:
		Content.skills.erase(id)


const TEST_SKILLS: Array[StringName] = [&"t_rift_xp", &"t_forest_xp", &"t_rift_yield", &"t_forest_yield"]


func _grant(id: StringName, kind: SkillEffect.Kind, per_rank: float, area_id: StringName) -> void:
	var effect := SkillEffect.new()
	effect.kind = kind
	effect.value_per_rank = per_rank
	effect.scope = SkillEffect.Scope.AREA
	effect.scope_id = area_id
	var def := SkillNodeDef.new()
	def.id = id
	def.effects = [effect]
	Content.skills[id] = def
	GameState.skills[id] = 1


## Loads a save whose current area is `area_id`, the way SaveManager does (no area_changed).
func _load_save_in(area_id: StringName) -> void:
	var data := GameState.to_dict()
	data.unlocked_areas = ["forest", "rift"]
	data.current_area = String(area_id)
	GameState.from_dict(data)
	EventBus.game_loaded.emit()


func _special_area() -> AreaDef:
	for area in Content.areas_in_order():
		if area.is_special:
			return area
	return null


func _go_to_rift() -> void:
	GameState.unlock_area(RIFT)
	assert_bool(GameState.travel_to(RIFT)).is_true()


func _arena() -> Arena:
	var arena: Arena = auto_free(ARENA_SCENE.instantiate())
	add_child(arena)
	arena.spawner.active = false
	arena.spawner.rng.seed = 11
	arena.team.follow_cursor = false
	return arena


## Unlocks and rainbows every creature and maxes every skill, without signals.
func _complete_everything_but(creature_id: StringName) -> void:
	for id: StringName in Content.creatures:
		if id != creature_id:
			GameState.creatures[id] = {"level": 1, "xp": 0.0, "rainbow": true}
	for id: StringName in Content.skills:
		GameState.skills[id] = Content.skills[id].max_rank


# --- Data and spawning ----------------------------------------------------------

func test_rift_is_the_one_special_area_and_lists_no_creatures_and_only_the_rift_drop() -> void:
	var rift := _special_area()
	assert_object(rift).is_not_null()
	assert_str(String(rift.id)).is_equal(String(RIFT))
	assert_int(rift.creature_ids.size()).is_equal(0)
	# P4-11: its only material is the rift drop (test_rift_drop.gd).
	assert_array(rift.material_ids).contains_exactly([Content.rift_drop_id(RIFT)])


func test_rift_spawn_pool_is_all_35_creatures() -> void:
	var pool := Content.spawn_pool(RIFT)
	assert_int(Content.creatures.size()).is_equal(35)
	assert_int(pool.size()).is_equal(Content.creatures.size())
	var ids := {}
	for def in pool:
		ids[def.id] = true
	assert_int(ids.size()).is_equal(35)


func test_spawner_in_the_rift_picks_creatures_from_every_area() -> void:
	_go_to_rift()
	var arena := _arena()
	var seen := {}
	for i in 5000:
		seen[arena.spawner.pick_creature(RIFT).id] = true
	assert_int(seen.size()).is_equal(Content.creatures.size())


func test_rift_enemy_drops_its_home_area_material_at_its_tier() -> void:
	_go_to_rift()
	var rift := _special_area()
	for area in Content.areas_in_order():
		if area.is_special:
			continue
		for creature_id in area.creature_ids:
			var def := Content.creature(creature_id)
			var expected: StringName = area.material_ids[def.tier]
			var before := GameState.materials.duplicate()
			GameState.on_enemy_defeated(creature_id, false)
			for material_id: StringName in GameState.materials:
				var gained: int = GameState.material_count(material_id) - int(before.get(material_id, 0))
				if material_id == expected:
					assert_int(gained).override_failure_message("%s in the rift should drop %s" % [creature_id, expected]) \
							.is_between(floori(rift.yield_boost), ceili(rift.yield_boost))
				elif material_id == Content.rift_drop_id(RIFT):
					# P4-11: the rift drop may fall alongside (test_rift_drop.gd).
					assert_int(gained).is_between(0, StatMath.RIFT_DROP_AMOUNT)
				else:
					assert_int(gained).override_failure_message("%s dropped %s" % [creature_id, material_id]).is_equal(0)


# --- Endgame boosts ------------------------------------------------------------------

func test_only_the_special_area_has_endgame_boosts() -> void:
	for area in Content.areas_in_order():
		if area.is_special:
			assert_float(area.xp_boost).is_greater(1.0)
			assert_float(area.rainbow_boost).is_greater(1.0)
			assert_float(area.yield_boost).is_greater(1.0)
		else:
			assert_float(area.xp_boost).is_equal(1.0)
			assert_float(area.rainbow_boost).is_equal(1.0)
			assert_float(area.yield_boost).is_equal(1.0)


func test_rift_boosts_xp_per_defeat() -> void:
	var rift := _special_area()
	var def := Content.creature(&"mossling")
	var base := Stats.xp_for_defeat(def, &"forest")
	assert_float(base).is_equal(StatMath.xp_for_defeat(def.tier))
	assert_float(Stats.xp_for_defeat(def, RIFT)).is_equal_approx(base * rift.xp_boost, 0.0001)
	# And GameState pays the boosted XP when the enemy is defeated in the rift.
	_go_to_rift()
	var entry := {"level": 1, "xp": 0.0}
	GameState.apply_xp(entry, base * rift.xp_boost)
	GameState.on_enemy_defeated(&"mossling", false)
	assert_int(GameState.level_of(&"mossling")).is_equal(entry.level)
	assert_float(GameState.creatures[&"mossling"].xp).is_equal_approx(entry.xp, 0.0001)


func test_rift_boosts_rainbow_chance_of_its_spawns() -> void:
	var rift := _special_area()
	var def := Content.creature(&"mossling")
	assert_float(Stats.rainbow_chance(def, &"forest")).is_equal_approx(StatMath.rainbow_chance(1.0), 0.000001)
	assert_float(Stats.rainbow_chance(def, RIFT)).is_equal_approx(StatMath.rainbow_chance(rift.rainbow_boost), 0.000001)
	# The boost is real, but 1 in 100 is a hard cap there too (P4-14).
	assert_float(Stats.rainbow_chance(def, RIFT)).is_greater(Stats.rainbow_chance(def, &"forest"))
	assert_float(Stats.rainbow_chance(def, RIFT)).is_less_equal(StatMath.MAX_RAINBOW_CHANCE)
	# No area (start screen wall, gallery): no area boost.
	assert_float(Stats.rainbow_chance(def)).is_equal_approx(StatMath.rainbow_chance(1.0), 0.000001)


func test_rift_boosts_material_yield() -> void:
	var rift := _special_area()
	var def := Content.creature(&"mossling")
	assert_int(Stats.roll_material_amount(def, &"forest")).is_equal(1)
	for i in 20:
		assert_int(Stats.roll_material_amount(def, RIFT)).is_between(floori(rift.yield_boost), ceili(rift.yield_boost))


func test_area_scoped_xp_rate_checks_the_area_fought_in() -> void:
	var rift := _special_area()
	var def := Content.creature(&"mossling")
	var base := StatMath.xp_for_defeat(def.tier)
	_grant(&"t_rift_xp", SkillEffect.Kind.XP_RATE, 1.0, RIFT)
	# A rift-scoped XP node applies to a forest creature defeated in the rift...
	assert_float(Stats.xp_for_defeat(def, RIFT)).is_equal_approx(base * 2.0 * rift.xp_boost, 0.0001)
	# ...but not to the same creature defeated in the forest.
	assert_float(Stats.xp_for_defeat(def, &"forest")).is_equal_approx(base, 0.0001)
	Content.skills.erase(&"t_rift_xp")
	GameState.skills.erase(&"t_rift_xp")
	_grant(&"t_forest_xp", SkillEffect.Kind.XP_RATE, 1.0, &"forest")
	# A forest-scoped one does not apply in the rift, only in the forest.
	assert_float(Stats.xp_for_defeat(def, RIFT)).is_equal_approx(base * rift.xp_boost, 0.0001)
	assert_float(Stats.xp_for_defeat(def, &"forest")).is_equal_approx(base * 2.0, 0.0001)
	# No area given: the creature's home area is matched, as before.
	assert_float(Stats.xp_for_defeat(def)).is_equal_approx(base * 2.0, 0.0001)


func test_area_scoped_material_yield_checks_the_area_fought_in() -> void:
	var rift := _special_area()
	var def := Content.creature(&"mossling")
	_grant(&"t_rift_yield", SkillEffect.Kind.MATERIAL_YIELD, 1.0, RIFT)
	var boosted := 2.0 * rift.yield_boost
	for i in 10:
		assert_int(Stats.roll_material_amount(def, RIFT)).is_between(floori(boosted), ceili(boosted))
		assert_int(Stats.roll_material_amount(def, &"forest")).is_equal(1)
	Content.skills.erase(&"t_rift_yield")
	GameState.skills.erase(&"t_rift_yield")
	_grant(&"t_forest_yield", SkillEffect.Kind.MATERIAL_YIELD, 1.0, &"forest")
	for i in 10:
		assert_int(Stats.roll_material_amount(def, RIFT)).is_between(floori(rift.yield_boost), ceili(rift.yield_boost))
		assert_int(Stats.roll_material_amount(def, &"forest")).is_equal(2)
	assert_int(Stats.roll_material_amount(def)).is_equal(2)


func test_rift_defeat_pays_rift_scoped_xp_to_a_forest_creature() -> void:
	var rift := _special_area()
	_grant(&"t_rift_xp", SkillEffect.Kind.XP_RATE, 1.0, RIFT)
	_go_to_rift()
	var entry := {"level": 1, "xp": 0.0}
	GameState.apply_xp(entry, StatMath.xp_for_defeat(Content.creature(&"mossling").tier) * 2.0 * rift.xp_boost)
	GameState.on_enemy_defeated(&"mossling", false)
	assert_int(GameState.level_of(&"mossling")).is_equal(entry.level)
	assert_float(GameState.creatures[&"mossling"].xp).is_equal_approx(entry.xp, 0.0001)


# --- HUD: completion bar and counters -------------------------------------------------

func test_completion_bar_follows_a_loaded_save_into_the_rift() -> void:
	var arena := _arena()
	assert_bool(arena.hud.completion_bar().visible).is_false()
	_load_save_in(RIFT)
	assert_bool(arena.hud.completion_bar().visible).is_true()


func test_completion_bar_hides_when_a_loaded_save_is_outside_the_rift() -> void:
	_go_to_rift()
	var arena := _arena()
	assert_bool(arena.hud.completion_bar().visible).is_true()
	_load_save_in(&"forest")
	assert_bool(arena.hud.completion_bar().visible).is_false()


func test_completion_bar_shows_only_in_the_rift() -> void:
	var arena := _arena()
	assert_bool(arena.hud.completion_bar().visible).is_false()
	_go_to_rift()
	assert_bool(arena.hud.completion_bar().visible).is_true()
	GameState.travel_to(&"forest")
	assert_bool(arena.hud.completion_bar().visible).is_false()


func test_completion_bar_follows_progress() -> void:
	_go_to_rift()
	var arena := _arena()
	var bar := arena.hud.completion_bar()
	assert_float(bar.value).is_equal_approx(GameState.completion(), 0.000001)
	var before := bar.value
	GameState.unlock_creature(&"sproutkin")
	assert_float(bar.value).is_greater(before)
	assert_float(bar.value).is_equal_approx(GameState.completion(), 0.000001)
	before = bar.value
	GameState.make_rainbow(&"sproutkin")
	assert_float(bar.value).is_greater(before)
	assert_bool(bar.is_done()).is_false()
	assert_str(bar.label_text()).starts_with("Completion ")


func test_completion_bar_says_100_only_when_done() -> void:
	_go_to_rift()
	var arena := _arena()
	var bar := arena.hud.completion_bar()
	bar.value = 0.9999
	assert_str(bar.label_text()).is_equal("Completion 99.9 %")
	_complete_everything_but(&"")
	bar.refresh()
	assert_bool(bar.is_done()).is_true()
	assert_str(bar.label_text()).is_equal("Completion 100.0 %")


func test_rift_counters_list_collected_materials_in_area_order() -> void:
	GameState.add_material(&"heartwood", 3)
	GameState.add_material(&"leaf_fiber", 5)
	_go_to_rift()
	var arena := _arena()
	var expected: Array[StringName] = [&"leaf_fiber", &"heartwood"]
	assert_array(arena.hud.counter_materials(RIFT)).is_equal(expected)
	assert_int(arena.hud.counter_value(&"leaf_fiber")).is_equal(5)
	assert_int(arena.hud.counter_value(&"heartwood")).is_equal(3)
	# A main area still shows its own 3 materials.
	assert_array(arena.hud.counter_materials(&"forest")).is_equal(Content.area(&"forest").material_ids)


func test_rift_counter_appears_when_a_new_material_drops() -> void:
	GameState.add_material(&"leaf_fiber", 5)
	_go_to_rift()
	var arena := _arena()
	var lagoon := Content.area(&"lagoon")
	var material_id: StringName = lagoon.material_ids[0]
	assert_bool(arena.hud.displayed.has(material_id)).is_false()
	GameState.add_material(material_id, 2)
	# The counter exists before the drop lands, without the drop's amount.
	assert_bool(arena.hud.displayed.has(material_id)).is_true()
	assert_int(arena.hud.counter_value(material_id)).is_equal(0)
	EventBus.material_collected.emit(material_id, 2)
	assert_int(arena.hud.counter_value(material_id)).is_equal(2)
	# The drop flies to the new counter, not to the screen corner.
	var corner := Vector2(arena.get_viewport().get_visible_rect().size.x - ArenaHud.MARGIN, ArenaHud.MARGIN)
	assert_bool(arena.hud.counter_screen_position(material_id) == corner).is_false()


# --- Completion and the ending screen ------------------------------------------------

func test_game_completed_fires_once_at_100_percent() -> void:
	var fired := [0]
	var listener := func() -> void: fired[0] += 1
	EventBus.game_completed.connect(listener)
	_complete_everything_but(&"mossling")
	GameState.creatures[&"mossling"].rainbow = false
	assert_float(GameState.completion()).is_less(1.0)
	GameState.on_enemy_defeated(&"mossling", true)
	assert_float(GameState.completion()).is_equal(1.0)
	assert_bool(GameState.completed).is_true()
	GameState.on_enemy_defeated(&"mossling", true)
	EventBus.game_completed.disconnect(listener)
	assert_int(fired[0]).is_equal(1)


func _main() -> Main:
	var main: Main = auto_free(MAIN_SCENE.instantiate())
	main.save_path = _dir.path_join("save.json")
	main.settings_path = _dir.path_join("settings.cfg")
	add_child(main)
	return main


func test_reaching_100_percent_shows_the_ending_and_pauses_the_arena() -> void:
	var main := _main()
	assert_object(main.ending).is_null()
	_complete_everything_but(&"mossling")
	GameState.creatures[&"mossling"].rainbow = false
	GameState.on_enemy_defeated(&"mossling", true)
	await await_idle_frame()
	assert_object(main.ending).is_not_null()
	assert_bool(main.ending.is_inside_tree()).is_true()
	assert_int(main.arena.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	assert_int(main.ending.creature_views().size()).is_equal(35)
	for view in main.ending.creature_views():
		assert_bool(view.rainbow).is_true()


func test_keep_playing_closes_the_ending_and_resumes_the_arena() -> void:
	var main := _main()
	EventBus.game_completed.emit()
	await await_idle_frame()
	main.ending.keep_playing_button().pressed.emit()
	await await_idle_frame()
	assert_object(main.ending).is_null()
	assert_int(main.arena.process_mode).is_equal(Node.PROCESS_MODE_INHERIT)
	assert_int(main.current_screen()).is_equal(Main.Screen.ARENA)


func test_esc_closes_the_ending() -> void:
	var main := _main()
	EventBus.game_completed.emit()
	await await_idle_frame()
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	main.ending._unhandled_input(esc)
	await await_idle_frame()
	assert_object(main.ending).is_null()


func test_ending_shows_over_the_skill_tree_too() -> void:
	var main := _main()
	main.open_skill_tree()
	await await_idle_frame()
	EventBus.game_completed.emit()
	await await_idle_frame()
	assert_object(main.ending).is_not_null()
	assert_int(main.current_screen()).is_equal(Main.Screen.SKILL_TREE)
	main.close_ending()
	assert_object(main.ending).is_null()
	assert_object(main.skill_tree).is_not_null()
