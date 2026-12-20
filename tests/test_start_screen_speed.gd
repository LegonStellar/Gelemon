extends GdUnitTestSuite
## P5-6: the start screen lagged because every background creature and the title were drawn
## again (or sent as thousands of draw calls) every frame. The creatures and the title are now
## drawn once into textures (DrawingBake); these tests keep it that way.

var _screen: StartScreen


func before_test() -> void:
	GameState.new_game()
	_screen = auto_free(load("res://scenes/start/start_screen.tscn").instantiate())
	_screen.save_path = "user://test_start_speed_none.json"
	_screen.settings_path = "user://test_start_speed_none.cfg"
	add_child(_screen)


func test_wall_draws_each_pool_creature_once_into_one_atlas() -> void:
	var wall := _screen.wall()
	var drawings := wall.atlas().drawings()
	assert_int(drawings.size()).is_equal(wall.pool.size())
	var ids: Array[StringName] = []
	for item in drawings:
		var view := item as CreatureView
		assert_object(view).is_not_null()
		# Held in its rest pose: never drawn again by itself.
		assert_bool(view.is_processing()).is_false()
		assert_float(view.wobble_speed).is_equal(0.0)
		ids.append(view.creature.id)
	for def in wall.pool:
		assert_bool(ids.has(def.id)).is_true()
	# No live creature view is left in the wall itself.
	for child in wall.get_children():
		assert_bool(child is CreatureView).is_false()


func test_wall_tiles_share_the_atlas_texture() -> void:
	var wall := _screen.wall()
	var texture := wall.atlas().get_texture()
	assert_int(wall.tiles().size()).is_greater(0)
	for tile in wall.tiles():
		assert_object(tile.texture).is_same(texture)
		assert_bool(tile.region_enabled).is_true()
		var slot := wall.slot(tile.creature.id)
		assert_vector(tile.region_rect.size).is_equal_approx(slot.size * wall.atlas().density, Vector2.ONE * 0.01)


func test_atlas_slots_hold_the_whole_drawing_and_do_not_overlap() -> void:
	var wall := _screen.wall()
	GameState.unlock_area(&"rift")
	wall.pool = CreatureWall.creature_pool()
	var atlas_rect := Rect2(Vector2.ZERO, wall.atlas().logical_size)
	var slots: Array[Rect2] = []
	for item in wall.atlas().drawings():
		var view := item as CreatureView
		var slot := wall.slot(view.creature.id)
		assert_bool(atlas_rect.encloses(slot)).is_true()
		# Everything the creature can draw, at the wall's scale, stays inside its slot.
		var r := CreatureView.body_radius(view.creature) * CreatureWall.CREATURE_SCALE
		var extent := Rect2(view.position - Vector2(CreatureView.EXTENT_HALF_WIDTH, CreatureView.EXTENT_UP) * r,
				Vector2(CreatureView.EXTENT_HALF_WIDTH * 2.0, CreatureView.EXTENT_UP + CreatureView.EXTENT_DOWN) * r)
		assert_bool(slot.encloses(extent)).is_true()
		for other in slots:
			assert_bool(other.intersects(slot)).is_false()
		slots.append(slot)
	assert_int(slots.size()).is_equal(Content.creatures.size())


func test_tiles_share_two_materials_rainbow_and_plain() -> void:
	var wall := _screen.wall()
	var plain := DrawingBake.premultiplied_material()
	assert_int(plain.blend_mode).is_equal(CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA)
	var tile: CreatureWall.Tile = wall.tiles()[0]
	tile.rainbow = true
	wall._show(tile)
	assert_object(tile.material).is_same(wall.rainbow_material())
	assert_object(wall.rainbow_material().shader).is_same(CreatureWall.RAINBOW_PREMUL_SHADER)
	tile.rainbow = false
	wall._show(tile)
	assert_object(tile.material).is_same(plain)
	for other in wall.tiles():
		assert_object(other.material).is_same(wall.rainbow_material() if other.rainbow else plain)


func test_premultiplied_rainbow_matches_the_creature_rainbow() -> void:
	# The two shaders must shift colours the same way: same uniforms, same defaults.
	var premul := CreatureWall.RAINBOW_PREMUL_SHADER.code
	var plain := CreatureView.RAINBOW_SHADER.code
	assert_bool(premul.contains("blend_premul_alpha")).is_true()
	for line in ["uniform float hue_speed = 0.25;", "= 0.15;", "uniform float outline_value = 0.3;"]:
		assert_bool(plain.contains(line)).is_true()
		assert_bool(premul.contains(line)).is_true()


func test_opacity_is_baked_into_every_creature_shape() -> void:
	var wall := _screen.wall()
	assert_float(wall.opacity).is_equal(StartScreen.BACKGROUND_ALPHA)
	# The wall itself is not faded again on top.
	assert_float(wall.modulate.a).is_equal(1.0)
	for item in wall.atlas().drawings():
		assert_float(item.modulate.a).is_equal_approx(StartScreen.BACKGROUND_ALPHA, 0.001)
	wall.opacity = 0.5
	for item in wall.atlas().drawings():
		assert_float(item.modulate.a).is_equal_approx(0.5, 0.001)


func test_tiles_still_wobble() -> void:
	var wall := _screen.wall()
	var tile: CreatureWall.Tile = wall.tiles()[0]
	var unit := 1.0 / wall.atlas().density
	var heights: Array[float] = []
	for i in 8:
		wall._process(0.1)
		heights.append(tile.scale.y)
		# The squash keeps the area: wider when shorter, as CreatureView's body.
		assert_float(tile.scale.x * tile.scale.y).is_equal_approx(unit * unit, 0.0001)
	heights.sort()
	assert_float(heights[heights.size() - 1] - heights[0]).is_greater(0.01 * unit)
	assert_float(heights[heights.size() - 1]).is_less_equal(unit * (1.0 + CreatureView.WOBBLE_AMOUNT) + 0.0001)


func test_title_is_baked_once_at_its_size() -> void:
	var title: TitleArt = _screen._title
	var bake := title.bake()
	assert_vector(bake.logical_size).is_equal(title.title_size())
	assert_int(bake.drawings().size()).is_equal(1)
	assert_vector(title.custom_minimum_size).is_equal(title.title_size())
	assert_object(title.material).is_same(DrawingBake.premultiplied_material())
	title.letter_height = 40.0
	assert_vector(bake.logical_size).is_equal(title.title_size())
	assert_int(bake.render_target_update_mode).is_equal(SubViewport.UPDATE_ONCE)


func test_drawing_bake_sizes_the_texture_by_density() -> void:
	var bake: DrawingBake = auto_free(DrawingBake.new())
	add_child(bake)
	bake.setup(Vector2(100.5, 40.0), 1.5)
	assert_vector(Vector2(bake.size)).is_equal(Vector2(151, 60))
	assert_vector(bake.canvas_transform.get_scale()).is_equal_approx(Vector2(1.5, 1.5), Vector2.ONE * 0.0001)
	assert_vector(bake.texture_logical_size()).is_equal_approx(Vector2(151, 60) / 1.5, Vector2.ONE * 0.0001)
	assert_bool(bake.transparent_bg).is_true()
	bake.setup(Vector2(10.0, 10.0), 100.0)
	assert_float(bake.density).is_equal(DrawingBake.MAX_DENSITY)


func test_hold_pose_stops_the_animation() -> void:
	var view: CreatureView = auto_free(CreatureView.new())
	view.creature = load("res://data/creatures/mossling.tres")
	view.hold_pose()
	add_child(view)
	await await_idle_frame()
	assert_bool(view.is_processing()).is_false()
	assert_float(view.wobble_speed).is_equal(0.0)


func test_fresh_start_screen_bakes_and_builds_the_wall_once() -> void:
	await await_idle_frame()
	await await_idle_frame()
	var wall := _screen.wall()
	assert_int(wall.bake_count).is_equal(1)
	assert_int(wall.rebuild_count).is_equal(1)
	# Exactly one drawing per pool creature: none made and thrown away again.
	assert_int(wall.atlas().drawings().size()).is_equal(wall.pool.size())


func test_opacity_change_refreshes_every_tile() -> void:
	var wall := _screen.wall()
	# Make the tiles point at an atlas drawn at another density, as after a window resize.
	wall.atlas().setup(wall.atlas().logical_size, wall.atlas().density * 2.0)
	for tile in wall.tiles():
		wall._show(tile)
	wall._wobble()
	wall.opacity = 0.3
	var d := wall.atlas().density
	assert_float(d).is_equal_approx(DrawingBake.clamp_density(DrawingBake.screen_density(wall)), 0.0001)
	for tile in wall.tiles():
		var slot := wall.slot(tile.creature.id)
		assert_vector(tile.region_rect.position).is_equal_approx(slot.position * d, Vector2.ONE * 0.01)
		assert_vector(tile.region_rect.size).is_equal_approx(slot.size * d, Vector2.ONE * 0.01)
		assert_vector(tile.offset).is_equal_approx(-wall._slot_centre * d, Vector2.ONE * 0.01)
		assert_float(tile.scale.x * tile.scale.y).is_equal_approx(1.0 / (d * d), 0.0001)
