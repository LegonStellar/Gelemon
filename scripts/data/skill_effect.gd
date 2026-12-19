class_name SkillEffect
extends Resource
## One effect of a skill node, applied once per rank bought.

enum Kind {
	STAT_MULT,       ## multiplies a team stat (see `stat`) by (1 + value per rank)
	XP_RATE,         ## more XP per defeat
	MATERIAL_YIELD,  ## more materials per drop
	RAINBOW_CHANCE,  ## multiplies the rainbow chance
	SPAWN_RATE,      ## enemies appear faster
	TEAM_SLOT,       ## +1 team slot per rank
	AREA_UNLOCK,     ## unlocks `scope_id` area
}

enum Scope { ALL, AREA, CREATURE }

@export var kind: Kind = Kind.STAT_MULT
## For STAT_MULT: damage, fire_rate, attack_range or move_speed.
@export var stat: StringName = &"damage"
@export var scope: Scope = Scope.ALL
## Area id or creature id when scope is AREA or CREATURE; area id for AREA_UNLOCK.
@export var scope_id: StringName
## Bonus per rank. 0.05 means +5 %.
@export var value_per_rank: float = 0.05
