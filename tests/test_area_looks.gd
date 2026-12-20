extends GdUnitTestSuite
## P4-9: every area has its own decoration kinds and its own drawn background.

const ARENA_SCENE := preload("res://scenes/arena/arena.tscn")
const GRID := Vector2i(16, 16)
## Solid kinds added in P4-9, by area.
const SOLID_BY_AREA: Dictionary[StringName, Array] = {
	&"lagoon": [ArenaDecor.Kind.REED, ArenaDecor.Kind.CORAL],
	&"desert": [ArenaDecor.Kind.CACTUS],
	&"volcano": [ArenaDecor.Kind.PILLAR, ArenaDecor.Kind.CHARRED],
	&"frost": [ArenaDecor.Kind.ICE, ArenaDecor.Kind.PINE],
	&"rift": [ArenaDecor.Kind.CRYSTAL, ArenaDecor.Kind.SHARD],
}


func before_test() -> void:
	GameState.new_game()


func _to_world(cell: Vector2i) -> Vector2:
	return Vector2(cell.x - cell.y, cell.x + cell.y) * Vector2(32.0, 16.0)


func test_every_area_kind_is_known() -> void:
	for def in Content.areas_in_order():
		assert_bool(def.decorations.is_empty()).is_false()
		for key: Variant in def.decorations.keys():
			assert_bool(ArenaDecor.KIND_NAMES.has(StringName(str(key)))).is_true()
			assert_int(int(def.decorations[key])).is_greater(0)


func test_every_kind_has_a_name_and_a_footprint() -> void:
	for kind: ArenaDecor.Kind in ArenaDecor.Kind.values():
		assert_bool(ArenaDecor.KIND_NAMES.values().has(kind)).is_true()
		for variant in 8:
			var fp := ArenaDecor.footprint(kind, variant)
			assert_float((fp.radii as Vector2).x).is_greater(0.0)


func test_areas_do_not_share_their_signature_kinds() -> void:
	# Each non-forest area lists at least 3 kinds that no other area lists.
	var seen: Dictionary = {}
	for def in Content.areas_in_order():
		for key: Variant in def.decorations.keys():
			var name := StringName(str(key))
			seen[name] = (seen.get(name, []) as Array) + [def.id]
	for def in Content.areas_in_order():
		var own := 0
		for key: Variant in def.decorations.keys():
			if (seen[StringName(str(key))] as Array).size() == 1:
				own += 1
		assert_int(own).is_greater_equal(3)


func test_solid_kinds_are_tall_and_flat_kinds_are_not() -> void:
	for area_id: StringName in SOLID_BY_AREA:
		for kind: ArenaDecor.Kind in SOLID_BY_AREA[area_id]:
			assert_bool(ArenaDecor.is_tall(kind, 0)).is_true()
	for kind: ArenaDecor.Kind in [ArenaDecor.Kind.LILY, ArenaDecor.Kind.SHELL, ArenaDecor.Kind.BONES,
			ArenaDecor.Kind.DUNE, ArenaDecor.Kind.CRACKS, ArenaDecor.Kind.ICEPATCH,
			ArenaDecor.Kind.DRIFT, ArenaDecor.Kind.GLOWCRACK, ArenaDecor.Kind.MUSHROOM]:
		assert_bool(ArenaDecor.is_tall(kind, 0)).is_false()


func test_solid_kinds_block_their_tiles() -> void:
	var kinds: Array = [ArenaDecor.Kind.WATER, ArenaDecor.Kind.LAVA]
	for area_id: StringName in SOLID_BY_AREA:
		kinds.append_array(SOLID_BY_AREA[area_id])
	for kind: ArenaDecor.Kind in kinds:
		var name: StringName = ArenaDecor.KIND_NAMES.find_key(kind)
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		var props := ArenaDecor.plan({name: 3}, GRID, _to_world, rng)
		assert_int(props.size()).is_greater(0)
		for prop in props:
			assert_bool(prop.has("blocked")).is_true()
			assert_bool((prop.blocked as Array).has(prop.cell)).is_true()


func test_pools_block_but_are_drawn_flat_under_units() -> void:
	var arena := ARENA_SCENE.instantiate() as Arena
	add_child(arena)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	for kind: ArenaDecor.Kind in [ArenaDecor.Kind.WATER, ArenaDecor.Kind.LAVA]:
		assert_bool(ArenaDecor.is_tall(kind, 0)).is_false()
		assert_bool(ArenaDecor.blocks(kind, 0)).is_true()
		var def := Content.area(&"forest").duplicate() as AreaDef
		def.decorations = {ArenaDecor.KIND_NAMES.find_key(kind): 2}
		arena.decor.rebuild(def, arena.cell_to_world, arena.board_polygon(), rng)
		var pools := 0
		for prop in arena.decor.props:
			if prop.kind == kind:
				pools += 1
				assert_bool(prop.has("blocked")).is_true()
		assert_int(pools).is_greater(0)
		# Flat: drawn by the decor node under the units, so no y-sorted DecorProp for them.
		assert_int(arena.props.get_child_count()).is_equal(0)
		assert_int(arena.blocked_cells().size()).is_greater(0)


func test_solid_props_never_share_a_covered_cell() -> void:
	for def in Content.areas_in_order():
		for seed_value in 8:
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_value
			var props := ArenaDecor.plan(def.decorations, def.grid_size, _to_world, rng)
			var seen: Dictionary = {}
			for prop in props:
				for c: Vector2i in prop.get("blocked", []):
					assert_bool(seen.has(c)).is_false()
					seen[c] = true


func test_lava_river_blocks_every_tile_it_covers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var props := ArenaDecor.plan({"lava": 1}, GRID, _to_world, rng)
	assert_int(props.size()).is_equal(1)
	var prop := props[0]
	var bounds := ArenaDecor.drawn_bounds(prop.kind, prop.variant)
	bounds.position += prop.pos as Vector2
	var inside := 0
	for y in GRID.y:
		for x in GRID.x:
			if bounds.has_point(_to_world(Vector2i(x, y))):
				inside += 1
				assert_bool((prop.blocked as Array).has(Vector2i(x, y))).is_true()
	# A river is more than one tile.
	assert_int(inside).is_greater(1)
	# It is longer than a path oval, and its whole shadow lies on a board that holds it.
	assert_float(ArenaDecor.footprint(ArenaDecor.Kind.LAVA, 0).radii.x).is_greater(ArenaDecor.PATH_RADII.x * 1.3)
	assert_float(bounds.size.x).is_greater(ArenaDecor.PATH_RADII.x * 2.0)


func test_flat_area_kinds_never_block() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var props := ArenaDecor.plan({"cracks": 3, "dune": 3, "lily": 3, "icepatch": 3, "glowcrack": 3,
			"vent": 2, "bones": 2}, GRID, _to_world, rng)
	assert_int(props.size()).is_greater(0)
	for prop in props:
		assert_bool(prop.has("blocked")).is_false()


func test_every_area_leaves_room_for_the_spawn_cap() -> void:
	for def in Content.areas_in_order():
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		var props := ArenaDecor.plan(def.decorations, def.grid_size, _to_world, rng)
		var blocked: Dictionary = {}
		for prop in props:
			for c: Vector2i in prop.get("blocked", []):
				blocked[c] = true
		assert_int(blocked.size()).is_less_equal(ArenaDecor.max_blocked(def.grid_size))


func test_each_area_names_a_background_that_exists() -> void:
	var styles: Dictionary = {}
	for def in Content.areas_in_order():
		assert_bool(ArenaBackground.STYLES.has(def.background)).is_true()
		styles[def.background] = true
	# Six areas, six different backgrounds.
	assert_int(styles.size()).is_equal(Content.areas_in_order().size())


func test_the_arena_loads_each_areas_background() -> void:
	var arena := ARENA_SCENE.instantiate() as Arena
	add_child(arena)
	for def in Content.areas_in_order():
		arena.build(def.id)
		assert_str(String(arena.background.style)).is_equal(String(def.background))
		assert_str(String(arena.background.ramp_name)).is_equal(String(def.tile_ramp))
		# Every area builds props with its own kinds.
		assert_int(arena.decor.props.size()).is_greater(0)


func test_every_kind_and_background_style_draws() -> void:
	var decor := ArenaDecor.new()
	var canvas := Control.new()
	canvas.size = Vector2(400.0, 300.0)
	var drawn: Array[int] = [0]
	canvas.draw.connect(func() -> void:
		for kind: ArenaDecor.Kind in ArenaDecor.Kind.values():
			for variant in [0, 1, 257]:
				decor.draw_prop(canvas, kind, Vector2(200.0, 200.0), variant)
				drawn[0] += 1)
	add_child(canvas)
	var bg := ArenaBackground.new()
	add_child(bg)
	await await_idle_frame()
	assert_int(drawn[0]).is_equal(ArenaDecor.Kind.size() * 3)
	for style in ArenaBackground.STYLES:
		bg.style = style
		await await_idle_frame()
	assert_bool(is_instance_valid(bg)).is_true()
	decor.free()
	canvas.queue_free()
	bg.queue_free()
