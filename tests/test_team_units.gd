extends GdUnitTestSuite

const ARENA_SCENE := preload("res://scenes/arena/arena.tscn")


class FakeEnemy extends Node2D:
	var hits: Array[float] = []
	var alive: bool = true

	func take_hit(damage: float) -> void:
		hits.append(damage)

	func is_alive() -> bool:
		return alive


func before_test() -> void:
	GameState.new_game()


func _enemy(pos: Vector2) -> FakeEnemy:
	var enemy: FakeEnemy = auto_free(FakeEnemy.new())
	add_child(enemy)
	enemy.add_to_group(Arena.ENEMY_GROUP)
	enemy.global_position = pos
	return enemy


func _enemies(list: Array) -> Array[Node2D]:
	var out: Array[Node2D] = []
	for e in list:
		out.append(e)
	return out


## A unit of `creature_id` at `pos`, with its own effects node. Not processing, so tests step it.
func _unit(creature_id: StringName, pos: Vector2) -> TeamUnit:
	GameState.unlock_creature(creature_id)
	var effects: Node2D = auto_free(Node2D.new())
	add_child(effects)
	var unit: TeamUnit = auto_free(TeamUnit.new())
	unit.setup(creature_id)
	unit.effects_parent = effects
	add_child(unit)
	unit.set_physics_process(false)
	unit.global_position = pos
	unit.goal = pos
	return unit


func _projectiles(unit: TeamUnit) -> Array[Projectile]:
	var out: Array[Projectile] = []
	for child in unit.effects_parent.get_children():
		if child is Projectile:
			out.append(child)
	return out


func _style_of(creature_id: StringName) -> CreatureDef.AttackStyle:
	return Content.creature(creature_id).attack_style


# --- StatMath helpers ---

func test_shot_interval_is_inverse_fire_rate() -> void:
	assert_float(StatMath.shot_interval(2.0)).is_equal_approx(0.5, 0.0001)
	assert_float(StatMath.shot_interval(0.0)).is_equal_approx(1.0 / StatMath.MIN_FIRE_RATE, 0.0001)


func test_spread_angles_are_even_and_centred() -> void:
	var angles := StatMath.spread_angles(3, 1.0)
	assert_int(angles.size()).is_equal(3)
	assert_float(angles[0]).is_equal_approx(-0.5, 0.0001)
	assert_float(angles[1]).is_equal_approx(0.0, 0.0001)
	assert_float(angles[2]).is_equal_approx(0.5, 0.0001)
	assert_array(StatMath.spread_angles(1, 1.0)).is_equal([0.0])


# --- Targeting ---

func test_nearest_picks_closest_enemy_in_range() -> void:
	var near := _enemy(Vector2(50, 0))
	var far := _enemy(Vector2(100, 0))
	var out_of_range := _enemy(Vector2(500, 0))
	var list := _enemies([far, out_of_range, near])
	assert_object(TeamTargets.nearest(Vector2.ZERO, 200.0, list)).is_same(near)
	assert_object(TeamTargets.nearest(Vector2(480, 0), 200.0, list)).is_same(out_of_range)
	assert_object(TeamTargets.nearest(Vector2(0, 1000), 200.0, list)).is_null()


func test_dead_enemies_are_not_targets() -> void:
	var near := _enemy(Vector2(50, 0))
	var far := _enemy(Vector2(100, 0))
	near.alive = false
	assert_object(TeamTargets.nearest(Vector2.ZERO, 200.0, _enemies([near, far]))).is_same(far)
	assert_array(TeamTargets.enemies(self)).not_contains([near])
	assert_array(TeamTargets.enemies(self)).contains([far])


# --- Attacks ---

func test_unit_uses_stats_from_stats_autoload() -> void:
	var unit := _unit(&"mossling", Vector2.ZERO)
	assert_float(unit.damage).is_equal_approx(Stats.team_stat(&"mossling", &"damage"), 0.0001)
	assert_float(unit.attack_range).is_equal_approx(Stats.team_stat(&"mossling", &"attack_range"), 0.0001)
	GameState.make_rainbow(&"mossling")
	unit.refresh()
	assert_bool(unit.view.rainbow).is_true()
	assert_float(unit.damage).is_equal_approx(Stats.team_stat(&"mossling", &"damage"), 0.0001)


func test_single_fires_one_projectile_that_hits() -> void:
	assert_int(_style_of(&"mossling")).is_equal(CreatureDef.AttackStyle.SINGLE)
	var unit := _unit(&"mossling", Vector2.ZERO)
	var enemy := _enemy(Vector2(unit.attack_range * 0.5, 0))
	var list := _enemies([enemy])
	assert_object(unit.tick(0.0, list)).is_same(enemy)
	var shots := _projectiles(unit)
	assert_int(shots.size()).is_equal(1)
	var done := false
	for i in 100:
		done = shots[0].step(1.0 / 60.0, list)
		if done:
			break
	assert_bool(done).is_true()
	assert_array(enemy.hits).is_equal([unit.damage])


func test_unit_waits_fire_interval_between_attacks() -> void:
	var unit := _unit(&"mossling", Vector2.ZERO)
	var list := _enemies([_enemy(Vector2(30, 0))])
	assert_object(unit.tick(0.0, list)).is_not_null()
	var interval := StatMath.shot_interval(unit.fire_rate)
	assert_object(unit.tick(interval * 0.5, list)).is_null()
	assert_object(unit.tick(interval * 0.6, list)).is_not_null()


func test_no_attack_without_enemy_in_range() -> void:
	var unit := _unit(&"mossling", Vector2.ZERO)
	var list := _enemies([_enemy(Vector2(unit.attack_range * 3.0, 0))])
	assert_object(unit.tick(1.0, list)).is_null()
	assert_int(_projectiles(unit).size()).is_equal(0)


func test_spread_fires_a_fan() -> void:
	assert_int(_style_of(&"sproutkin")).is_equal(CreatureDef.AttackStyle.SPREAD)
	var unit := _unit(&"sproutkin", Vector2.ZERO)
	var enemy := _enemy(Vector2(60, 0))
	unit.tick(0.0, _enemies([enemy]))
	var shots := _projectiles(unit)
	assert_int(shots.size()).is_equal(StatMath.SPREAD_SHOTS)
	var angles: Array[float] = []
	for shot in shots:
		angles.append(shot.direction.angle())
	angles.sort()
	assert_float(angles[-1] - angles[0]).is_equal_approx(StatMath.SPREAD_ARC, 0.001)
	# The middle shot points at the target.
	assert_float(angles[StatMath.SPREAD_SHOTS / 2]).is_equal_approx(0.0, 0.001)


func test_pulse_hits_every_enemy_in_range_at_once() -> void:
	assert_int(_style_of(&"glowcap")).is_equal(CreatureDef.AttackStyle.PULSE)
	var unit := _unit(&"glowcap", Vector2.ZERO)
	var a := _enemy(Vector2(unit.attack_range * 0.3, 0))
	var b := _enemy(Vector2(0, -unit.attack_range * 0.9))
	var outside := _enemy(Vector2(unit.attack_range * 1.5, 0))
	unit.tick(0.0, _enemies([a, b, outside]))
	assert_array(a.hits).is_equal([unit.damage])
	assert_array(b.hits).is_equal([unit.damage])
	assert_array(outside.hits).is_empty()
	assert_int(_projectiles(unit).size()).is_equal(0)
	var rings := unit.effects_parent.get_children().filter(func(n: Node) -> bool: return n is PulseView)
	assert_int(rings.size()).is_equal(1)


# --- Projectiles ---

func test_projectile_hits_first_enemy_on_its_path() -> void:
	var first := _enemy(Vector2(100, 5))
	var second := _enemy(Vector2(200, 0))
	var shot: Projectile = auto_free(Projectile.new())
	add_child(shot)
	shot.setup(Vector2.ZERO, Vector2.RIGHT, 3.0, 400.0, &"forest")
	# One big step that passes both: the nearer one along the path is hit.
	assert_bool(shot.step(1.0, _enemies([second, first]))).is_true()
	assert_array(first.hits).is_equal([3.0])
	assert_array(second.hits).is_empty()


func test_projectile_expires_after_max_distance() -> void:
	var shot: Projectile = auto_free(Projectile.new())
	add_child(shot)
	shot.setup(Vector2.ZERO, Vector2.UP, 1.0, 50.0, &"forest")
	var none: Array[Node2D] = []
	var steps := 0
	while not shot.step(1.0 / 60.0, none):
		steps += 1
		assert_int(steps).is_less(1000)
	assert_float(shot.travelled).is_equal_approx(50.0, 0.001)


func test_projectile_ignores_dead_enemy() -> void:
	var dead := _enemy(Vector2(40, 0))
	dead.alive = false
	var shot: Projectile = auto_free(Projectile.new())
	add_child(shot)
	shot.setup(Vector2.ZERO, Vector2.RIGHT, 1.0, 60.0, &"forest")
	shot.step(1.0, _enemies([dead]))
	assert_array(dead.hits).is_empty()


# --- Movement and squad ---

func test_unit_walks_toward_goal_at_move_speed() -> void:
	var unit := _unit(&"mossling", Vector2.ZERO)
	unit.goal = Vector2(1000, 0)
	unit.walk(0.5)
	assert_float(unit.global_position.x).is_equal_approx(unit.move_speed * 0.5, 0.01)
	unit.goal = Vector2(1, 0)
	unit.walk(10.0)
	assert_vector(unit.global_position).is_equal_approx(Vector2(1, 0), Vector2(0.01, 0.01))


func test_formation_offsets_are_distinct() -> void:
	assert_vector(TeamSquad.formation_offset(0, 1)).is_equal(Vector2.ZERO)
	var seen: Array[Vector2] = []
	for i in 6:
		var offset := TeamSquad.formation_offset(i, 6)
		assert_float(offset.length()).is_between(
				TeamSquad.CLUSTER_RADIUS - TeamSquad.CLUSTER_JITTER,
				TeamSquad.CLUSTER_RADIUS + TeamSquad.CLUSTER_JITTER)
		for other in seen:
			assert_float(offset.distance_to(other)).is_greater(1.0)
		seen.append(offset)


func test_squad_matches_team_and_follows_changes() -> void:
	var squad: TeamSquad = auto_free(TeamSquad.new())
	squad.follow_cursor = false
	add_child(squad)
	assert_int(squad.units().size()).is_equal(1)
	assert_object(squad.unit_for(&"mossling")).is_not_null()
	GameState.add_team_slot()
	GameState.unlock_creature(&"sproutkin")
	GameState.set_team_slot(1, &"sproutkin")
	assert_int(squad.units().size()).is_equal(2)
	assert_object(squad.unit_for(&"sproutkin")).is_not_null()
	GameState.set_team_slot(0, &"")
	assert_int(squad.units().size()).is_equal(1)
	assert_object(squad.unit_for(&"mossling")).is_null()


func test_squad_refreshes_unit_on_rainbow() -> void:
	var squad: TeamSquad = auto_free(TeamSquad.new())
	squad.follow_cursor = false
	add_child(squad)
	var before := squad.unit_for(&"mossling").damage
	GameState.make_rainbow(&"mossling")
	var unit := squad.unit_for(&"mossling")
	assert_bool(unit.view.rainbow).is_true()
	assert_float(unit.damage).is_equal_approx(before * StatMath.RAINBOW_TEAM_MULT, 0.0001)


func test_squad_goal_is_clamped_and_units_get_spots() -> void:
	var squad: TeamSquad = auto_free(TeamSquad.new())
	squad.follow_cursor = false
	add_child(squad)
	squad.board = PackedVector2Array([Vector2(0, 0), Vector2(1000, 0), Vector2(1000, 1000), Vector2(0, 1000)])
	squad.place_at(Vector2(5000, -50))
	# The cluster goal may sit past the edge by the shadow reach, never further.
	assert_float(squad.goal.x).is_between(1000.0, 1000.0 + 60.0)
	assert_float(squad.goal.y).is_between(-60.0, 0.0)
	var unit := squad.unit_for(&"mossling")
	assert_vector(unit.goal).is_equal_approx(squad.clamp_unit_to_board(squad.goal, unit.shadow_outline()), Vector2(0.001, 0.001))
	assert_float(unit.goal.x).is_less(1000.0)
	assert_vector(unit.global_position).is_equal(unit.goal)


func test_arena_has_team_inside_board() -> void:
	var arena: Arena = auto_free(ARENA_SCENE.instantiate())
	add_child(arena)
	assert_object(arena.team).is_not_null()
	assert_int(arena.team.units().size()).is_equal(1)
	assert_bool(_on_board(arena, arena.team.goal)).is_true()


func test_team_in_arena_attacks_enemies_over_real_frames() -> void:
	var arena: Arena = auto_free(ARENA_SCENE.instantiate())
	add_child(arena)
	GameState.add_team_slot()
	GameState.add_team_slot()
	GameState.unlock_creature(&"sproutkin")
	GameState.unlock_creature(&"glowcap")
	GameState.set_team_slot(1, &"sproutkin")
	GameState.set_team_slot(2, &"glowcap")
	arena.team.follow_cursor = false
	arena.team.place_at(arena.world_bounds().get_center())
	var enemies: Array[FakeEnemy] = []
	for offset in [Vector2(70, 0), Vector2(-60, 30), Vector2(0, -70)]:
		enemies.append(_enemy(arena.team.goal + offset))
	for i in 90:
		await get_tree().physics_frame
	var total := 0
	for enemy in enemies:
		total += enemy.hits.size()
	assert_int(arena.team.units().size()).is_equal(3)
	assert_int(total).is_greater(3)


# --- Review fixes ---

## True when `pos` is on the arena board (inside its diamond, or on its edge).
func _on_board(arena: Arena, pos: Vector2) -> bool:
	var board := arena.board_polygon()
	if Geometry2D.is_point_in_polygon(pos, board):
		return true
	for i in board.size():
		var p := Geometry2D.get_closest_point_to_segment(pos, board[i], board[(i + 1) % board.size()])
		if p.distance_to(pos) < 0.01:
			return true
	return false


func test_fire_rate_is_exact_when_interval_is_not_whole_frames() -> void:
	var unit := _unit(&"mossling", Vector2.ZERO)
	unit.fire_rate = 25.0
	var list := _enemies([_enemy(Vector2(30, 0))])
	var monitor := {"count": 0}
	unit.attacked.connect(func(_s: CreatureDef.AttackStyle) -> void: monitor.count += 1)
	for i in 60:
		unit.tick(1.0 / 60.0, list)
	# 25 attacks in one second (the first fires at once, so allow one extra).
	assert_int(monitor.count).is_between(25, 26)


func test_fast_unit_attacks_several_times_in_one_tick_up_to_cap() -> void:
	var unit := _unit(&"mossling", Vector2.ZERO)
	unit.fire_rate = 120.0
	var list := _enemies([_enemy(Vector2(30, 0))])
	unit.tick(0.0, list)
	var before := _projectiles(unit).size()
	unit.tick(1.0 / 60.0, list)
	assert_int(_projectiles(unit).size() - before).is_equal(2)
	# A huge frame does not unload a burst beyond the cap.
	before = _projectiles(unit).size()
	unit.tick(10.0, list)
	assert_int(_projectiles(unit).size() - before).is_equal(TeamUnit.MAX_ATTACKS_PER_TICK)


func test_no_backlog_builds_up_without_target() -> void:
	var unit := _unit(&"mossling", Vector2.ZERO)
	unit.fire_rate = 10.0
	var none: Array[Node2D] = []
	unit.tick(5.0, none)
	unit.tick(0.0, _enemies([_enemy(Vector2(30, 0))]))
	assert_int(_projectiles(unit).size()).is_equal(1)


func test_team_stays_on_board_diamond() -> void:
	var arena: Arena = auto_free(ARENA_SCENE.instantiate())
	add_child(arena)
	arena.team.follow_cursor = false
	GameState.unlock_creature(&"sproutkin")
	GameState.unlock_creature(&"glowcap")
	GameState.add_team_slot()
	GameState.add_team_slot()
	GameState.set_team_slot(1, &"sproutkin")
	GameState.set_team_slot(2, &"glowcap")
	var rect := arena.world_bounds()
	# The rect's corners are empty space beside the diamond.
	assert_bool(_on_board(arena, rect.position)).is_false()
	for corner in [rect.position, rect.end, Vector2(rect.end.x, rect.position.y), Vector2(rect.position.x, rect.end.y)]:
		arena.team.set_goal(corner)
		for unit in arena.team.units():
			# A unit's position may sit just past the edge; its shadow may not.
			for point in unit.shadow_outline():
				assert_bool(_on_board(arena, unit.goal + point)).is_true()


## Far-away goals: the four bounds corners and the four sides.
func _far_goals(arena: Arena) -> Array[Vector2]:
	var rect := arena.world_bounds()
	var c := rect.get_center()
	return [rect.position, rect.end, Vector2(rect.end.x, rect.position.y), Vector2(rect.position.x, rect.end.y),
			c + Vector2(0, 5000), c - Vector2(0, 5000), c + Vector2(5000, 0), c - Vector2(5000, 0)]


func test_team_shadows_stay_fully_over_tiles() -> void:
	var arena: Arena = auto_free(ARENA_SCENE.instantiate())
	add_child(arena)
	arena.team.follow_cursor = false
	GameState.unlock_creature(&"sproutkin")
	GameState.unlock_creature(&"glowcap")
	GameState.add_team_slot()
	GameState.add_team_slot()
	GameState.set_team_slot(1, &"sproutkin")
	GameState.set_team_slot(2, &"glowcap")
	for goal in _far_goals(arena):
		arena.team.set_goal(goal)
		for unit in arena.team.units():
			for point in unit.shadow_outline():
				assert_bool(_on_board(arena, unit.goal + point)).is_true()


func test_unit_shadow_reaches_the_board_edge() -> void:
	var arena: Arena = auto_free(ARENA_SCENE.instantiate())
	add_child(arena)
	arena.team.follow_cursor = false
	var unit := arena.team.units()[0]
	var board := arena.board_polygon()
	for goal in _far_goals(arena):
		arena.team.set_goal(goal)
		var gap := INF
		for point in unit.shadow_outline():
			for i in board.size():
				var edge := Geometry2D.get_closest_point_to_segment(unit.goal + point, board[i], board[(i + 1) % board.size()])
				gap = minf(gap, edge.distance_to(unit.goal + point))
		# Within a couple of pixels of the edge, nowhere near a tile (32 px) away.
		assert_float(gap).is_less(2.0)


func test_walking_never_mirrors_the_view() -> void:
	var unit := _unit(&"mossling", Vector2.ZERO)
	unit.goal = Vector2(-500, 0)
	unit.walk(0.5)
	assert_float(unit.view.scale.x).is_greater(0.0)


func test_spread_volley_splits_damage() -> void:
	assert_float(StatMath.spread_shot_damage(3.0, 3)).is_equal_approx(1.0, 0.0001)
	assert_float(StatMath.spread_shot_damage(3.0)).is_equal_approx(3.0 / StatMath.SPREAD_SHOTS, 0.0001)
	assert_int(StatMath.spread_angles(5, 1.0).size()).is_equal(5)
	assert_int(StatMath.spread_angles().size()).is_equal(StatMath.SPREAD_SHOTS)
	var unit := _unit(&"sproutkin", Vector2.ZERO)
	unit.tick(0.0, _enemies([_enemy(Vector2(60, 0))]))
	var total := 0.0
	for shot in _projectiles(unit):
		assert_float(shot.damage).is_equal_approx(unit.damage / StatMath.SPREAD_SHOTS, 0.0001)
		total += shot.damage
	assert_float(total).is_equal_approx(unit.damage, 0.0001)


func test_area_change_clears_shots_and_rings() -> void:
	var arena: Arena = auto_free(ARENA_SCENE.instantiate())
	add_child(arena)
	var shot := Projectile.new()
	arena.team.effects_layer().add_child(shot)
	shot.setup(Vector2.ZERO, Vector2.RIGHT, 1.0, 100.0, &"forest")
	arena.team.effects_layer().add_child(PulseView.new())
	GameState.unlock_area(&"rift")
	GameState.travel_to(&"rift")
	assert_int(arena.team.effects_layer().get_child_count()).is_equal(0)


func test_focus_change_does_not_touch_mouse_flag() -> void:
	var squad: TeamSquad = auto_free(TeamSquad.new())
	add_child(squad)
	squad._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_bool(squad.is_mouse_inside()).is_true()
	squad._notification(NOTIFICATION_WM_MOUSE_EXIT)
	assert_bool(squad.is_mouse_inside()).is_false()
	squad._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_bool(squad.is_mouse_inside()).is_false()
	squad._notification(NOTIFICATION_WM_MOUSE_ENTER)
	assert_bool(squad.is_mouse_inside()).is_true()


func test_projectile_ignores_enemy_behind_shooter() -> void:
	var behind := _enemy(Vector2(-10, 0))
	var shot: Projectile = auto_free(Projectile.new())
	add_child(shot)
	shot.setup(Vector2.ZERO, Vector2.RIGHT, 1.0, 200.0, &"forest")
	assert_bool(shot.step(1.0 / 60.0, _enemies([behind]))).is_false()
	assert_array(behind.hits).is_empty()
	var ahead := _enemy(Vector2(shot.global_position.x + 10, 0))
	assert_bool(shot.step(1.0 / 60.0, _enemies([behind, ahead]))).is_true()
	assert_array(ahead.hits).is_equal([1.0])


func test_cluster_radius_is_tight() -> void:
	assert_float(TeamSquad.CLUSTER_RADIUS).is_equal(28.0)
