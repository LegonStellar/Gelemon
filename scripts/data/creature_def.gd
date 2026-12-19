class_name CreatureDef
extends Resource
## One creature species. Stored as res://data/creatures/<id>.tres

enum Tier { COMMON, UNCOMMON, RARE }
enum AttackStyle { SINGLE, SPREAD, PULSE }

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

@export_group("Look")
@export var recipe: CreatureRecipe
