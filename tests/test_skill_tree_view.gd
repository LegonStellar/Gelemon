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


func test_buy_panel_sits_in_bottom_right_corner_above_the_buttons() -> void:
	var screen := _screen()
	screen._canvas.selected = &"forest_might"
	screen._refresh()
	await await_idle_frame()
	var rect := screen._buy_panel.get_rect()
	var row := screen._nav_row.get_rect()
	var corner := screen.size - Vector2(SkillTree.PANEL_MARGIN, SkillTree.PANEL_MARGIN)
	# P3-5: the Team/settings row takes the corner; the buy panel sits just above it.
	assert_float(row.end.distance_to(corner)).is_less(1.0)
	assert_float(rect.end.x).is_equal_approx(corner.x, 1.0)
	assert_float(rect.end.y).is_equal_approx(row.position.y - SkillTree.PANEL_MARGIN, 1.0)
	assert_bool(rect.position.x > 0.0 and rect.position.y > 0.0).is_true()


func test_screen_buttons_emit_their_signals() -> void:
	var screen := _screen()
	var got: Array[String] = []
	screen.close_requested.connect(func() -> void: got.append("close"))
	screen.team_requested.connect(func() -> void: got.append("team"))
	screen.settings_requested.connect(func() -> void: got.append("settings"))
	screen._close_button.pressed.emit()
	for button: Button in screen._nav_row.get_children():
		button.pressed.emit()
	assert_array(got).contains_exactly(["close", "team", "settings"])
	await await_idle_frame()
	# X sits in the top-right corner; the row is Team, then the settings cog in the corner.
	var x_rect := screen._close_button.get_rect()
	assert_float(x_rect.end.x).is_equal_approx(screen.size.x - SkillTree.PANEL_MARGIN, 1.0)
	assert_float(x_rect.position.y).is_equal_approx(SkillTree.PANEL_MARGIN, 1.0)
	assert_str((screen._nav_row.get_child(0) as Button).text).is_equal("Team")
	var cog: Control = screen._nav_row.get_child(screen._nav_row.get_child_count() - 1)
	assert_object(cog).is_instanceof(CogButton)
	assert_float(cog.size.x).is_equal_approx(cog.size.y, 0.5)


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


func _click(button: int, pressed: bool, pos: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	e.position = pos
	_canvas._gui_input(e)


func test_other_button_does_not_end_press() -> void:
	var pos := _canvas.node_screen_pos(Content.skill(&"second_slot"))
	_click(MOUSE_BUTTON_LEFT, true, pos)
	_click(MOUSE_BUTTON_MIDDLE, true, pos)
	_click(MOUSE_BUTTON_MIDDLE, false, pos)
	_click(MOUSE_BUTTON_LEFT, false, pos)
	assert_str(String(_canvas.selected)).is_equal("second_slot")


func test_left_tap_does_not_stop_middle_drag() -> void:
	_click(MOUSE_BUTTON_MIDDLE, true, Vector2(100, 100))
	var m := InputEventMouseMotion.new()
	m.position = Vector2(200, 100)
	m.relative = Vector2(100, 0)
	_canvas._gui_input(m)
	_click(MOUSE_BUTTON_LEFT, true, Vector2(5, 5))
	_click(MOUSE_BUTTON_LEFT, false, Vector2(5, 5))
	var before := _canvas.origin
	m.relative = Vector2(30, 0)
	_canvas._gui_input(m)
	assert_float(_canvas.origin.x - before.x).is_equal(30.0)


func test_no_animation_when_idle_or_hidden() -> void:
	assert_bool(_canvas.needs_animation()).is_false()
	var def := Content.skill(&"forest_might")
	GameState.add_material(def.cost_material, def.cost_at(0))
	assert_bool(_canvas.needs_animation()).is_true()
	_canvas.hide()
	assert_bool(_canvas.needs_animation()).is_false()


func test_new_game_signal_clears_selection() -> void:
	var screen: SkillTree = auto_free(load("res://scenes/skill_tree/skill_tree.tscn").instantiate())
	screen.size = Vector2(1280, 720)
	add_child(screen)
	screen._canvas.selected = &"forest_might"
	screen._refresh()
	assert_bool(screen._buy_panel.visible).is_true()
	EventBus.area_changed.emit(&"forest")
	assert_str(String(screen._canvas.selected)).is_empty()
	assert_bool(screen._buy_panel.visible).is_false()


func test_tooltip_width_set_before_placement() -> void:
	var screen: SkillTree = auto_free(load("res://scenes/skill_tree/skill_tree.tscn").instantiate())
	screen.size = Vector2(1280, 720)
	add_child(screen)
	screen._on_hovered(&"forest_might")
	assert_float(screen._tooltip_label.size.x).is_equal(SkillTree.TOOLTIP_WIDTH)
	assert_bool(screen._tooltip.visible).is_true()
