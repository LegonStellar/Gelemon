extends GdUnitTestSuite
## P5-5 bug bash: a scripted playthrough of all 6 areas through the real screens (Main, the
## arena with its spawner, team and HUD, the skill tree, the team screen, the area bar, the
## ending screen and save / load). Each area: defeat every one of its creatures through the
## arena's defeat flow, buy its whole skill tree arm (the next area's unlock node included)
## by clicking the nodes, put new creatures on the team, travel on with the area bar, and let
## the arena run for a moment. The rift then turns every creature rainbow and its arm is
## bought, which reaches 100 % and shows the ending. Materials are topped up so the run takes
## seconds; what is checked is that every screen and system works in every area.

const MAIN_SCENE := preload("res://scenes/main/main.tscn")
const TEST_ROOT := "user://test_playthrough"
## Frames the arena runs in each area (spawner, team units and projectiles live).
const LIVE_FRAMES := 30

var _dir: String = ""
var _main: Main


func before() -> void:
	var run_id: String = "%d_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec(), randi()]
	_dir = TEST_ROOT.path_join("run_" + run_id)
	DirAccess.make_dir_recursive_absolute(_dir)


func after() -> void:
	for file: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(file))
	DirAccess.remove_absolute(_dir)
	DirAccess.remove_absolute(TEST_ROOT)


func before_test() -> void:
	GameState.new_game()
	_main = auto_free(MAIN_SCENE.instantiate())
	_main.save_path = _dir.path_join("save.json")
	_main.settings_path = _dir.path_join("settings.cfg")
	add_child(_main)


func after_test() -> void:
	SaveManager.session_active = false
	SaveManager.delete_save(_main.save_path)
	for file: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(file))
	GameState.new_game()


# --- Helpers ---------------------------------------------------------------

## Defeats one enemy of `def` through the arena's real defeat flow (spawner, GameState, drops).
func _defeat(def: CreatureDef, rainbow: bool) -> void:
	var spawner := _main.arena.spawner
	var cell_opt := spawner.pick_free_cell(_main.arena, def)
	assert_array(cell_opt).is_not_empty()
	var enemy := spawner.add_enemy(def, rainbow, cell_opt[0])
	assert_float(enemy.max_hp).is_greater(0.0)
	enemy.take_hit(enemy.max_hp)
	assert_bool(enemy.is_alive()).is_false()


## Lets the defeat pops and material drops finish.
func _settle() -> void:
	await await_millis(int((MaterialDrop.total_time() + 0.6) * 1000.0))


## Every skill node of an arm, bought rank by rank by clicking it in the skill tree. The
## cost is topped up first. Returns how many ranks were bought.
func _buy_arm(area_id: StringName) -> int:
	var bought := 0
	var progress := true
	while progress:
		progress = false
		for id: StringName in Content.skills:
			var def: SkillNodeDef = Content.skills[id]
			if Content.arm_of(def) != area_id or GameState.skill_rank(id) >= def.max_rank:
				continue
			var prereqs_met := true
			for pre in def.prerequisites:
				prereqs_met = prereqs_met and GameState.skill_rank(pre) >= 1
			if not prereqs_met:
				continue
			var short := def.cost_at(GameState.skill_rank(id)) - GameState.material_count(def.cost_material)
			if short > 0:
				GameState.add_material(def.cost_material, short)
			var rank := GameState.skill_rank(id)
			_main.skill_tree._on_node_clicked(id)
			assert_int(GameState.skill_rank(id)).override_failure_message("could not buy %s" % id).is_equal(rank + 1)
			bought += 1
			progress = true
	return bought


## Puts `creature_id` on the team with the team screen: into an empty slot if there is one,
## else nothing. Returns true if it went on the team.
func _add_to_team(team: TeamScreen, creature_id: StringName) -> bool:
	if GameState.is_on_team(creature_id):
		return true
	var slot := GameState.team.find(&"")
	if slot < 0:
		return false
	return team.place_in_slot(creature_id, -1, slot)


func _check_arena(area_id: StringName) -> void:
	var arena := _main.arena
	assert_object(arena).is_not_null()
	assert_str(String(arena.area_id)).is_equal(String(area_id))
	assert_str(String(GameState.current_area)).is_equal(String(area_id))
	assert_int(arena.tile_cells().size()).is_greater(0)
	# One unit per team member, every one of them on the board.
	assert_int(arena.team.units().size()).is_equal(GameState.team_members().size())
	# Counters match GameState once drops have landed.
	for material_id in arena.hud.counter_materials(area_id):
		assert_int(arena.hud.counter_value(material_id)) \
				.override_failure_message("counter %s" % material_id) \
				.is_equal(GameState.material_count(material_id))


## Runs the arena for a few frames with the spawner on and the team firing.
func _run_live() -> void:
	_main.arena.spawner.active = true
	await await_idle_frame()
	for i in LIVE_FRAMES:
		_main.arena.spawner.spawn()
		await get_tree().physics_frame
	# Nothing spawned past the cap, and every enemy is of this area's pool.
	var pool := Content.spawn_pool(GameState.current_area)
	assert_int(_main.arena.spawner.enemies().size()).is_less_equal(Stats.spawn_limit())
	for enemy in _main.arena.spawner.enemies():
		assert_bool(pool.has(enemy.creature)).is_true()
	_main.arena.spawner.active = false


# --- The playthrough ----------------------------------------------------------

func test_full_playthrough_of_every_area() -> void:
	var areas := Content.areas_in_order()
	assert_int(areas.size()).is_equal(6)
	for i in areas.size():
		var area := areas[i]
		_check_arena(area.id)
		_main.arena.spawner.active = false
		# Defeat every creature that lives here (the rift: every creature, all rainbow).
		var defs: Array[CreatureDef] = Content.spawn_pool(area.id)
		for def in defs:
			_defeat(def, area.is_special)
		await _settle()
		_check_arena(area.id)
		for def in defs:
			assert_bool(GameState.is_unlocked(def.id)).is_true()
		await _run_live()

		# Skill tree: buy the whole arm, plus the next area's unlock node.
		_main.open_skill_tree()
		await await_idle_frame()
		assert_int(_main.current_screen()).is_equal(Main.Screen.SKILL_TREE)
		assert_int(_buy_arm(area.id)).is_greater(0)
		if i + 1 < areas.size():
			var next_unlock := areas[i + 1].unlock_skill_id
			var unlock_def := Content.skill(next_unlock)
			GameState.add_material(unlock_def.cost_material,
					maxi(unlock_def.cost_at(0) - GameState.material_count(unlock_def.cost_material), 0))
			_main.skill_tree._on_node_clicked(next_unlock)
			assert_bool(GameState.unlocked_areas.has(areas[i + 1].id)).is_true()

		# Team screen: fill the free slots with this area's creatures.
		_main.skill_tree.team_requested.emit()
		await await_idle_frame()
		assert_int(_main.current_screen()).is_equal(Main.Screen.TEAM)
		var team := _main.overlay as TeamScreen
		for def in defs:
			_add_to_team(team, def.id)
		team.close_requested.emit()
		await await_idle_frame()
		_main.skill_tree.close_requested.emit()
		await await_idle_frame()
		assert_int(_main.current_screen()).is_equal(Main.Screen.ARENA)
		_check_arena(area.id)

		# Travel on with the area bar.
		if i + 1 < areas.size():
			var next := areas[i + 1]
			_main.arena.hud._area_bar.button_for(next.id).pressed.emit()
			await await_idle_frame()
			assert_str(String(_main.arena.area_id)).is_equal(String(next.id))

	# The rift arm finished the game: 100 % and the ending screen.
	assert_int(GameState.team_slots).is_equal(GameState.MAX_TEAM_SLOTS)
	assert_float(GameState.completion()).is_equal(1.0)
	assert_bool(GameState.completed).is_true()
	await await_idle_frame()
	assert_object(_main.ending).is_not_null()
	_main.ending.keep_playing_button().pressed.emit()
	await await_idle_frame()
	assert_object(_main.ending).is_null()
	assert_int(_main.arena.process_mode).is_equal(Node.PROCESS_MODE_INHERIT)
	await _run_live()

	# Save, return to the menu, and load it again: everything comes back.
	var saved := GameState.to_dict()
	assert_bool(_main.save_and_return_to_menu()).is_true()
	assert_bool(SaveManager.session_active).is_false()
	GameState.new_game()
	assert_bool(SaveManager.load_game(_main.save_path)).is_true()
	var loaded := GameState.to_dict()
	# JSON keeps about 15 digits, so XP is compared with a tolerance and everything else exactly.
	for id: StringName in saved.creatures:
		var a: Dictionary = saved.creatures[id]
		var b: Dictionary = loaded.creatures[id]
		assert_int(b.level).is_equal(a.level)
		assert_bool(b.rainbow).is_equal(a.rainbow)
		assert_float(b.xp).is_equal_approx(a.xp, 0.000001)
	saved.erase("creatures")
	loaded.erase("creatures")
	assert_dict(loaded).is_equal(saved)
