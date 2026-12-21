extends GdUnitTestSuite
## P5-5 regression tests for the bugs found in the bug bash (see docs/PLAN.md, P5-5 notes).

const ARENA_SCENE := preload("res://scenes/arena/arena.tscn")
const SKILL_TREE_SCENE := preload("res://scenes/skill_tree/skill_tree.tscn")
const TEST_ROOT := "user://test_bug_bash"

var _dir: String = ""
var _save_path: String = ""


func before() -> void:
	var run_id: String = "%d_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec(), randi()]
	_dir = TEST_ROOT.path_join("run_" + run_id)
	DirAccess.make_dir_recursive_absolute(_dir)
	_save_path = _dir.path_join("save.json")


func after() -> void:
	SaveManager.delete_save(_save_path)
	for file: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(file))
	DirAccess.remove_absolute(_dir)
	DirAccess.remove_absolute(TEST_ROOT)


func before_test() -> void:
	GameState.new_game()


func after_test() -> void:
	SaveManager.delete_save(_save_path)
	GameState.new_game()


## A small valid save state; each test changes one thing in it.
func _state() -> Dictionary:
	return {
		"creatures": {
			"mossling": {"level": 3, "xp": 1.5, "rainbow": false},
			"fernfox": {"level": 1, "xp": 0.0, "rainbow": true},
		},
		"team": ["mossling", "fernfox"],
		"team_slots": 2,
		"materials": {"leaf_fiber": 12},
		"skills": {"forest_might": 1},
		"unlocked_areas": ["forest"],
		"current_area": "forest",
		"completed": false,
	}


# --- Bug 1: a save could leave the arena without a board or a team ----------------

func test_current_area_that_is_not_unlocked_falls_back_to_the_starter() -> void:
	var state := _state()
	state.current_area = "volcano"
	GameState.from_dict(state)
	assert_str(String(GameState.current_area)).is_equal(String(GameState.STARTER_AREA))


func test_unknown_current_area_falls_back_to_the_starter() -> void:
	var state := _state()
	state.unlocked_areas = ["forest", "atlantis"]
	state.current_area = "atlantis"
	GameState.from_dict(state)
	assert_str(String(GameState.current_area)).is_equal(String(GameState.STARTER_AREA))
	assert_array(GameState.unlocked_areas).not_contains([&"atlantis"])


func test_starter_area_is_always_unlocked() -> void:
	var state := _state()
	state.unlocked_areas = []
	state.erase("current_area")
	GameState.from_dict(state)
	assert_array(GameState.unlocked_areas).contains([GameState.STARTER_AREA])
	assert_str(String(GameState.current_area)).is_equal(String(GameState.STARTER_AREA))


func test_owned_unlock_node_unlocks_its_area() -> void:
	var lagoon := Content.area(&"lagoon")
	var state := _state()
	state.skills[String(lagoon.unlock_skill_id)] = 1
	state.current_area = "lagoon"
	GameState.from_dict(state)
	assert_bool(GameState.unlocked_areas.has(&"lagoon")).is_true()
	assert_str(String(GameState.current_area)).is_equal("lagoon")


func test_known_areas_and_their_order_are_kept() -> void:
	var state := _state()
	state.skills["lagoon_passage"] = 1
	state.unlocked_areas = ["forest", "lagoon"]
	state.current_area = "lagoon"
	GameState.from_dict(state)
	assert_array(GameState.unlocked_areas).is_equal([&"forest", &"lagoon"])
	assert_str(String(GameState.current_area)).is_equal("lagoon")


func test_unknown_creatures_are_dropped_from_collection_and_team() -> void:
	var state := _state()
	state.creatures["gonecreature"] = {"level": 4, "xp": 0.0, "rainbow": false}
	state.team = ["gonecreature", "fernfox"]
	GameState.from_dict(state)
	assert_bool(GameState.creatures.has(&"gonecreature")).is_false()
	assert_array(GameState.team).is_equal([&"", &"fernfox"])


func test_team_never_loads_empty() -> void:
	var state := _state()
	state.creatures = {"gonecreature": {"level": 4, "xp": 0.0, "rainbow": false}}
	state.team = ["gonecreature"]
	state.team_slots = 1
	GameState.from_dict(state)
	assert_array(GameState.team_members()).is_equal([GameState.STARTER_CREATURE])
	assert_bool(GameState.is_unlocked(GameState.STARTER_CREATURE)).is_true()


func test_team_drops_locked_and_repeated_members_and_clamps_slots() -> void:
	var state := _state()
	state.team = ["mossling", "mossling", "thornback"]
	state.team_slots = 9
	GameState.from_dict(state)
	assert_int(GameState.team_slots).is_equal(GameState.MAX_TEAM_SLOTS)
	assert_int(GameState.team.size()).is_equal(GameState.MAX_TEAM_SLOTS)
	assert_array(GameState.team_members()).is_equal([&"mossling"])


func test_levels_and_xp_are_kept_in_range() -> void:
	var state := _state()
	state.creatures.mossling = {"level": 250, "xp": -3.0, "rainbow": false}
	GameState.from_dict(state)
	assert_int(GameState.level_of(&"mossling")).is_equal(StatMath.MAX_LEVEL)
	assert_float(GameState.creatures[&"mossling"].xp).is_equal(0.0)


func test_arena_has_a_board_and_team_after_loading_a_bad_area() -> void:
	GameState.unlock_area(&"lagoon")
	GameState.travel_to(&"lagoon")
	var arena: Arena = auto_free(ARENA_SCENE.instantiate())
	add_child(arena)
	var state := _state()
	state.current_area = "atlantis"
	GameState.from_dict(state)
	EventBus.game_loaded.emit()
	await await_idle_frame()
	assert_str(String(arena.area_id)).is_equal(String(GameState.STARTER_AREA))
	assert_int(arena.tile_cells().size()).is_greater(0)
	assert_int(arena.team.units().size()).is_equal(GameState.team_members().size())
	arena.spawner.active = false
	assert_object(arena.spawner.spawn()).is_not_null()


# --- Bug 2: the skill tree's material grid was drawn straight over the nodes --------

func test_skill_tree_material_grid_has_a_panel() -> void:
	var screen: SkillTree = auto_free(SKILL_TREE_SCENE.instantiate())
	add_child(screen)
	# Nothing collected: no grid, no empty panel.
	assert_bool(screen._grid_panel.visible).is_false()
	GameState.add_material(&"leaf_fiber", 3)
	await await_idle_frame()
	assert_bool(screen._grid_panel.visible).is_true()
	assert_object(screen._grid.get_parent()).is_same(screen._grid_panel)
	var style := screen._grid_panel.get_theme_stylebox("panel") as StyleBoxFlat
	assert_object(style).is_not_null()
	assert_float(style.bg_color.a).is_greater(0.0)
	# The panel covers the whole grid.
	var panel_rect: Rect2 = screen._grid_panel.get_global_rect()
	var grid_rect: Rect2 = screen._grid.get_global_rect()
	assert_bool(panel_rect.encloses(grid_rect)).is_true()
