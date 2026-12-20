class_name MaterialDef
extends Resource
## One material. Stored as res://data/materials/<id>.tres

## Appended only: the numbers are stored in .tres files.
enum IconShape { LEAF, DROP, GEM, SHARD, ORE, FEATHER, HEART, PEARL, PEBBLE, CORAL, SHELL, CORE, FLAKE, FANG, SNOWFLAKE, RIBBON, PRISM }

@export var id: StringName
@export var display_name: String
@export var area_id: StringName
## Same numbering as CreatureDef.Tier: the tier of creature that drops it.
@export var tier: CreatureDef.Tier = CreatureDef.Tier.COMMON
@export var icon_shape: IconShape = IconShape.LEAF
@export var ramp: StringName = &"forest"
