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
	assert_float(_canvas.zoom).is_equal(_canvas.min_zoom())


func test_node_states() -> void:
	var might := Content.skill(&"forest_might")
	var study := Content.skill(&"forest_lore")
	assert_int(_canvas.state_of(might)).is_equal(SkillTreeCanvas.State.UNAFFORDABLE)
	assert_int(_canvas.state_of(study)).is_equal(SkillTreeCanvas.State.LOCKED)
	GameState.add_material(might.cost_material, might.cost_at(0))
	assert_int(_canvas.state_of(might)).is_equal(SkillTreeCanvas.State.AFFORDABLE)
	GameState.skills[might.id] = might.max_rank
	assert_int(_canvas.state_of(might)).is_equal(SkillTreeCanvas.State.MAXED)


func test_describe_shows_rank() -> void:
	var screen := _screen()
	var might := Content.skill(&"forest_might")
	assert_str(screen.describe(might)).contains("Rank 0 / %d" % might.max_rank)


func test_describe_cost_has_no_material_name() -> void:
	var screen := _screen()
	var might := Content.skill(&"forest_might")
	var mat := Content.material(might.cost_material)
	assert_str(screen.describe(might)).contains("Cost: ")
	assert_str(screen.describe(might)).not_contains(mat.display_name)


func test_grid_one_row_for_area_one() -> void:
	var screen := _screen()
	var areas := Content.areas_in_order()
	GameState.add_material(areas[0].material_ids[0], 5)
	assert_array(screen.grid_material_ids()).is_equal(areas[0].material_ids)
	assert_int(screen._grid.get_child_count()).is_equal(SkillTree.GRID_COLUMNS)


func test_grid_second_row_after_area_two_material() -> void:
	var screen := _screen()
	var areas := Content.areas_in_order()
	GameState.add_material(areas[0].material_ids[0], 5)
	GameState.add_material(areas[1].material_ids[2], 1)
	assert_int(screen._grid.get_child_count()).is_equal(SkillTree.GRID_COLUMNS * 2)
	var ids := screen.grid_material_ids()
	assert_array(ids.slice(SkillTree.GRID_COLUMNS)).is_equal(areas[1].material_ids)


func test_grid_row_stays_after_spending_to_zero() -> void:
	var screen := _screen()
	var areas := Content.areas_in_order()
	var id: StringName = areas[1].material_ids[0]
	GameState.add_material(id, 3)
	GameState.materials[id] = 0
	screen._refresh()
	assert_array(screen.grid_material_ids()).contains(areas[1].material_ids)


## P4-11: the rift drop is the special area's only material, so its row has exactly one square.
func test_grid_rift_row_shows_one_square_once_the_drop_is_collected() -> void:
	var screen := _screen()
	var areas := Content.areas_in_order()
	var rift: AreaDef = areas.back()
	assert_bool(rift.is_special).is_true()
	var drop_id := Content.rift_drop_id(rift.id)
	GameState.add_material(areas[0].material_ids[0], 5)
	assert_int(screen._grid.get_child_count()).is_equal(SkillTree.GRID_COLUMNS)
	GameState.add_material(drop_id, 2)
	var ids := screen.grid_material_ids()
	var rift_row: Array[StringName] = []
	rift_row.assign(ids.slice(SkillTree.GRID_COLUMNS))
	assert_array(rift_row).contains_exactly([drop_id])
	assert_int(screen._grid.get_child_count()).is_equal(SkillTree.GRID_COLUMNS + 1)
	var square := screen._grid.get_child(SkillTree.GRID_COLUMNS) as HBoxContainer
	assert_str((square.get_child(1) as Label).text).is_equal(": 2")


func test_grid_square_shows_amount() -> void:
	var screen := _screen()
	var id: StringName = Content.areas_in_order()[0].material_ids[0]
	GameState.add_material(id, 1200)
	var square := screen._grid.get_child(0) as HBoxContainer
	assert_str((square.get_child(1) as Label).text).is_equal(": " + NumberFormat.short(1200))
	assert_str((screen._grid.get_child(1).get_child(1) as Label).text).is_equal(": 0")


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


func test_click_buys_one_rank_and_spends_cost() -> void:
	var screen := _screen()
	var might := Content.skill(&"forest_might")
	GameState.add_material(might.cost_material, might.cost_at(0) + 5)
	var pos := screen._canvas.node_screen_pos(might)
	_click_on(screen._canvas, pos)
	assert_int(GameState.skill_rank(might.id)).is_equal(1)
	assert_int(GameState.material_count(might.cost_material)).is_equal(5)
	assert_bool(screen._canvas.is_blinking(might.id)).is_false()


func test_outline_colour_by_state() -> void:
	var might := Content.skill(&"forest_might")
	assert_object(_canvas.outline_colour(might)).is_equal(Palette.SKILL_OUTLINE_UNAFFORDABLE)
	GameState.add_material(might.cost_material, might.cost_at(0))
	assert_object(_canvas.outline_colour(might)).is_equal(Palette.SKILL_OUTLINE_AFFORDABLE)
	GameState.skills[might.id] = might.max_rank
	assert_object(_canvas.outline_colour(might)).is_equal(Palette.SKILL_OUTLINE_MAXED)


func test_click_on_maxed_node_does_nothing() -> void:
	var screen := _screen()
	var might := Content.skill(&"forest_might")
	GameState.skills[might.id] = might.max_rank
	GameState.add_material(might.cost_material, 1000000)
	var before := GameState.material_count(might.cost_material)
	_click_on(screen._canvas, screen._canvas.node_screen_pos(might))
	assert_int(GameState.skill_rank(might.id)).is_equal(might.max_rank)
	assert_int(GameState.material_count(might.cost_material)).is_equal(before)
	assert_bool(screen._canvas.is_blinking(might.id)).is_false()


func test_click_on_unaffordable_node_blinks_and_buys_nothing() -> void:
	var screen := _screen()
	var might := Content.skill(&"forest_might")
	_click_on(screen._canvas, screen._canvas.node_screen_pos(might))
	assert_int(GameState.skill_rank(might.id)).is_equal(0)
	assert_bool(screen._canvas.is_blinking(might.id)).is_true()
	# A locked node is a failed buy too.
	var study := Content.skill(&"forest_lore")
	_click_on(screen._canvas, screen._canvas.node_screen_pos(study))
	assert_int(GameState.skill_rank(study.id)).is_equal(0)
	assert_bool(screen._canvas.is_blinking(study.id)).is_true()


func test_blink_ends() -> void:
	_canvas.blink(&"forest_might")
	assert_bool(_canvas.is_blinking(&"forest_might")).is_true()
	await await_millis(int(SkillTreeCanvas.BLINK_SECONDS * 1000.0) + 300)
	assert_bool(_canvas.is_blinking(&"forest_might")).is_false()


func test_repeat_blink_restarts_cleanly() -> void:
	var id := &"forest_might"
	var half := int(SkillTreeCanvas.BLINK_SECONDS * 500.0)
	_canvas.blink(id)
	await await_millis(half)
	_canvas.blink(id)
	# Past the first tween's end: the second is still running.
	await await_millis(half + 80)
	assert_bool(_canvas.is_blinking(id)).is_true()
	await await_millis(half + 300)
	assert_bool(_canvas.is_blinking(id)).is_false()


func test_drag_is_not_a_click() -> void:
	var screen := _screen()
	var might := Content.skill(&"forest_might")
	var pos := screen._canvas.node_screen_pos(might)
	_click(MOUSE_BUTTON_LEFT, true, pos)
	var m := InputEventMouseMotion.new()
	m.position = pos + Vector2(50, 0)
	m.relative = Vector2(50, 0)
	_canvas._gui_input(m)
	var clicked: Array[StringName] = []
	_canvas.node_clicked.connect(func(id: StringName) -> void: clicked.append(id))
	_click(MOUSE_BUTTON_LEFT, false, pos + Vector2(50, 0))
	assert_array(clicked).is_empty()


func _click_on(canvas: SkillTreeCanvas, pos: Vector2) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = pos
		canvas._gui_input(e)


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


func test_tooltip_width_set_before_placement() -> void:
	var screen: SkillTree = auto_free(load("res://scenes/skill_tree/skill_tree.tscn").instantiate())
	screen.size = Vector2(1280, 720)
	add_child(screen)
	screen._on_hovered(&"forest_might")
	assert_float(screen._tooltip_label.size.x).is_equal(SkillTree.TOOLTIP_WIDTH)
	assert_bool(screen._tooltip.visible).is_true()


## P4-14: a rarity node's tooltip shows the spawn mix right now.
func test_rarity_node_tooltip_shows_the_spawn_mix() -> void:
	var screen := _screen()
	var fortune := Content.skill(&"forest_fortune")
	assert_str(screen.describe(fortune)).contains("Spawn mix now: 80/17/3")
	for id in Content.skills:
		GameState.skills[id] = Content.skills[id].max_rank
	assert_str(screen.describe(fortune)).contains("Spawn mix now: 50/30/20")
	# Other nodes have no mix line.
	assert_str(screen.describe(Content.skill(&"forest_might"))).not_contains("Spawn mix")


## The control Godot's GUI would hand a click at global `point` to, under `node`: children are
## tried last-drawn first, hidden ones and MOUSE_FILTER_IGNORE ones never take it (the same
## rules as the viewport's own picking, which headless test runs cannot drive with real events).
func _control_at(node: Node, point: Vector2) -> Control:
	if node is CanvasItem and not (node as CanvasItem).visible:
		return null
	for i in range(node.get_child_count() - 1, -1, -1):
		var hit := _control_at(node.get_child(i), point)
		if hit != null:
			return hit
	if node is Control:
		var control := node as Control
		if control.mouse_filter != Control.MOUSE_FILTER_IGNORE and control.get_global_rect().has_point(point):
			return control
	return null


## P5-9: the X button and the nav row come after the tooltip in the tree, so they draw above it.
func test_screen_buttons_draw_above_the_tooltip() -> void:
	var screen := _screen()
	assert_int(screen._close_button.get_index()).is_greater(screen._tooltip.get_index())
	assert_int(screen._nav_row.get_index()).is_greater(screen._tooltip.get_index())
	assert_int(screen._tooltip.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
	for child: Control in screen._tooltip.find_children("*", "Control", true, false):
		assert_int(child.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)


## P5-9: with the tooltip lying over the Team button, a click at the button's centre still
## reaches the button.
func test_click_on_team_button_under_tooltip_reaches_the_button() -> void:
	var screen := _screen()
	await await_idle_frame()
	var team_button := screen._nav_row.get_child(0) as Button
	var centre := team_button.get_global_rect().get_center()
	screen._on_hovered(&"forest_might")
	screen._tooltip.position = centre - screen._tooltip.size / 2.0
	assert_bool(screen._tooltip.visible).is_true()
	assert_bool(screen._tooltip.get_global_rect().has_point(centre)).is_true()
	assert_object(_control_at(screen, centre)).is_same(team_button)
	# The close button too, with the tooltip moved over it.
	var x_centre := screen._close_button.get_global_rect().get_center()
	screen._tooltip.position = x_centre - screen._tooltip.size / 2.0
	assert_object(_control_at(screen, x_centre)).is_same(screen._close_button)


## P5-9: the screen buttons count as "under the cursor" for hiding the node tooltip; the
## canvas does not.
func test_buttons_contain_only_the_screen_buttons() -> void:
	var screen := _screen()
	await await_idle_frame()
	for button: Control in screen._nav_row.get_children():
		assert_bool(screen.buttons_contain(button.get_global_rect().get_center())).is_true()
	assert_bool(screen.buttons_contain(screen._close_button.get_global_rect().get_center())).is_true()
	assert_bool(screen.buttons_contain(screen.get_global_rect().get_center())).is_false()
