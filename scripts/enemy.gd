class_name Enemy
extends Node2D
## One enemy in the arena: a CreatureView plus its HP and the tile it stands on.
## Created by the Spawner. Damage and defeat are handled by P2-4 / P2-5.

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
	add_to_group(&"enemies")
	view = CreatureView.new()
	view.creature = def
	view.rainbow = rainbow
	add_child(view)
