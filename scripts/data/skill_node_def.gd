class_name SkillNodeDef
extends Resource
## One node of the skill tree. Stored as res://data/skills/<id>.tres

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
## Position on the star, in hexagonal axial coordinates (q, r) with the centre node at (0, 0).
## The six neighbour steps are the six arm directions, 60 degrees apart:
## (0, 1) down, (1, 0) down-right, (-1, 1) down-left, (1, -1) up-right, (-1, 0) up-left, (0, -1) up.
## tree_point() turns it into canvas units (1 unit = 1 node spacing).
@export var tree_position: Vector2i
## All of these must have at least rank 1 before this node can be bought.
@export var prerequisites: Array[StringName] = []
@export var cost_material: StringName
@export var base_cost: int = 5
## Cost multiplier per rank already owned. Keep it low: upgrades should feel cheap.
@export var cost_growth: float = 1.15
@export var max_rank: int = 1
@export var effects: Array[SkillEffect] = []


## Canvas offset of one axial step in q: half the square root of 3, so every neighbour step is 1 unit long.
const AXIAL_Q_X := 0.8660254037844386


## Position on the canvas in tree units (y points down), from tree_position.
func tree_point() -> Vector2:
	return axial_to_tree(tree_position)


## Turns hexagonal axial coordinates (q, r) into tree units: every neighbour is 1 unit away.
static func axial_to_tree(axial: Vector2i) -> Vector2:
	return Vector2(axial.x * AXIAL_Q_X, axial.y + axial.x * 0.5)


func cost_at(rank: int) -> int:
	return ceili(base_cost * pow(cost_growth, rank))
