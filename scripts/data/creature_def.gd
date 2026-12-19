class_name CreatureDef
extends Resource
## One creature species. Stored as res://data/creatures/<id>.tres

enum Tier { COMMON, UNCOMMON, RARE }
## BUFF creatures never attack; they multiply the stats of the attacking team members.
enum AttackStyle { SINGLE, SPREAD, PULSE, BUFF }

@export var id: StringName
@export var display_name: String
@export var area_id: StringName
@export var tier: Tier = Tier.COMMON
@export var attack_style: AttackStyle = AttackStyle.SINGLE

@export_group("Base stats")
## Health when this creature spawns as an enemy (before area difficulty).
@export var hp: float = 10.0
## Damage per hit when on the team.
@export var damage: float = 1.0
## Shots per second.
@export var fire_rate: float = 1.0
## Range in pixels.
@export var attack_range: float = 160.0
## Movement speed in pixels per second.
@export var move_speed: float = 120.0

@export_group("Buff")
## BUFF style only: team stat (one of Stats.TEAM_STATS) -> base multiplier, e.g.
## {&"damage": 1.2, &"attack_range": 1.1}. Grown by level and rainbow in StatMath.buff_multiplier.
@export var buffs: Dictionary[StringName, float] = {}

@export_group("Look")
@export var recipe: CreatureRecipe


## True for support creatures that boost the team instead of attacking.
func is_buff() -> bool:
	return attack_style == AttackStyle.BUFF
