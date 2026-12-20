extends GdUnitTestSuite

const ARENA_SCENE := preload("res://scenes/arena/arena.tscn")


func before_test() -> void:
	GameState.new_game()


func _spawn_arena() -> Arena:
	var arena := ARENA_SCENE.instantiate() as Arena
	add_child(arena)
	return arena


# --- IsoTiles: drawing and TileSet ---

func test_tile_image_has_region_size_and_transparent_corners() -> void:
	var image := IsoTiles.draw_tile(&"forest", IsoTiles.Variant.PLAIN)
	assert_vector(Vector2(image.get_size())).is_equal(Vector2(IsoTiles.region_size()))
	assert_float(image.get_pixel(0, 0).a).is_equal(0.0)
	assert_float(image.get_pixel(image.get_width() - 1, 0).a).is_equal(0.0)
	assert_float(image.get_pixel(0, image.get_height() - 1).a).is_equal(0.0)


func test_tile_uses_palette_colours() -> void:
	var image := IsoTiles.draw_tile(&"forest", IsoTiles.Variant.PLAIN)
	var ramp := Palette.ramp(&"forest")
	var center := Vector2i(IsoTiles.TILE_SIZE.x / 2, IsoTiles.TILE_SIZE.y / 2)
	# Middle of the top face: base shade.
	assert_bool(image.get_pixelv(center).is_equal_approx(ramp[IsoTiles.SHADE_BASE])).is_true()
	# Inside the block side under the left half: shadow shade.
	var side := Vector2i(IsoTiles.TILE_SIZE.x / 4, IsoTiles.TILE_SIZE.y * 3 / 4 + IsoTiles.TILE_DEPTH / 2 - 1)
	assert_bool(image.get_pixelv(side).is_equal_approx(ramp[IsoTiles.SHADE_SHADOW])).is_true()
	# Bottom tip of the block: outline.
	var tip := Vector2i(IsoTiles.TILE_SIZE.x / 2, IsoTiles.region_size().y - 3)
	assert_bool(image.get_pixelv(tip).is_equal_approx(Palette.OUTLINE)).is_true()


func test_ramps_and_variants_draw_differently() -> void:
	var forest := IsoTiles.draw_tile(&"forest", IsoTiles.Variant.PLAIN)
	var rift := IsoTiles.draw_tile(&"rift", IsoTiles.Variant.PLAIN)
	var tuft := IsoTiles.draw_tile(&"forest", IsoTiles.Variant.TUFT)
	assert_bool(forest.get_data() == rift.get_data()).is_false()
	assert_bool(forest.get_data() == tuft.get_data()).is_false()


func test_atlas_holds_every_variant() -> void:
	var atlas := IsoTiles.draw_atlas(&"forest")
	assert_int(atlas.get_width()).is_equal(IsoTiles.region_size().x * IsoTiles.VARIANT_COUNT)
	assert_int(atlas.get_height()).is_equal(IsoTiles.region_size().y)


func test_tile_set_is_isometric_with_all_variants() -> void:
	var tile_set := IsoTiles.build_tile_set(&"forest")
	assert_int(tile_set.tile_shape).is_equal(TileSet.TILE_SHAPE_ISOMETRIC)
	assert_vector(Vector2(tile_set.tile_size)).is_equal(Vector2(IsoTiles.TILE_SIZE))
	var source := tile_set.get_source(IsoTiles.SOURCE_ID) as TileSetAtlasSource
	assert_object(source).is_not_null()
	assert_int(source.get_tiles_count()).is_equal(IsoTiles.VARIANT_COUNT)
	for i in IsoTiles.VARIANT_COUNT:
		assert_bool(source.has_tile(IsoTiles.atlas_coords(i))).is_true()


func test_atlas_texture_is_cached_per_ramp() -> void:
	assert_object(IsoTiles.atlas_texture(&"forest")).is_same(IsoTiles.atlas_texture(&"forest"))
	assert_object(IsoTiles.atlas_texture(&"forest")).is_not_same(IsoTiles.atlas_texture(&"rift"))


func test_pick_variant_follows_weights() -> void:
	var total := 0.0
	for w in IsoTiles.VARIANT_WEIGHTS:
		total += w
	assert_float(total).is_equal_approx(1.0, 0.0001)
	assert_int(IsoTiles.pick_variant(0.0)).is_equal(IsoTiles.Variant.PLAIN)
	assert_int(IsoTiles.pick_variant(0.999)).is_equal(IsoTiles.Variant.FLOWER)
	assert_int(IsoTiles.pick_variant(IsoTiles.VARIANT_WEIGHTS[0] + 0.01)).is_equal(IsoTiles.Variant.TUFT)


# --- ArenaCamera ---

func test_zoom_is_clamped() -> void:
	assert_float(ArenaCamera.clamp_zoom(0.01)).is_equal(ArenaCamera.ZOOM_MIN)
	assert_float(ArenaCamera.clamp_zoom(100.0)).is_equal(ArenaCamera.ZOOM_MAX)
	assert_float(ArenaCamera.clamp_zoom(1.0)).is_equal(1.0)


func test_zoom_about_keeps_anchor_under_cursor() -> void:
	var cam_pos := Vector2(100, 50)
	var anchor := Vector2(180, 90)
	var old_zoom := 1.0
	var new_zoom := 2.0
	var new_pos := ArenaCamera.zoom_about(cam_pos, anchor, old_zoom, new_zoom)
	# Screen offset of the anchor from the view centre is (anchor - pos) * zoom.
	var before := (anchor - cam_pos) * old_zoom
	var after := (anchor - new_pos) * new_zoom
	assert_vector(after).is_equal_approx(before, Vector2(0.001, 0.001))


func test_camera_pan_and_zoom_stay_in_bounds() -> void:
	var camera := auto_free(ArenaCamera.new()) as ArenaCamera
	camera.bounds = Rect2(-100, -100, 200, 200)
	camera.pan_screen(Vector2(10000, 0))
	assert_float(camera.position.x).is_equal(100.0)
	camera.zoom_by(1000.0, Vector2(-5000, -5000))
	assert_float(camera.zoom.x).is_equal(ArenaCamera.ZOOM_MAX)
	assert_bool(camera.bounds.has_point(camera.position) or camera.position == camera.bounds.end).is_true()
	camera.zoom_by(0.0001, Vector2.ZERO)
	assert_float(camera.zoom.x).is_equal(ArenaCamera.ZOOM_MIN)


func test_pan_moves_less_world_distance_when_zoomed_in() -> void:
	var camera := auto_free(ArenaCamera.new()) as ArenaCamera
	camera.zoom = Vector2(2, 2)
	camera.pan_screen(Vector2(100, 0))
	assert_float(camera.position.x).is_equal(50.0)


func test_camera_actions_exist_and_leave_left_mouse_free() -> void:
	for action: StringName in [ArenaCamera.ACTION_LEFT, ArenaCamera.ACTION_RIGHT, ArenaCamera.ACTION_UP,
			ArenaCamera.ACTION_DOWN, ArenaCamera.ACTION_DRAG, ArenaCamera.ACTION_ZOOM_IN, ArenaCamera.ACTION_ZOOM_OUT]:
		assert_bool(InputMap.has_action(action)).override_failure_message("missing action %s" % action).is_true()
		for event in InputMap.action_get_events(action):
			if event is InputEventMouseButton:
				assert_int((event as InputEventMouseButton).button_index).is_not_equal(MOUSE_BUTTON_LEFT)


func test_pan_action_moves_camera() -> void:
	var camera := auto_free(ArenaCamera.new()) as ArenaCamera
	Input.action_press(ArenaCamera.ACTION_RIGHT)
	camera._process(0.5)
	Input.action_release(ArenaCamera.ACTION_RIGHT)
	assert_float(camera.position.x).is_equal_approx(ArenaCamera.PAN_SPEED * 0.5, 0.001)
	assert_float(camera.position.y).is_equal_approx(0.0, 0.001)


func test_drag_with_right_mouse_pans_and_left_does_not() -> void:
	var camera := ArenaCamera.new()
	add_child(camera)
	var left := InputEventMouseButton.new()
	left.button_index = MOUSE_BUTTON_LEFT
	left.pressed = true
	camera.handle_input(left)
	assert_bool(camera.is_dragging()).is_false()
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	camera.handle_input(right)
	assert_bool(camera.is_dragging()).is_true()
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(40, 0)
	motion.button_mask = MOUSE_BUTTON_MASK_RIGHT
	assert_bool(camera.handle_input(motion)).is_true()
	assert_float(camera.position.x).is_equal(-40.0)
	right.pressed = false
	camera.handle_input(right)
	assert_bool(camera.is_dragging()).is_false()
	camera.free()


func test_wheel_actions_zoom() -> void:
	var camera := ArenaCamera.new()
	add_child(camera)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	assert_bool(camera.handle_input(wheel)).is_true()
	assert_float(camera.zoom.x).is_equal_approx(ArenaCamera.ZOOM_STEP, 0.0001)
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	assert_bool(camera.handle_input(wheel)).is_true()
	assert_float(camera.zoom.x).is_equal_approx(1.0, 0.0001)
	camera.free()


func test_drag_stops_when_motion_has_no_drag_button() -> void:
	var camera := ArenaCamera.new()
	add_child(camera)
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	camera.handle_input(right)
	assert_bool(camera.is_dragging()).is_true()
	# The release was lost (e.g. outside the window); the next motion has no button held.
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(40, 0)
	assert_bool(camera.handle_input(motion)).is_false()
	assert_bool(camera.is_dragging()).is_false()
	assert_float(camera.position.x).is_equal(0.0)
	camera.free()


func test_drag_clears_on_focus_out_and_mouse_exit() -> void:
	var camera := auto_free(ArenaCamera.new()) as ArenaCamera
	for what in [Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_WM_MOUSE_EXIT]:
		var right := InputEventMouseButton.new()
		right.button_index = MOUSE_BUTTON_RIGHT
		right.pressed = true
		camera.handle_input(right)
		camera.notification(what)
		assert_bool(camera.is_dragging()).is_false()


func test_releasing_one_drag_button_keeps_drag_while_other_held() -> void:
	var camera := auto_free(ArenaCamera.new()) as ArenaCamera
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	camera.handle_input(right)
	var right_up := InputEventMouseButton.new()
	right_up.button_index = MOUSE_BUTTON_RIGHT
	right_up.pressed = false
	right_up.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	camera.handle_input(right_up)
	assert_bool(camera.is_dragging()).is_true()


func test_two_zoom_steps_in_one_frame_keep_cursor_point() -> void:
	var camera := ArenaCamera.new()
	add_child(camera)
	camera.position = Vector2(50, 20)
	var cursor := camera.get_viewport_rect().size / 2.0 + Vector2(200, -120)
	var world_before := camera.screen_to_world(cursor)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.position = cursor
	camera.handle_input(wheel)
	camera.handle_input(wheel)
	assert_float(camera.zoom.x).is_equal_approx(ArenaCamera.ZOOM_STEP * ArenaCamera.ZOOM_STEP, 0.0001)
	assert_vector(camera.screen_to_world(cursor)).is_equal_approx(world_before, Vector2(0.001, 0.001))
	camera.free()


# --- Arena scene ---

func test_arena_fills_grid_of_current_area() -> void:
	var arena := _spawn_arena()
	var def := Content.area(GameState.current_area)
	assert_str(String(arena.area_id)).is_equal(String(GameState.current_area))
	assert_int(arena.tile_cells().size()).is_equal(def.grid_size.x * def.grid_size.y)
	assert_object(arena.ground.tile_set).is_not_null()
	for cell in arena.tile_cells():
		assert_bool(Rect2i(Vector2i.ZERO, def.grid_size).has_point(cell)).is_true()
	arena.free()


func test_arena_cell_world_round_trip_and_bounds() -> void:
	var arena := _spawn_arena()
	var bounds := arena.world_bounds()
	assert_bool(bounds.has_area()).is_true()
	for cell in [Vector2i(0, 0), Vector2i(3, 7), Vector2i(15, 15)]:
		var world := arena.cell_to_world(cell)
		assert_vector(Vector2(arena.world_to_cell(world))).is_equal(Vector2(cell))
		assert_bool(bounds.has_point(world)).is_true()
	# Camera starts with the arena centred in the free area below the area bar (P3-11).
	var shifted := bounds.get_center() - Vector2(0.0, arena.hud.top_bar_height() / 2.0)
	assert_vector(arena.camera.position).is_equal_approx(shifted, Vector2(0.01, 0.01))
	arena.free()


func test_arena_layout_is_stable_per_area() -> void:
	var a := _spawn_arena()
	var b := _spawn_arena()
	for cell in a.tile_cells():
		assert_vector(Vector2(a.ground.get_cell_atlas_coords(cell))).is_equal(Vector2(b.ground.get_cell_atlas_coords(cell)))
	a.free()
	b.free()


func test_arena_rebuilds_on_area_changed() -> void:
	var arena := _spawn_arena()
	var old_tile_set := arena.ground.tile_set
	GameState.unlock_area(&"rift")
	assert_bool(GameState.travel_to(&"rift")).is_true()
	assert_str(String(arena.area_id)).is_equal("rift")
	assert_object(arena.ground.tile_set).is_not_same(old_tile_set)
	var rift := Content.area(&"rift")
	assert_int(arena.tile_cells().size()).is_equal(rift.grid_size.x * rift.grid_size.y)
	arena.free()


func test_arena_rebuilds_on_game_loaded() -> void:
	var arena := _spawn_arena()
	GameState.unlock_area(&"rift")
	GameState.travel_to(&"rift")
	assert_str(String(arena.area_id)).is_equal("rift")
	# A load changes current_area without area_changed. Set it directly so only
	# game_loaded can trigger the rebuild (from_dict also emits team_changed).
	GameState.current_area = &"forest"
	EventBus.game_loaded.emit()
	assert_str(String(arena.area_id)).is_equal("forest")
	assert_vector(arena.camera.position).is_equal_approx(
			arena.world_bounds().get_center() - Vector2(0.0, arena.hud.top_bar_height() / 2.0), Vector2(0.01, 0.01))
	arena.free()


func test_arena_rebuilds_on_new_game() -> void:
	var arena := _spawn_arena()
	GameState.unlock_area(&"rift")
	GameState.travel_to(&"rift")
	# Disconnect game_loaded so only area_changed can cause the rebuild.
	EventBus.game_loaded.disconnect(arena.sync_to_current_area)
	assert_bool(EventBus.team_changed.is_connected(arena.sync_to_current_area)).is_false()
	GameState.new_game()
	assert_str(String(arena.area_id)).is_equal(String(GameState.STARTER_AREA))
	arena.free()
