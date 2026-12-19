class_name Spawner
extends Node2D
## Spawns enemies on free arena tiles. Child of the Arena.
## Timing comes from Stats.spawn_interval(); tier weights and the spawn cap from StatMath.

## Random source; tests replace it with a seeded one.
var rng := RandomNumberGenerator.new()
## Turn off to stop timed spawning (tests call spawn() by hand).
var active: bool = true

var _enemies: Array[Enemy] = []
var _timer: float = 0.0


func _ready() -> void:
	rng.randomize()
	EventBus.area_changed.connect(_on_area_changed)
	EventBus.game_loaded.connect(clear)


func _process(delta: float) -> void:
	if not active:
		return
	var interval := Stats.spawn_interval()
	_timer += delta
	if _timer < interval:
		return
	# Keep the overshoot so the average rate is exact, but never carry more than one
	# interval over: a long frame gives one spawn, not a burst.
	_timer = minf(_timer - interval, interval)
	spawn()


## Enemies currently alive.
func enemies() -> Array[Enemy]:
	return _enemies


## Spawns one enemy in the current area. Returns null when the cap is reached,
## no tile is free, or the area has no creatures.
func spawn() -> Enemy:
	if _enemies.size() >= StatMath.MAX_ENEMIES:
		return null
	var arena := get_parent() as Arena
	if arena == null:
		return null
	var def := pick_creature(GameState.current_area)
	var cell_opt := pick_free_cell(arena)
	if def == null or cell_opt.is_empty():
		return null
	var rainbow := rng.randf() < Stats.rainbow_chance(def, GameState.current_area)
	var enemy := Enemy.new()
	enemy.setup(def, rainbow, Stats.enemy_hp(def.id, GameState.current_area, rainbow), cell_opt[0])
	enemy.position = to_local(arena.cell_to_world(cell_opt[0]))
	add_child(enemy)
	_enemies.append(enemy)
	enemy.tree_exiting.connect(_on_enemy_exiting.bind(enemy))
	return enemy


## Picks a creature of the area: a tier by weight, then uniformly within that tier.
func pick_creature(area_id: StringName) -> CreatureDef:
	var pool := Content.spawn_pool(area_id)
	var by_tier: Array = []
	var available: Array[bool] = []
	for tier in StatMath.SPAWN_TIER_WEIGHTS.size():
		var members: Array[CreatureDef] = []
		for def in pool:
			if def.tier == tier:
				members.append(def)
		by_tier.append(members)
		available.append(not members.is_empty())
	var picked := StatMath.pick_spawn_tier(rng.randf(), available)
	if picked < 0:
		return null
	var candidates: Array[CreatureDef] = by_tier[picked]
	return candidates[rng.randi_range(0, candidates.size() - 1)]


## A random ground cell with no enemy on it, as a one-element array (empty if none is free).
func pick_free_cell(arena: Arena) -> Array[Vector2i]:
	var taken: Dictionary = {}
	for enemy in _enemies:
		if is_instance_valid(enemy):
			taken[enemy.cell] = true
	var free: Array[Vector2i] = []
	for cell in arena.tile_cells():
		if not taken.has(cell):
			free.append(cell)
	var result: Array[Vector2i] = []
	if not free.is_empty():
		result.append(free[rng.randi_range(0, free.size() - 1)])
	return result


## Removes an enemy and frees its tile (P2-5 calls this after a defeat).
func remove_enemy(enemy: Enemy) -> void:
	_enemies.erase(enemy)
	if is_instance_valid(enemy):
		enemy.queue_free()


## Removes every enemy and restarts the spawn timer.
func clear() -> void:
	var old := _enemies.duplicate()
	_enemies.clear()
	for enemy: Enemy in old:
		if is_instance_valid(enemy):
			enemy.queue_free()
	_timer = 0.0


func _on_enemy_exiting(enemy: Enemy) -> void:
	_enemies.erase(enemy)


func _on_area_changed(_id: StringName) -> void:
	clear()
