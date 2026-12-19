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
	add_child(screen)
	var might := Content.skill(&"forest_might")
	assert_str(screen.describe(might)).contains("Rank 0 / %d" % might.max_rank)
	GameState.add_material(might.cost_material, might.cost_at(0))
	screen._canvas.selected = might.id
	screen._on_buy_pressed()
	assert_int(GameState.skill_rank(might.id)).is_equal(1)


func _screen() -> SkillTree:
	var screen: SkillTree = auto_free(load("res://scenes/skill_tree/skill_tree.tscn").instantiate())
	add_child(screen)
	return screen


func _wheel(pos: Vector2, button: MouseButton) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	event.position = pos
	return event


func test_buy_panel_sits_in_bottom_right_corner() -> void:
	var screen := _screen()
	screen._canvas.selected = &"forest_might"
	screen._refresh()
	await await_idle_frame()
	var rect := screen._buy_panel.get_rect()
	var corner := screen.size - Vector2(SkillTree.PANEL_MARGIN, SkillTree.PANEL_MARGIN)
	assert_float(rect.end.distance_to(corner)).is_less(1.0)
	assert_bool(rect.position.x > 0.0 and rect.position.y > 0.0).is_true()


func test_tooltip_draws_above_buy_panel() -> void:
	var screen := _screen()
	assert_int(screen._tooltip.get_index()).is_greater(screen._buy_panel.get_index())


func test_canvas_centres_when_sized_after_ready() -> void:
	var canvas: SkillTreeCanvas = auto_free(SkillTreeCanvas.new())
	add_child(canvas)
	canvas.size = Vector2(640, 480)
	assert_vector(canvas.origin).is_equal(Vector2(320, 240))
	canvas.size = Vector2(1000, 800)
	assert_vector(canvas.origin).is_equal(Vector2(500, 400))


func test_canvas_keeps_user_view_on_resize() -> void:
	_canvas._gui_input(_wheel(Vector2(100, 100), MOUSE_BUTTON_WHEEL_UP))
	var moved := _canvas.origin
	_canvas.size = Vector2(1000, 800)
	assert_vector(_canvas.origin).is_equal(moved)


func test_wheel_event_recomputes_hover() -> void:
	var def := Content.skill(&"second_slot")
	var cursor := _canvas.node_screen_pos(def)
	var motion := InputEventMouseMotion.new()
	motion.position = cursor
	_canvas._gui_input(motion)
	assert_str(String(_canvas.hovered)).is_equal("second_slot")
	# Move the view without a mouse motion event; the next wheel event must refresh the hover.
	_canvas.origin += Vector2(400, 400)
	_canvas._gui_input(_wheel(cursor, MOUSE_BUTTON_WHEEL_DOWN))
	assert_str(String(_canvas.hovered)).is_equal(String(_canvas.node_at(cursor)))
	assert_str(String(_canvas.hovered)).is_not_equal("second_slot")
