extends GdUnitTestSuite
## P2-6: arena HUD counters, damage numbers and toasts.

const ARENA_SCENE := preload("res://scenes/arena/arena.tscn")


func before_test() -> void:
	GameState.new_game()


func _arena() -> Arena:
	var arena: Arena = auto_free(ARENA_SCENE.instantiate())
	add_child(arena)
	arena.spawner.active = false
	arena.spawner.rng.seed = 5
	arena.team.follow_cursor = false
	return arena


func _enemy(arena: Arena, creature_id: StringName, rainbow: bool = false) -> Enemy:
	var cell: Vector2i = arena.spawner.pick_free_cell(arena)[0]
	return arena.spawner.add_enemy(Content.creature(creature_id), rainbow, cell)


func _material_of(creature_id: StringName) -> StringName:
	var def := Content.creature(creature_id)
	return Content.area(def.area_id).material_ids[def.tier]


func test_counters_start_from_game_state() -> void:
	var mat := _material_of(&"glowcap")
	GameState.add_material(mat, 7)
	var arena := _arena()
	assert_int(arena.hud.counter_value(mat)).is_equal(7)
	assert_int(arena.hud.displayed.size()).is_equal(Content.area(GameState.current_area).material_ids.size())


func test_counter_moves_only_when_the_drop_lands() -> void:
	var arena := _arena()
	var mat := _material_of(&"glowcap")
	var enemy := _enemy(arena, &"glowcap")
	enemy.take_hit(enemy.max_hp)
	assert_int(GameState.material_count(mat)).is_greater(0)
	assert_int(arena.hud.counter_value(mat)).is_equal(0)
	await get_tree().create_timer(MaterialDrop.total_time() + 0.3).timeout
	assert_int(arena.hud.counter_value(mat)).is_equal(GameState.material_count(mat))


func test_drop_ends_at_its_counter_with_camera_panned_and_zoomed() -> void:
	var arena := _arena()
	await get_tree().process_frame
	await get_tree().process_frame
	var mat := _material_of(&"glowcap")
	var enemy := _enemy(arena, &"glowcap")
	enemy.take_hit(enemy.max_hp)
	var drop: MaterialDrop = arena.spawner.drops()[0]
	var end := {"pos": Vector2.ZERO, "counter_at_end": -1}
	drop.collected.connect(func(_id: StringName, _amount: int) -> void:
		end.pos = drop.global_position
		end.counter_at_end = arena.hud.counter_value(mat))
	await get_tree().create_timer(MaterialDrop.HOP_TIME + MaterialDrop.SETTLE_TIME + 0.05).timeout
	# Counter is still at 0 mid-flight, even though the camera now moves.
	arena.camera.zoom = Vector2.ONE * 1.7
	arena.camera.position += Vector2(60.0, -40.0)
	await get_tree().create_timer(MaterialDrop.LINGER_TIME + MaterialDrop.FLY_TIME * 0.5).timeout
	assert_int(arena.hud.counter_value(mat)).is_equal(0)
	arena.camera.zoom = Vector2.ONE * 0.8
	await get_tree().create_timer(MaterialDrop.FLY_TIME).timeout
	var screen := arena.hud.counter_screen_position(mat)
	var expected := arena.get_canvas_transform().affine_inverse() * screen
	assert_vector(end.pos).is_equal_approx(expected, Vector2(1.0, 1.0))
	# The counter went up on arrival (the signal fires before the HUD sees it, so check after).
	assert_int(arena.hud.counter_value(mat)).is_equal(GameState.material_count(mat))


func test_counter_position_is_inside_the_screen_and_falls_back_to_the_corner() -> void:
	var arena := _arena()
	await get_tree().process_frame
	await get_tree().process_frame
	var mat := _material_of(&"glowcap")
	var screen := arena.hud.counter_screen_position(mat)
	var size := arena.get_viewport().get_visible_rect().size
	assert_bool(Rect2(Vector2.ZERO, size).has_point(screen)).is_true()
	assert_float(screen.x).is_greater(size.x * 0.5)
	assert_vector(arena.hud.counter_screen_position(&"no_such_material")) \
			.is_equal(Vector2(size.x - ArenaHud.MARGIN, ArenaHud.MARGIN))


func test_counters_resync_on_game_loaded_and_never_drift() -> void:
	var arena := _arena()
	var mat := _material_of(&"glowcap")
	GameState.add_material(mat, 12)
	assert_int(arena.hud.counter_value(mat)).is_equal(0)
	EventBus.game_loaded.emit()
	assert_int(arena.hud.counter_value(mat)).is_equal(12)
	# A collected drop never pushes the counter past the real amount.
	EventBus.material_collected.emit(mat, 50)
	assert_int(arena.hud.counter_value(mat)).is_equal(12)


func test_damage_number_appears_on_hit() -> void:
	var arena := _arena()
	var enemy := _enemy(arena, &"glowcap")
	enemy.take_hit(3.0)
	var numbers := arena.hud.damage_numbers()
	assert_int(numbers.size()).is_greater_equal(1)
	assert_str(numbers[0].text).is_equal(NumberFormat.short(3.0))
	var first := numbers[0]
	await get_tree().create_timer(ArenaHud.DAMAGE_TIME + 0.2).timeout
	# The team may have shot more since; the first number is gone.
	assert_bool(is_instance_valid(first)).is_false()


func test_toasts_for_unlock_and_rainbow() -> void:
	var arena := _arena()
	GameState.unlock_creature(&"glowcap")
	GameState.make_rainbow(&"glowcap")
	var texts := arena.hud.toast_texts()
	assert_int(texts.size()).is_equal(2)
	var name := Content.creature(&"glowcap").display_name
	assert_str(texts[0]).contains(name)
	assert_str(texts[1]).contains(name).contains("Rainbow")


func test_signals_arrive_through_event_bus() -> void:
	var arena := _arena()
	var mat := _material_of(&"glowcap")
	GameState.add_material(mat, 3)
	EventBus.material_collected.emit(mat, 2)
	assert_int(arena.hud.counter_value(mat)).is_equal(2)
	EventBus.enemy_damaged.emit(&"glowcap", 9.0, Vector2(10, 10))
	assert_int(arena.hud.damage_numbers().size()).is_equal(1)


func test_toast_colour_follows_tier() -> void:
	var arena := _arena()
	var def := Content.creature(&"glowcap")
	GameState.unlock_creature(&"glowcap")
	assert_object(arena.hud.toast_colors()[0]).is_equal(Palette.rarity_color(def.tier))


func test_rarity_colours_cover_all_tiers() -> void:
	assert_object(Palette.rarity_color(CreatureDef.Tier.COMMON)).is_equal(Palette.RARITY_COMMON)
	assert_object(Palette.rarity_color(CreatureDef.Tier.UNCOMMON)).is_equal(Palette.RARITY_UNCOMMON)
	assert_object(Palette.rarity_color(CreatureDef.Tier.RARE)).is_equal(Palette.RARITY_RARE)
	assert_bool(Palette.RARITY_COMMON == Palette.RARITY_RARE).is_false()


func test_bottom_right_buttons_skill_tree_then_cog() -> void:
	var arena := _arena()
	await await_idle_frame()
	var size := arena.get_viewport().get_visible_rect().size
	var cog: CogButton = arena.hud._cog_button
	var tree_button: Button = arena.hud._skill_tree_button
	var cog_rect := cog.get_global_rect()
	assert_float(cog_rect.end.x).is_equal_approx(size.x - ArenaHud.MARGIN, 1.0)
	assert_float(cog_rect.end.y).is_equal_approx(size.y - ArenaHud.MARGIN, 1.0)
	assert_float(cog_rect.size.x).is_equal_approx(cog_rect.size.y, 0.5)
	assert_float(tree_button.get_global_rect().end.x).is_less(cog_rect.position.x)
	var got: Array[String] = []
	arena.hud.skill_tree_requested.connect(func() -> void: got.append("tree"))
	arena.hud.settings_requested.connect(func() -> void: got.append("settings"))
	tree_button.pressed.emit()
	cog.pressed.emit()
	assert_array(got).contains_exactly(["tree", "settings"])


func test_area_bar_sits_top_middle_above_the_toasts() -> void:
	var arena := _arena()
	await await_idle_frame()
	var bar: AreaBar = arena.hud._area_bar
	var rect := bar.get_global_rect()
	var size := arena.get_viewport().get_visible_rect().size
	assert_float(rect.get_center().x).is_equal_approx(size.x / 2.0, 1.0)
	assert_float(rect.position.y).is_equal_approx(ArenaHud.MARGIN, 1.0)
	arena.hud.show_toast("hello")
	await await_idle_frame()
	assert_float(arena.hud._toast_box.get_global_rect().position.y).is_greater(rect.end.y)


# --- P3-11: board framed below the area bar ---

func _free_area_centre_y(arena: Arena) -> float:
	var bar := arena.hud.top_bar_height()
	var height := arena.get_viewport().get_visible_rect().size.y
	return bar + (height - bar) / 2.0


func _board_screen_y(arena: Arena, world: Vector2) -> float:
	var view_size := arena.get_viewport().get_visible_rect().size
	return view_size.y / 2.0 + (world.y - arena.camera.position.y) * arena.camera.zoom.y


func test_board_centre_is_centred_below_the_area_bar() -> void:
	var arena := _arena()
	assert_float(arena.camera.top_inset).is_greater(0.0)
	arena.camera.reset_view()
	assert_float(_board_screen_y(arena, arena.camera.bounds.get_center())).is_equal_approx(
			_free_area_centre_y(arena), 0.01)


func test_pan_limits_keep_every_board_edge_reachable_below_the_bar() -> void:
	var arena := _arena()
	var bounds := arena.camera.bounds
	arena.camera.pan_screen(Vector2(0.0, -100000.0))
	# Top edge of the board sits at the centre of the free area, so it is below the bar.
	assert_float(_board_screen_y(arena, Vector2(0.0, bounds.position.y))).is_equal_approx(
			_free_area_centre_y(arena), 0.01)
	arena.camera.pan_screen(Vector2(0.0, 100000.0))
	assert_float(_board_screen_y(arena, Vector2(0.0, bounds.end.y))).is_equal_approx(
			_free_area_centre_y(arena), 0.01)
	arena.camera.zoom_by(2.0, bounds.get_center())
	arena.camera.pan_screen(Vector2(0.0, -100000.0))
	assert_float(_board_screen_y(arena, Vector2(0.0, bounds.position.y))).is_equal_approx(
			_free_area_centre_y(arena), 0.01)
