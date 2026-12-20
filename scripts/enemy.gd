class_name Enemy
extends Node2D
## One enemy in the arena: a CreatureView plus its HP and the tile it stands on. Its position
## is the body centre; its shadow is centred on the tile (see Spawner.spawn_position).
## Created by the Spawner, which also runs the defeat flow when `defeated` fires.

## Emitted once, on the hit that takes HP to 0. The enemy stays in the tree (not alive)
## until whoever handles the defeat frees it.
signal defeated(enemy: Enemy)

var creature: CreatureDef
var is_rainbow: bool = false
var max_hp: float = 1.0
var hp: float = 1.0
var cell: Vector2i = Vector2i.ZERO
var view: CreatureView
var health_bar: HealthBar
## Parent of the view at the bottom of the shadow: the node the arena y-sorts this enemy by.
var _footing: Node2D


## Builds the enemy's view and HP. Call before adding to the tree.
func setup(def: CreatureDef, rainbow: bool, health: float, tile: Vector2i) -> void:
	creature = def
	is_rainbow = rainbow
	max_hp = health
	hp = health
	cell = tile
	add_to_group(Arena.ENEMY_GROUP)
	view = CreatureView.new()
	view.creature = def
	view.rainbow = rainbow
	# The position stays the body centre (targeting, hits, drops); the view sorts by the
	# bottom of its shadow.
	_footing = CreatureView.anchor_on_ground(self, view)
	health_bar = HealthBar.new()
	add_child(health_bar)
	health_bar.fit_to(def)


## The node whose global y the arena y-sorts this enemy by (at ground_point()).
func sort_origin() -> Node2D:
	return _footing


## World position of the bottom of the enemy's shadow, where it touches the ground.
func ground_point() -> Vector2:
	return global_position + CreatureView.ground_offset(creature)


## Outline of the ground shadow relative to the enemy's position.
func shadow_outline() -> PackedVector2Array:
	return CreatureView.shadow_outline(creature)


## False once HP is gone. Team units skip enemies that are not alive.
func is_alive() -> bool:
	return hp > 0.0


## One hit from a team unit. HP never goes below 0. Flashes the view, and emits
## `defeated` on the hit that takes HP to 0. Hits on a defeated enemy are ignored.
func take_hit(damage: float) -> void:
	if not is_alive():
		return
	hp = maxf(hp - damage, 0.0)
	health_bar.set_fraction(hp / max_hp)
	EventBus.enemy_damaged.emit(creature.id if creature != null else &"", damage, global_position)
	if is_alive():
		if view != null:
			view.play_hit()
		return
	defeated.emit(self)
