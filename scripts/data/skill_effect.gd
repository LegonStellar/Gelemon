class_name SkillEffect
extends Resource
## One effect of a skill node, applied once per rank bought.
## What each kind can target (DESIGN.md, Skill tree; P4-12):
## - STAT_MULT, XP_RATE, MATERIAL_YIELD: ALL, AREA or TIER.
## - SPAWN_RATE: ALL or AREA (only while fighting in that area).
## - BUFF_POWER: ALL (every BUFF creature) or AREA (that area's BUFF creature).
## - RIFT_DROP_CHANCE (P4-11): ALL or TIER (the defeated enemy's tier).
## - RAINBOW_CHANCE, SPAWN_LIMIT, RARITY_SHIFT: ALL only (P4-14); other scopes do nothing.
## No effect targets a single creature, and AREA scope always names an area in `scope_id`.

enum Kind {
	STAT_MULT,       ## multiplies a team stat (see `stat`) by (1 + value per rank)
	XP_RATE,         ## more XP per defeat
	MATERIAL_YIELD,  ## more materials per drop
	RAINBOW_CHANCE,  ## multiplies the rainbow chance
	SPAWN_RATE,      ## enemies appear faster
	TEAM_SLOT,       ## +1 team slot per rank
	AREA_UNLOCK,     ## unlocks `scope_id` area
	SPAWN_LIMIT,     ## more enemies on the board at once: value per rank = extra enemies
	BUFF_POWER,      ## grows the bonus part of BUFF creatures' boosts by value per rank
	RIFT_DROP_CHANCE, ## multiplies the chance of the special area's rift drop (P4-11)
	RARITY_SHIFT,    ## moves the spawn tier weights towards StatMath.MAX_SPAWN_TIER_WEIGHTS (P4-14)
}

## ALL: everything. AREA: the area named by `scope_id`. TIER: creatures of `tier`.
enum Scope { ALL, AREA, TIER }

@export var kind: Kind = Kind.STAT_MULT
## For STAT_MULT: damage, fire_rate, attack_range or move_speed.
@export var stat: StringName = &"damage"
@export var scope: Scope = Scope.ALL
## Area id when scope is AREA (never empty), and for AREA_UNLOCK.
@export var scope_id: StringName
## Creature rarity when scope is TIER.
@export var tier: CreatureDef.Tier = CreatureDef.Tier.COMMON
## Bonus per rank. 0.05 means +5 %. For SPAWN_LIMIT: extra enemies per rank. For RARITY_SHIFT:
## share of the way from the start spawn mix to the full one (StatMath.RARITY_SHIFT_FULL is all of it).
@export var value_per_rank: float = 0.05
