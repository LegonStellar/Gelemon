class_name AreaDef
extends Resource
## One area. Stored as res://data/areas/<id>.tres

@export var id: StringName
@export var display_name: String
## 1 to 5 for main areas, 6 for the special area.
@export var order: int = 1
## Main areas list exactly 7 creatures: 4 common, 2 uncommon, 1 rare.
## The special area leaves this empty and spawns from every creature.
@export var creature_ids: Array[StringName] = []
## Exactly 3 materials, index = tier (common, uncommon, rare).
@export var material_ids: Array[StringName] = []
## Enemy HP multiplier for this area. Rule of thumb: 2.2 ^ (order - 1).
@export var difficulty: float = 1.0
## Palette ramp used for the tiles.
@export var tile_ramp: StringName = &"forest"
## Arena size in isometric tiles (columns, rows).
@export var grid_size: Vector2i = Vector2i(16, 16)
## Skill node that unlocks this area. Empty for the first area.
@export var unlock_skill_id: StringName
@export var is_special: bool = false
