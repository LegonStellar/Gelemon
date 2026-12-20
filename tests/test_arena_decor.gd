extends GdUnitTestSuite

const ARENA_SCENE := preload("res://scenes/arena/arena.tscn")
const GRID := Vector2i(16, 16)


func before_test() -> void:
	GameState.new_game()


func _to_world(cell: Vector2i) -> Vector2:
	return Vector2(cell.x - cell.y, cell.x + cell.y) * Vector2(32.0, 16.0)


func _kind_count(props: Array[Dictionary], kind: ArenaDecor.Kind) -> int:
	var n := 0
	for p in props:
		if p.kind == kind:
			n += 1
	return n


func test_plan_places_the_requested_counts() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var props := ArenaDecor.plan({"tree": 5, "bush": 3, "path": 2}, GRID, _to_world, rng)
	assert_int(_kind_count(props, ArenaDecor.Kind.TREE)).is_equal(5)
	assert_int(_kind_count(props, ArenaDecor.Kind.BUSH)).is_equal(3)
	assert_int(_kind_count(props, ArenaDecor.Kind.PATH)).is_equal(2 * ArenaDecor.PATH_STEPS)


func test_trees_stay_in_the_edge_band() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var props := ArenaDecor.plan({"tree": 60}, GRID, func(c: Vector2i) -> Vector2: return Vector2(c) * 100.0, rng)
	for p in props:
		var pos: Vector2 = p.pos
		var cell := Vector2i(roundi(pos.x / 100.0), roundi(pos.y / 100.0))
		var edge := mini(mini(cell.x, cell.y), mini(GRID.x - 1 - cell.x, GRID.y - 1 - cell.y))
		assert_bool(edge < ArenaDecor.TREE_EDGE_BAND).is_true()


func test_unknown_kind_and_empty_counts_are_safe() -> void:
	var rng := RandomNumberGenerator.new()
	assert_int(ArenaDecor.plan({"nonsense": 4}, GRID, _to_world, rng).size()).is_equal(0)
	assert_int(ArenaDecor.plan({}, GRID, _to_world, rng).size()).is_equal(0)


func test_forest_has_a_decoration_set() -> void:
	var def := Content.area(&"forest")
	assert_bool(def.decorations.is_empty()).is_false()
	for key: Variant in def.decorations.keys():
		assert_bool(ArenaDecor.KIND_NAMES.has(StringName(str(key)))).is_true()


func test_arena_builds_decor_and_background() -> void:
	var arena := ARENA_SCENE.instantiate() as Arena
	add_child(arena)
	assert_int(arena.decor.props.size()).is_greater(0)
	assert_object(arena.background).is_not_null()
	assert_int(arena.background.layer).is_less(0)
	# Rebuilding re-rolls the props.
	arena.build(&"forest")
	assert_int(arena.decor.props.size()).is_greater(0)


func test_background_colours_come_from_the_palette_ramp() -> void:
	var top := Palette.background_band(&"forest", 0)
	var bottom := Palette.background_band(&"forest", Palette.BACKGROUND_BANDS - 1)
	assert_bool(top.is_equal_approx(bottom)).is_false()
	assert_bool(Palette.background_band(&"forest", 0).is_equal_approx(
			Palette.background_band(&"rift", 0))).is_false()


func test_tall_table() -> void:
	assert_bool(ArenaDecor.is_tall(ArenaDecor.Kind.TREE, 0)).is_true()
	assert_bool(ArenaDecor.is_tall(ArenaDecor.Kind.BUSH, 0)).is_true()
	# Every rock variant is flat: rocks always draw under the creatures.
	for variant in 8:
		assert_bool(ArenaDecor.is_tall(ArenaDecor.Kind.ROCK, variant)).is_false()
	assert_bool(ArenaDecor.is_tall(ArenaDecor.Kind.GRASS, 0)).is_false()
	assert_bool(ArenaDecor.is_tall(ArenaDecor.Kind.PATH, 0)).is_false()


func test_rocks_are_flat_and_do_not_block() -> void:
	var arena := ARENA_SCENE.instantiate() as Arena
	add_child(arena)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	arena.decor.rebuild(_def_with({"rock": 40, "tree": 5, "bush": 5, "grass": 10, "path": 1}),
			arena.cell_to_world, arena.board_polygon(), rng)
	var rocks := 0
	var tall := 0
	for prop in arena.decor.props:
		if ArenaDecor.is_tall(prop.kind, prop.variant):
			tall += 1
		elif prop.kind == ArenaDecor.Kind.ROCK:
			rocks += 1
			assert_bool(prop.has("blocked")).is_false()
	assert_int(rocks).is_greater(0)
	# Only tall props became nodes under Props.
	assert_int(arena.props.get_child_count()).is_equal(tall)


func _def_with(counts: Dictionary) -> AreaDef:
	var def := Content.area(&"forest").duplicate() as AreaDef
	def.decorations = counts
	return def


func test_path_patches_follow_iso_axes_and_overlap() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var props := ArenaDecor.plan({"path": 1}, GRID,
			func(c: Vector2i) -> Vector2: return Vector2((c.x - c.y) * 32.0, (c.x + c.y) * 16.0), rng)
	assert_int(props.size()).is_equal(ArenaDecor.PATH_STEPS)
	for p in props:
		assert_float(absf(ArenaDecor.path_angle(p.variant))).is_equal_approx(ArenaDecor.PATH_ANGLE, 0.001)
	# Patches are longer than the 36 px between neighbouring cells, so they overlap.
	assert_float(ArenaDecor.PATH_RADII.x * 2.0).is_greater(36.0)


func test_plan_keeps_free_tiles_for_the_cap() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var props := ArenaDecor.plan({"bush": 5000, "tree": 5000}, GRID, _to_world, rng)
	var blocked: Dictionary = {}
	for p in props:
		for c: Vector2i in p.get("blocked", []):
			blocked[c] = true
	assert_int(GRID.x * GRID.y - blocked.size()).is_greater_equal(
			StatMath.MAX_SPAWN_LIMIT * ArenaDecor.FREE_TILES_PER_ENEMY)


func test_spawner_never_picks_a_blocked_cell() -> void:
	var arena := ARENA_SCENE.instantiate() as Arena
	add_child(arena)
	var spawner := arena.get_node("Spawner") as Spawner
	spawner.active = false
	spawner.rng.seed = 11
	var blocked := arena.blocked_cells()
	assert_int(blocked.size()).is_greater(0)
	for i in 300:
		var pick := spawner.pick_free_cell(arena)
		assert_bool(blocked.has(pick[0])).is_false()
	for i in StatMath.BASE_SPAWN_LIMIT:
		var enemy := spawner.spawn()
		assert_object(enemy).is_not_null()
		assert_bool(blocked.has(enemy.cell)).is_false()
	assert_int(spawner.enemies().size()).is_equal(StatMath.BASE_SPAWN_LIMIT)


func test_tall_props_are_y_sorted_with_units_and_flat_are_not() -> void:
	var arena := ARENA_SCENE.instantiate() as Arena
	add_child(arena)
	var solid := 0
	for prop in arena.decor.props:
		if ArenaDecor.is_tall(prop.kind, prop.variant):
			solid += 1
	assert_int(solid).is_greater(0)
	assert_int(arena.props.get_child_count()).is_equal(solid)
	# Same y-sorted parent as Team and Spawner, which hold the units and enemies.
	assert_object(arena.props.get_parent()).is_same(arena.team.get_parent())
	assert_bool(arena.props.y_sort_enabled).is_true()
	assert_bool(arena.team.y_sort_enabled).is_true()
	assert_bool(arena.get_node("Spawner").y_sort_enabled).is_true()
	assert_bool(arena.y_sort_enabled).is_true()
	# Flat props are drawn by the ground-level Decor node, not as y-sorted children.
	assert_bool(arena.decor.get_parent() == arena.props).is_false()
	assert_bool(arena.decor.y_sort_enabled).is_false()
	assert_int(arena.decor.z_index).is_less(0)


func test_every_footprint_lies_inside_the_board_over_many_seeds() -> void:
	var arena := ARENA_SCENE.instantiate() as Arena
	add_child(arena)
	var board := arena.board_polygon()
	var def := Content.area(&"forest")
	# A crowded set, to push props toward all four edges.
	var counts := {"tree": 80, "bush": 40, "rock": 40, "grass": 40, "flower": 40, "path": 4}
	for seed_value in 40:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var props := ArenaDecor.plan(counts, def.grid_size, arena.cell_to_world, rng, -1, board)
		assert_int(props.size()).is_greater(0)
		for p in props:
			assert_bool(ArenaDecor.footprint_inside(p.kind, p.pos, p.variant, board)).is_true()


func test_forest_counts_are_sparse() -> void:
	var def := Content.area(&"forest")
	assert_int(def.decorations["tree"]).is_less_equal(8)
	assert_int(def.decorations["bush"]).is_less_equal(6)
	var total := 0
	for key: Variant in def.decorations.keys():
		total += int(def.decorations[key])
	assert_int(total).is_less_equal(40)


func _iso(c: Vector2i) -> Vector2:
	return Vector2((c.x - c.y) * 32.0, (c.x + c.y) * 16.0)


func test_path_patches_stay_on_the_walk_axis() -> void:
	for seed_value in 30:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		for p in ArenaDecor.plan({"path": 1}, GRID, _iso, rng):
			var axis := Vector2(-2.0, 1.0) if (p.variant >> 8) & 1 == 1 else Vector2(2.0, 1.0)
			var offset: Vector2 = p.pos - _iso(p.cell)
			assert_float(absf(offset.normalized().cross(axis.normalized())) * offset.length()).is_less(0.01)
			assert_float(offset.length()).is_less_equal(ArenaDecor.PATH_JITTER + 0.01)


func test_paths_never_repeat_a_cell_even_at_edges() -> void:
	for grid in [Vector2i(16, 16), Vector2i(3, 3), Vector2i(2, 8)]:
		for seed_value in 60:
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_value
			var seen: Dictionary = {}
			var props := ArenaDecor.plan({"path": 1}, grid, _iso, rng)
			assert_int(props.size()).is_greater(0)
			assert_int(props.size()).is_less_equal(ArenaDecor.PATH_STEPS)
			for p in props:
				assert_bool(seen.has(p.cell)).is_false()
				seen[p.cell] = true
				assert_bool(p.cell.x >= 0 and p.cell.y >= 0 and p.cell.x < grid.x and p.cell.y < grid.y).is_true()


func test_a_path_next_to_an_edge_keeps_going() -> void:
	# On a 16x16 grid most walks fill PATH_STEPS; at least some must reach it from edge starts.
	var full := 0
	for seed_value in 60:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		if ArenaDecor.plan({"path": 1}, GRID, _iso, rng).size() == ArenaDecor.PATH_STEPS:
			full += 1
	assert_int(full).is_greater(40)


func test_no_free_cell_lies_inside_a_tall_props_drawn_bounds() -> void:
	var arena := ARENA_SCENE.instantiate() as Arena
	add_child(arena)
	var def := Content.area(&"forest")
	for seed_value in 10:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		arena.decor.rebuild(_def_with({"tree": 12, "bush": 8}), arena.cell_to_world, arena.board_polygon(), rng)
		var blocked := arena.blocked_cells()
		assert_int(def.grid_size.x * def.grid_size.y - blocked.size()).is_greater_equal(
				StatMath.MAX_SPAWN_LIMIT * ArenaDecor.FREE_TILES_PER_ENEMY)
		for prop in arena.decor.props:
			if not ArenaDecor.is_tall(prop.kind, prop.variant):
				continue
			var bounds := ArenaDecor.drawn_bounds(prop.kind, prop.variant)
			bounds.position += prop.pos as Vector2
			for cell in arena.tile_cells():
				if bounds.has_point(arena.cell_to_world(cell)):
					assert_bool(blocked.has(cell)).is_true()


func test_footprints_cover_the_drawn_width_of_tall_props() -> void:
	for kind in [ArenaDecor.Kind.TREE, ArenaDecor.Kind.BUSH]:
		for variant in 4:
			var bounds := ArenaDecor.drawn_bounds(kind, variant)
			var fp := ArenaDecor.footprint(kind, variant)
			var offset: Vector2 = fp.offset
			var radii: Vector2 = fp.radii
			# The drawing's bounds include the shadow, so the footprint must reach its width.
			assert_float(offset.x - radii.x).is_less_equal(bounds.position.x + 0.01)
			assert_float(offset.x + radii.x).is_greater_equal(bounds.end.x - 0.01)
