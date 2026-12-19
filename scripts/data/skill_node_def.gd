class_name SkillNodeDef
extends Resource
## One node of the skill tree. Stored as res://data/skills/<id>.tres

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
## Position on the tree canvas, in tree units (1 unit = 1 node spacing).
@export var tree_position: Vector2i
## All of these must have at least rank 1 before this node can be bought.
@export var prerequisites: Array[StringName] = []
@export var cost_material: StringName
@export var base_cost: int = 5
## Cost multiplier per rank already owned. Keep it low: upgrades should feel cheap.
@export var cost_growth: float = 1.15
@export var max_rank: int = 1
@export var effects: Array[SkillEffect] = []


func cost_at(rank: int) -> int:
	return ceili(base_cost * pow(cost_growth, rank))
