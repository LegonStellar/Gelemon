extends GdUnitTestSuite


var _canvas: SkillTreeCanvas


func before_test() -> void:
	GameState.new_game()
	_canvas = auto_free(SkillTreeCanvas.new())
	_canvas.size = Vector2(800, 600)
	add_child(_canvas)
	_canvas.origin = Vector2(400, 300)


func test_node_hit_test() -> void:
	var def := Content.skill(&"second_slot")
	var pos := _canvas.node_screen_pos(def)
	assert_str(String(_canvas.node_at(pos))).is_equal("second_slot")
	assert_str(String(_canvas.node_at(Vector2(-500, -500)))).is_empty()


func test_zoom_keeps_anchor_fixed_and_clamps() -> void:
	var anchor := Vector2(500, 250)
	var tree_point := (anchor - _canvas.origin) / _canvas.zoom
	_canvas.zoom_at(anchor, 1.5)
	assert_float(_canvas.zoom).is_equal(1.5)
	var after := (anchor - _canvas.origin) / _canvas.zoom
	assert_float(after.distance_to(tree_point)).is_less(0.001)
	_canvas.zoom_at(anchor, 1000.0)
	assert_float(_canvas.zoom).is_equal(SkillTreeCanvas.ZOOM_MAX)
	_canvas.zoom_at(anchor, 0.0001)
	assert_float(_canvas.zoom).is_equal(SkillTreeCanvas.ZOOM_MIN)


func test_node_states() -> void:
	var might := Content.skill(&"forest_might")
	var study := Content.skill(&"quick_study")
	assert_int(_canvas.state_of(might)).is_equal(SkillTreeCanvas.State.UNAFFORDABLE)
	assert_int(_canvas.state_of(study)).is_equal(SkillTreeCanvas.State.LOCKED)
	GameState.add_material(might.cost_material, might.cost_at(0))
	assert_int(_canvas.state_of(might)).is_equal(SkillTreeCanvas.State.AFFORDABLE)
	GameState.skills[might.id] = might.max_rank
	assert_int(_canvas.state_of(might)).is_equal(SkillTreeCanvas.State.MAXED)


func test_screen_buys_selected_node() -> void:
	var screen: SkillTree = auto_free(load("res://scenes/skill_tree/skill_tree.tscn").instantiate())
	screen.size = Vector2(1280, 720)
	add_child(screen)
	var might := Content.skill(&"forest_might")
	assert_str(screen.describe(might)).contains("Rank 0 / %d" % might.max_rank)
	GameState.add_material(might.cost_material, might.cost_at(0))
	screen._canvas.selected = might.id
	screen._on_buy_pressed()
	assert_int(GameState.skill_rank(might.id)).is_equal(1)
