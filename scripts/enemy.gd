class_name Enemy
extends Node2D
## One enemy in the arena: a CreatureView plus its HP and the tile it stands on.
## Created by the Spawner, which also runs the defeat flow when `defeated` fires.

## Emitted once, on the hit that takes HP to 0. The enemy stays in the tree (not alive)
## until whoever handles the defeat frees it.
signal defeated(enemy: Enemy)
## Emitted on every hit that lands (the lethal one too), with the damage dealt.
signal damaged(enemy: Enemy, amount: float)

var creature: CreatureDef
var is_rainbow: bool = false
var max_hp: float = 1.0
var hp: float = 1.0
var cell: Vector2i = Vector2i.ZERO
var view: CreatureView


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
	add_child(view)


## False once HP is gone. Team units skip enemies that are not alive.
func is_alive() -> bool:
	return hp > 0.0


## One hit from a team unit. HP never goes below 0. Flashes the view, and emits
## `defeated` on the hit that takes HP to 0. Hits on a defeated enemy are ignored.
func take_hit(damage: float) -> void:
	if not is_alive():
		return
	hp = maxf(hp - damage, 0.0)
	damaged.emit(self, damage)
	if is_alive():
		if view != null:
			view.play_hit()
		return
	defeated.emit(self)
