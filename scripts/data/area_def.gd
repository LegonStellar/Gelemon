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
## Enemy HP multiplier override. Leave at 0 to use StatMath.default_area_difficulty(order),
## so retuning StatMath.AREA_DIFFICULTY_STEP moves every area, the rift included.
@export var difficulty: float = 0.0
## Palette ramp used for the tiles.
@export var tile_ramp: StringName = &"forest"
## Arena size in isometric tiles (columns, rows).
@export var grid_size: Vector2i = Vector2i(16, 16)
## Skill node that unlocks this area (an AREA_UNLOCK node at the root of the area's arm of the
## skill tree star). The first area's node is owned from the start (GameState.start_skill_ids).
@export var unlock_skill_id: StringName
@export var is_special: bool = false
## Endgame boosts (P4-6): multipliers on XP per defeat, the rainbow chance of each spawn and
## the material yield of each drop for enemies met in this area. 1 = no boost; main areas
## keep 1, the special area raises them (DESIGN.md, Ending and 100 %). Applied by Stats.
## Placeholders, tuned in task P4-7.
@export var xp_boost: float = 1.0
@export var rainbow_boost: float = 1.0
@export var yield_boost: float = 1.0
## Decorations (P2-11): prop kind (see ArenaDecor.Kind names, e.g. "tree") -> how many are
## placed at random each time the area loads. Kinds an area does not list are not drawn.
@export var decorations: Dictionary = {}
## Drawn background behind the board (P4-9): one of ArenaBackground.STYLES (diamonds, waves,
## dunes, embers, snow, stars).
@export var background: StringName = &"diamonds"


## Enemy HP multiplier of this area: the override if set, else the default for its order.
func enemy_difficulty() -> float:
	if difficulty > 0.0:
		return difficulty
	return StatMath.default_area_difficulty(order)
