extends GdUnitTestSuite
## P2-5: defeat flow (GameState.on_enemy_defeated, material drop, enemy removal),
## plus the arena draw order and a real Enemy fought by a real TeamUnit.

const ARENA_SCENE := preload("res://scenes/arena/arena.tscn")


func before_test() -> void:
	GameState.new_game()


func _arena() -> Arena:
	var arena: Arena = auto_free(ARENA_SCENE.instantiate())
	add_child(arena)
	arena.spawner.active = false
	arena.spawner.rng.seed = 11
	arena.team.follow_cursor = false
	return arena


## Places `creature_id` on a free tile of the arena.
func _enemy(arena: Arena, creature_id: StringName, rainbow: bool = false) -> Enemy:
	var cell: Vector2i = arena.spawner.pick_free_cell(arena)[0]
	return arena.spawner.add_enemy(Content.creature(creature_id), rainbow, cell)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _drop_material(creature_id: StringName) -> StringName:
	var def := Content.creature(creature_id)
	return Content.area(def.area_id).material_ids[def.tier]


func test_lethal_hit_hands_the_defeat_to_game_state() -> void:
	var arena := _arena()
	var enemy := _enemy(arena, &"glowcap")
	var material := _drop_material(&"glowcap")
	assert_bool(GameState.is_unlocked(&"glowcap")).is_false()
	var seen := {"bus": 0, "spawner": 0}
	var on_bus := func(id: StringName, _r: bool) -> void:
		if id == &"glowcap":
			seen.bus += 1
	EventBus.enemy_defeated.connect(on_bus)
	arena.spawner.enemy_defeated.connect(func(_e: Enemy) -> void: seen.spawner += 1)
	enemy.take_hit(enemy.max_hp * 0.5)
	assert_int(seen.bus).is_equal(0)
	enemy.take_hit(enemy.max_hp)
	# Hits on an enemy that is already down count for nothing.
	enemy.take_hit(enemy.max_hp)
	EventBus.enemy_defeated.disconnect(on_bus)
	assert_int(seen.bus).is_equal(1)
	assert_int(seen.spawner).is_equal(1)
	assert_bool(GameState.is_unlocked(&"glowcap")).is_true()
	assert_bool(GameState.is_rainbow(&"glowcap")).is_false()
	assert_int(GameState.material_count(material)).is_equal(1)
	assert_bool(enemy.is_alive()).is_false()


func test_rainbow_defeat_makes_creature_rainbow() -> void:
	var arena := _arena()
	var enemy := _enemy(arena, &"glowcap", true)
	enemy.take_hit(enemy.max_hp)
	assert_bool(GameState.is_rainbow(&"glowcap")).is_true()


func test_defeated_enemy_pops_then_is_removed_and_frees_its_tile() -> void:
	var arena := _arena()
	var enemy := _enemy(arena, &"mossling")
	enemy.take_hit(enemy.max_hp)
	# Still there (not alive, not targetable) while the pop plays; keeps its tile.
	assert_bool(is_instance_valid(enemy)).is_true()
	assert_bool(enemy.view.is_defeated()).is_true()
	assert_bool(TeamTargets.is_valid(enemy)).is_false()
	assert_int(arena.spawner.enemies().size()).is_equal(1)
	await _wait(CreatureView.DEFEAT_GROW_TIME + CreatureView.DEFEAT_SHRINK_TIME + 0.15)
	assert_bool(is_instance_valid(enemy)).is_false()
	assert_int(arena.spawner.enemies().size()).is_equal(0)


func test_defeat_spawns_a_drop_of_the_gained_material() -> void:
	var arena := _arena()
	var enemy := _enemy(arena, &"glowcap")
	var at := enemy.global_position
	enemy.take_hit(enemy.max_hp)
	var drops := arena.spawner.drops()
	assert_int(drops.size()).is_equal(1)
	assert_str(String(drops[0].material_id)).is_equal(String(_drop_material(&"glowcap")))
	assert_int(drops[0].amount).is_equal(1)
	assert_object(drops[0].view.material_def).is_same(Content.material(_drop_material(&"glowcap")))
	assert_vector(drops[0].global_position).is_equal_approx(at, Vector2.ONE)
	# Drops draw above enemies and units.
	assert_bool(drops[0].get_parent().z_index > 0).is_true()


func test_drop_flies_to_its_counter_and_is_collected() -> void:
	var arena := _arena()
	arena.team.place_at(arena.world_bounds().get_center())
	var enemy := _enemy(arena, &"mossling")
	enemy.take_hit(enemy.max_hp)
	var drop: MaterialDrop = arena.spawner.drops()[0]
	var got := {"id": &"", "amount": 0, "pos": Vector2.ZERO}
	drop.collected.connect(func(id: StringName, amount: int) -> void:
		got.id = id
		got.amount = amount
		got.pos = drop.global_position)
	await _wait(MaterialDrop.total_time() + 0.2)
	assert_str(String(got.id)).is_equal(String(_drop_material(&"mossling")))
	assert_int(got.amount).is_equal(1)
	assert_vector(got.pos).is_equal_approx(arena.hud.counter_world_position(got.id), Vector2(1.0, 1.0))
	assert_bool(is_instance_valid(drop)).is_false()
	assert_int(arena.spawner.drops().size()).is_equal(0)


func test_clear_removes_drops_and_dying_enemies() -> void:
	var arena := _arena()
	var enemy := _enemy(arena, &"mossling")
	enemy.take_hit(enemy.max_hp)
	assert_int(arena.spawner.drops().size()).is_equal(1)
	EventBus.game_loaded.emit()
	assert_int(arena.spawner.drops().size()).is_equal(0)
	assert_int(arena.spawner.enemies().size()).is_equal(0)


func test_non_lethal_hit_flashes_the_view() -> void:
	var arena := _arena()
	var enemy := _enemy(arena, &"mossling")
	enemy.take_hit(enemy.max_hp * 0.1)
	var mat := enemy.view.material as ShaderMaterial
	assert_float(float(mat.get_shader_parameter("flash"))).is_greater(0.0)
	assert_bool(enemy.view.is_defeated()).is_false()


# --- Integration: real Enemy vs real TeamUnit ---

func test_team_unit_defeats_a_real_enemy() -> void:
	var arena := _arena()
	arena.team.place_at(arena.world_bounds().get_center())
	var unit: TeamUnit = arena.team.units()[0]
	var enemy := _enemy(arena, &"glowcap")
	# Stand the enemy right next to the unit, inside its range.
	enemy.global_position = unit.global_position + Vector2(unit.attack_range * 0.5, 0.0)
	enemy.max_hp = unit.damage * 2.5
	enemy.hp = enemy.max_hp
	var material := _drop_material(&"glowcap")
	var frames := 0
	while is_instance_valid(enemy) and frames < 600:
		await get_tree().physics_frame
		frames += 1
	assert_bool(is_instance_valid(enemy)).is_false()
	assert_bool(GameState.is_unlocked(&"glowcap")).is_true()
	assert_int(GameState.material_count(material)).is_equal(1)
	assert_int(arena.spawner.enemies().size()).is_equal(0)


# --- Draw order and load ---

func test_enemies_and_units_sort_by_height_together() -> void:
	var arena := _arena()
	assert_bool(arena.y_sort_enabled).is_true()
	assert_bool(arena.team.y_sort_enabled).is_true()
	assert_bool(arena.spawner.y_sort_enabled).is_true()
	assert_bool(arena.team.get_node("Units").y_sort_enabled).is_true()
	# Same z for units and enemies so they share one sort; ground below, effects above.
	var unit: TeamUnit = arena.team.units()[0]
	var enemy := _enemy(arena, &"mossling")
	assert_int(_z(unit)).is_equal(_z(enemy))
	assert_bool(_z(arena.ground) < _z(enemy)).is_true()
	assert_bool(_z(arena.team.effects_layer()) > _z(enemy)).is_true()


## Effective z_index of a canvas item (sum of relative z up to the root).
func _z(item: CanvasItem) -> int:
	var z := 0
	var node: Node = item
	while node is CanvasItem:
		var ci := node as CanvasItem
		z += ci.z_index
		if not ci.z_as_relative:
			break
		node = node.get_parent()
	return z


func test_game_loaded_same_area_clears_shots_and_rings() -> void:
	var arena := _arena()
	var shot := Projectile.new()
	arena.team.effects_layer().add_child(shot)
	shot.setup(Vector2.ZERO, Vector2.RIGHT, 1.0, 100.0, &"forest")
	arena.team.effects_layer().add_child(PulseView.new())
	EventBus.game_loaded.emit()
	assert_int(arena.team.effects_layer().get_child_count()).is_equal(0)


func test_every_material_icon_shape_has_an_outline() -> void:
	for shape: int in MaterialDef.IconShape.values():
		var pts := MaterialView.shape_points(shape as MaterialDef.IconShape, MaterialView.RADIUS)
		assert_int(pts.size()).is_greater_equal(3)
		for p in pts:
			assert_float(p.length()).is_less_equal(MaterialView.RADIUS * 1.2)
