class_name Spawner
extends Node2D
## Spawns enemies on free arena tiles and runs their defeat flow. Child of the Arena.
## Timing comes from Stats.spawn_interval() and the spawn cap from Stats.spawn_limit();
## tier weights from StatMath.
## Defeat: GameState.on_enemy_defeated (unlock, rainbow, XP, material), a MaterialDrop per
## material gained, the CreatureView defeat pop, then the enemy is removed and its tile freed.

## Emitted after an enemy's defeat has been handed to GameState and its drops spawned.
signal enemy_defeated(enemy: Enemy)

## Random source; tests replace it with a seeded one.
var rng := RandomNumberGenerator.new()
## Turn off to stop timed spawning (tests call spawn() by hand).
var active: bool = true
## Takes a material id and returns the global position its drop flies to (Arena sets it to the HUD counter). Unset = drops
## shrink where they land.
var pickup_target: Callable

var _enemies: Array[Enemy] = []
var _timer: float = 0.0
## Material drops, drawn above enemies and team units.
var _drop_layer: Node2D


func _init() -> void:
	_drop_layer = Node2D.new()
	_drop_layer.name = "Drops"
	_drop_layer.z_index = 1
	add_child(_drop_layer)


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
	if _enemies.size() >= Stats.spawn_limit():
		return null
	var arena := get_parent() as Arena
	if arena == null:
		return null
	var def := pick_creature(GameState.current_area)
	if def == null:
		return null
	# Only cells where this creature's shadow, centred on the tile, fits the board.
	var cell_opt := pick_free_cell(arena, def)
	if cell_opt.is_empty():
		return null
	var rainbow := rng.randf() < Stats.rainbow_chance(def, GameState.current_area)
	return add_enemy(def, rainbow, cell_opt[0])


## Places one enemy of `def` on `cell` with its HP from Stats, and wires its defeat flow.
## spawn() uses it after its rolls; tests call it to place a known creature.
## Does not check the cap, whether the cell is free, or whether the shadow fits (pick_free_cell does).
func add_enemy(def: CreatureDef, rainbow: bool, cell: Vector2i) -> Enemy:
	var arena := get_parent() as Arena
	var enemy := Enemy.new()
	enemy.setup(def, rainbow, Stats.enemy_hp(def.id, GameState.current_area, rainbow), cell)
	if arena != null:
		enemy.position = to_local(spawn_position(def, arena.cell_to_world(cell)))
	add_child(enemy)
	_enemies.append(enemy)
	enemy.tree_exiting.connect(_on_enemy_exiting.bind(enemy))
	enemy.defeated.connect(_on_enemy_defeated)
	return enemy


## Where an enemy of `def` stands on a cell whose centre is `cell_center` (world space):
## its ground shadow is centred on the cell, so the body sits SHADOW_OFFSET radii higher.
## The enemy is never nudged off its cell: spawn() only picks cells where shadow_fits().
static func spawn_position(def: CreatureDef, cell_center: Vector2) -> Vector2:
	return cell_center - CreatureView.shadow_center(def)


## True when the whole shadow of `def`, centred on `cell_center`, lies inside `board`
## (Arena.board_polygon()). An empty board accepts everything.
static func shadow_fits(def: CreatureDef, cell_center: Vector2, board: PackedVector2Array) -> bool:
	if board.size() < 3:
		return true
	var pos := spawn_position(def, cell_center)
	for point in CreatureView.shadow_outline(def):
		if not Geometry2D.is_point_in_polygon(pos + point, board):
			return false
	return true


## Picks a creature of the area: a tier by weight (Stats.spawn_tier_weights(), which RARITY_SHIFT
## skills move, P4-14), then uniformly within that tier.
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
	var picked := StatMath.pick_spawn_tier(rng.randf(), available, Stats.spawn_tier_weights())
	if picked < 0:
		return null
	var candidates: Array[CreatureDef] = by_tier[picked]
	return candidates[rng.randi_range(0, candidates.size() - 1)]


## A random ground cell with no enemy and no solid decoration on it, as a one-element array
## (empty if none is free). With `def`, only cells where that creature's whole shadow fits the
## board (shadow_fits): a big creature skips edge cells it would hang off, so every enemy stands
## on the one cell it is recorded on.
func pick_free_cell(arena: Arena, def: CreatureDef = null) -> Array[Vector2i]:
	var taken: Dictionary = arena.blocked_cells().duplicate()
	for enemy in _enemies:
		if is_instance_valid(enemy):
			taken[enemy.cell] = true
	var free: Array[Vector2i] = []
	var board := arena.board_polygon() if def != null else PackedVector2Array()
	for cell in arena.tile_cells():
		if taken.has(cell):
			continue
		if def != null and not shadow_fits(def, arena.cell_to_world(cell), board):
			continue
		free.append(cell)
	var result: Array[Vector2i] = []
	if not free.is_empty():
		result.append(free[rng.randi_range(0, free.size() - 1)])
	return result


## Removes an enemy and frees its tile (the defeat flow calls this when the pop ends).
func remove_enemy(enemy: Enemy) -> void:
	_enemies.erase(enemy)
	if is_instance_valid(enemy):
		enemy.queue_free()


## Material drops still animating.
func drops() -> Array[MaterialDrop]:
	var out: Array[MaterialDrop] = []
	for child in _drop_layer.get_children():
		if child is MaterialDrop and not child.is_queued_for_deletion():
			out.append(child)
	return out


## Removes every enemy and drop, and restarts the spawn timer.
func clear() -> void:
	var old := _enemies.duplicate()
	_enemies.clear()
	for enemy: Enemy in old:
		if is_instance_valid(enemy):
			enemy.queue_free()
	for drop in _drop_layer.get_children():
		_drop_layer.remove_child(drop)
		drop.queue_free()
	_timer = 0.0


## The defeat flow for one enemy (connected to Enemy.defeated).
func _on_enemy_defeated(enemy: Enemy) -> void:
	if not _enemies.has(enemy) or enemy.creature == null:
		return
	# Note exactly what GameState hands out, so the drops show the real material.
	var gained: Array[Dictionary] = []
	var listener := func(material_id: StringName, amount: int) -> void:
		gained.append({"id": material_id, "amount": amount})
	EventBus.material_gained.connect(listener)
	GameState.on_enemy_defeated(enemy.creature.id, enemy.is_rainbow)
	EventBus.material_gained.disconnect(listener)
	for gain in gained:
		_spawn_drop(Content.material(gain.id), gain.amount, enemy.global_position)
	enemy_defeated.emit(enemy)
	# The enemy keeps its tile until the pop ends, so nothing spawns on top of it.
	if enemy.view == null:
		remove_enemy(enemy)
		return
	enemy.view.defeat_finished.connect(remove_enemy.bind(enemy), CONNECT_ONE_SHOT)
	enemy.view.play_defeat()


func _spawn_drop(def: MaterialDef, amount: int, at: Vector2) -> void:
	if def == null:
		return
	var drop := MaterialDrop.new()
	drop.setup(def, amount, _drop_layer.to_local(at), pickup_target)
	_drop_layer.add_child(drop)


func _on_enemy_exiting(enemy: Enemy) -> void:
	_enemies.erase(enemy)


func _on_area_changed(_id: StringName) -> void:
	clear()
