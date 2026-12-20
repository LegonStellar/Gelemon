extends GdUnitTestSuite
## P2-13: enemies stand with their whole shadow on the tiles, and every y-sorted arena thing
## (team units, enemies, tall props) sorts by the bottom of its shadow.

const ARENA_SCENE := preload("res://scenes/arena/arena.tscn")
## Same tolerance as the P2-10 board tests: a point on the edge counts as on the board.
const EDGE_TOLERANCE := 0.01
## A creature size whose shadow (1.8 x 0.9 x 22 = 36 px half width) does not fit a corner tile.
const BIG_SIZE := 1.8


func before_test() -> void:
	GameState.new_game()


func _arena() -> Arena:
	var arena: Arena = auto_free(ARENA_SCENE.instantiate())
	add_child(arena)
	arena.team.follow_cursor = false
	arena.spawner.active = false
	return arena


func _on_board(board: PackedVector2Array, pos: Vector2) -> bool:
	if Geometry2D.is_point_in_polygon(pos, board):
		return true
	for i in board.size():
		var p := Geometry2D.get_closest_point_to_segment(pos, board[i], board[(i + 1) % board.size()])
		if p.distance_to(pos) < EDGE_TOLERANCE:
			return true
	return false


func _assert_shadow_on_board(enemy: Enemy, board: PackedVector2Array) -> void:
	for point in enemy.shadow_outline():
		assert_bool(_on_board(board, enemy.global_position + point)) \
				.override_failure_message("%s on %s: shadow point %s is off the board" % [
					enemy.creature.id, enemy.cell, enemy.global_position + point]) \
				.is_true()


## The largest creature of the area (its shadow is the hardest to fit).
func _largest_creature() -> CreatureDef:
	var best: CreatureDef = null
	for def in Content.spawn_pool(GameState.current_area):
		if best == null or CreatureView.body_radius(def) > CreatureView.body_radius(best):
			best = def
	return best


# --- Problem 1: spawns -------------------------------------------------------------------


func test_spawned_enemy_shadows_lie_on_the_board_over_many_seeds() -> void:
	var arena := _arena()
	var board := arena.board_polygon()
	var spawner := arena.spawner
	for seed_value in 40:
		spawner.clear()
		spawner.rng.seed = seed_value
		for i in StatMath.BASE_SPAWN_LIMIT:
			spawner.spawn()
		assert_int(spawner.enemies().size()).is_equal(StatMath.BASE_SPAWN_LIMIT)
		for enemy in spawner.enemies():
			_assert_shadow_on_board(enemy, board)


func test_every_cell_fits_every_creature_shadow() -> void:
	# Edge and corner cells included, for every creature of the area.
	var arena := _arena()
	var board := arena.board_polygon()
	for def in Content.spawn_pool(GameState.current_area):
		for cell in arena.tile_cells():
			# Area 1's creatures fit on every cell, corners included, with no cell skipped.
			assert_bool(Spawner.shadow_fits(def, arena.cell_to_world(cell), board)).is_true()
			var pos := Spawner.spawn_position(def, arena.cell_to_world(cell))
			for point in CreatureView.shadow_outline(def):
				assert_bool(_on_board(board, pos + point)).is_true()


func test_enemy_shadow_is_centred_on_an_inner_tile() -> void:
	var arena := _arena()
	var def := _largest_creature()
	var cell := Content.area(GameState.current_area).grid_size / 2
	var enemy := arena.spawner.add_enemy(def, false, cell)
	var shadow_centre := enemy.global_position + CreatureView.shadow_center(def)
	assert_vector(shadow_centre).is_equal_approx(arena.cell_to_world(cell), Vector2(0.001, 0.001))
	# The body sits above the tile by SHADOW_OFFSET radii.
	assert_float(arena.cell_to_world(cell).y - enemy.global_position.y) \
			.is_equal_approx(CreatureView.body_radius(def) * CreatureView.SHADOW_OFFSET, 0.001)


func _big_creature() -> CreatureDef:
	var def := _largest_creature().duplicate() as CreatureDef
	def.recipe = def.recipe.duplicate() as CreatureRecipe
	def.recipe.size = BIG_SIZE
	return def


func test_big_creature_skips_the_bottom_corner_cell() -> void:
	var arena := _arena()
	var board := arena.board_polygon()
	var def := _big_creature()
	var grid := Content.area(GameState.current_area).grid_size
	# The lowest cell on screen is the bottom corner of the diamond.
	var bottom := Vector2i.ZERO
	for cell in arena.tile_cells():
		if arena.cell_to_world(cell).y > arena.cell_to_world(bottom).y:
			bottom = cell
	assert_vector(Vector2(bottom)).is_equal(Vector2(grid - Vector2i.ONE))
	assert_bool(Spawner.shadow_fits(def, arena.cell_to_world(bottom), board)).is_false()
	# Inner cells still fit, so the creature is not left without a cell.
	assert_bool(Spawner.shadow_fits(def, arena.cell_to_world(grid / 2), board)).is_true()
	for i in 200:
		var pick := arena.spawner.pick_free_cell(arena, def)
		assert_int(pick.size()).is_equal(1)
		assert_vector(Vector2(pick[0])).is_not_equal(Vector2(bottom))


func test_big_creatures_stand_on_their_own_free_cell_over_many_seeds() -> void:
	# Decorations on (the arena scene builds the area's set), the spawn cap of size-1.8
	# creatures placed the way spawn() does it.
	var arena := _arena()
	var board := arena.board_polygon()
	var spawner := arena.spawner
	var def := _big_creature()
	for seed_value in 40:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		arena.decor.rebuild(Content.area(GameState.current_area), arena.cell_to_world, board, rng)
		var blocked := arena.blocked_cells()
		spawner.clear()
		spawner.rng.seed = seed_value
		for i in StatMath.BASE_SPAWN_LIMIT:
			var pick := spawner.pick_free_cell(arena, def)
			assert_int(pick.size()).is_equal(1)
			spawner.add_enemy(def, false, pick[0])
		var seen: Dictionary = {}
		for enemy in spawner.enemies():
			_assert_shadow_on_board(enemy, board)
			assert_bool(blocked.has(enemy.cell)).is_false()
			assert_bool(seen.has(enemy.cell)).is_false()
			seen[enemy.cell] = true
			# It stands on the cell it is recorded on: its shadow centre is that cell's centre.
			var shadow_centre := enemy.global_position + CreatureView.shadow_center(def)
			assert_vector(Vector2(arena.world_to_cell(shadow_centre))).is_equal(Vector2(enemy.cell))
			assert_vector(shadow_centre).is_equal_approx(arena.cell_to_world(enemy.cell), Vector2(0.001, 0.001))


# --- Problem 2: draw order ---------------------------------------------------------------


## True when `node` sorts in the arena's y-sort: every ancestor up to the arena is y-sorted,
## so it is flattened into one list with the other creatures and props.
func _sorts_in_arena(node: Node2D, arena: Arena) -> bool:
	var parent := node.get_parent()
	while parent != arena:
		if parent == null or not (parent as CanvasItem).y_sort_enabled:
			return false
		parent = parent.get_parent()
	return arena.y_sort_enabled


func _lowest_y(points: PackedVector2Array) -> float:
	var low := -INF
	for p in points:
		low = maxf(low, p.y)
	return low


func _a_tree(arena: Arena) -> DecorProp:
	for child in arena.props.get_children():
		if child is DecorProp and child._kind == ArenaDecor.Kind.TREE:
			return child
	return null


func test_creature_sort_origin_is_the_bottom_of_its_shadow() -> void:
	var arena := _arena()
	var enemy := arena.spawner.add_enemy(_largest_creature(), false, Vector2i(3, 3))
	var unit := arena.team.units()[0]
	var creatures: Array[Node2D] = [enemy, unit]
	for creature in creatures:
		var origin: Node2D = creature.call(&"sort_origin")
		assert_bool(_sorts_in_arena(origin, arena)).is_true()
		var shadow: PackedVector2Array = creature.call(&"shadow_outline")
		assert_float(origin.global_position.y) \
				.is_equal_approx(creature.global_position.y + _lowest_y(shadow), 0.01)
		assert_vector(origin.global_position).is_equal_approx(creature.call(&"ground_point"), Vector2(0.001, 0.001))
		# The body is still drawn around the creature's position.
		var view: CreatureView = creature.get(&"view")
		assert_vector(view.global_position).is_equal_approx(creature.global_position, Vector2(0.001, 0.001))


func test_tall_prop_sort_origin_is_the_bottom_of_its_shadow() -> void:
	var arena := _arena()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var def := Content.area(GameState.current_area).duplicate() as AreaDef
	def.decorations = {"tree": 6, "bush": 6}
	arena.decor.rebuild(def, arena.cell_to_world, arena.board_polygon(), rng)
	var nodes: Array[DecorProp] = []
	for child in arena.props.get_children():
		if child is DecorProp:
			nodes.append(child)
	var tall: Array[Dictionary] = []
	for prop in arena.decor.props:
		if ArenaDecor.is_tall(prop.kind, prop.variant):
			tall.append(prop)
	assert_int(nodes.size()).is_equal(tall.size())
	for i in tall.size():
		var prop := tall[i]
		var node := nodes[i]
		assert_bool(_sorts_in_arena(node, arena)).is_true()
		var fp := ArenaDecor.footprint(prop.kind, prop.variant)
		var lowest: float = (prop.pos as Vector2).y + (fp.offset as Vector2).y + (fp.radii as Vector2).y
		assert_float(node.global_position.y).is_equal_approx(lowest, 0.01)
		assert_vector(node.base_position()).is_equal_approx(prop.pos, Vector2(0.001, 0.001))


func test_lower_shadow_bottom_draws_in_front_of_a_tree() -> void:
	var arena := _arena()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var def := Content.area(GameState.current_area).duplicate() as AreaDef
	def.decorations = {"tree": 3}
	arena.decor.rebuild(def, arena.cell_to_world, arena.board_polygon(), rng)
	var tree := _a_tree(arena)
	assert_object(tree).is_not_null()
	var tree_ground := tree.global_position
	var enemy := arena.spawner.add_enemy(_largest_creature(), false, Vector2i(3, 3))
	var unit := arena.team.units()[0]
	var creatures: Array[Node2D] = [enemy, unit]
	for creature in creatures:
		var to_ground: Vector2 = (creature.call(&"ground_point") as Vector2) - creature.global_position
		# Shadow bottom 1 px below the tree's: in front (higher sort y).
		creature.global_position = tree_ground - to_ground + Vector2(0.0, 1.0)
		var origin: Node2D = creature.call(&"sort_origin")
		assert_float(origin.global_position.y).is_greater(tree.global_position.y)
		# 1 px above: behind. The body centre is far above the tree's base either way, so the
		# old origin (the body centre) would have put it behind in both cases.
		creature.global_position = tree_ground - to_ground - Vector2(0.0, 1.0)
		assert_float(origin.global_position.y).is_less(tree.global_position.y)
		assert_float(creature.global_position.y).is_less(tree.base_position().y)
