class_name StatMath
extends RefCounted
## Every balance formula lives here so it can be tuned and tested in one place.
## Nothing else in the game should do stat math.

const MAX_LEVEL := 100
## Each level adds 4 % of the base stat, so level 100 is about 5x base.
const LEVEL_STEP := 0.04
const XP_BASE := 10.0
const XP_GROWTH := 1.05
## XP for one defeat, by CreatureDef.Tier (common, uncommon, rare). Tuned in task P4-7.
const XP_PER_DEFEAT: Array[float] = [5.0, 15.0, 50.0]
const RAINBOW_TEAM_MULT := 1.5
const RAINBOW_ENEMY_HP_MULT := 3.0
const BASE_RAINBOW_CHANCE := 1.0 / 200.0
## Enemy HP grows by this factor per area.
const AREA_DIFFICULTY_STEP := 2.2
## Seconds between enemy spawns before SPAWN_RATE skills.
const BASE_SPAWN_INTERVAL := 1.5
## The spawner never goes faster than this, however many SPAWN_RATE ranks are bought.
const MIN_SPAWN_INTERVAL := 0.2
## Chance weight of each tier (common, uncommon, rare) when the spawner picks an enemy.
## Tiers with no creature in the area's pool are skipped. Tuned in task P4-7.
const SPAWN_TIER_WEIGHTS: Array[float] = [70.0, 25.0, 5.0]
## Most enemies alive in the arena at once.
const MAX_ENEMIES := 12


static func level_multiplier(level: int) -> float:
	return 1.0 + LEVEL_STEP * (clampi(level, 1, MAX_LEVEL) - 1)


## XP needed to go from `level` to `level + 1`. Returns INF at the cap.
static func xp_to_next(level: int) -> float:
	if level >= MAX_LEVEL:
		return INF
	return ceilf(XP_BASE * pow(XP_GROWTH, level))


static func xp_for_defeat(tier: int) -> float:
	return XP_PER_DEFEAT[clampi(tier, 0, XP_PER_DEFEAT.size() - 1)]


static func team_stat(base: float, level: int, is_rainbow: bool, skill_mult: float = 1.0) -> float:
	var value := base * level_multiplier(level) * skill_mult
	if is_rainbow:
		value *= RAINBOW_TEAM_MULT
	return value


static func enemy_hp(base_hp: float, area_difficulty: float, is_rainbow: bool) -> float:
	var value := base_hp * area_difficulty
	if is_rainbow:
		value *= RAINBOW_ENEMY_HP_MULT
	return value


static func default_area_difficulty(order: int) -> float:
	return pow(AREA_DIFFICULTY_STEP, maxi(order, 1) - 1)


static func rainbow_chance(skill_mult: float = 1.0) -> float:
	return clampf(BASE_RAINBOW_CHANCE * skill_mult, 0.0, 1.0)


## Seconds between spawns; a skill multiplier of 2.0 halves the base interval.
static func spawn_interval(skill_mult: float = 1.0) -> float:
	return maxf(BASE_SPAWN_INTERVAL / maxf(skill_mult, 0.01), MIN_SPAWN_INTERVAL)


## Picks a tier index from `roll` (0 to 1) using SPAWN_TIER_WEIGHTS.
## `available[tier]` says whether the pool has any creature of that tier; others are skipped.
## Returns -1 when no tier is available.
static func pick_spawn_tier(roll: float, available: Array[bool]) -> int:
	var total := 0.0
	for tier in SPAWN_TIER_WEIGHTS.size():
		if tier < available.size() and available[tier]:
			total += SPAWN_TIER_WEIGHTS[tier]
	if total <= 0.0:
		return -1
	var target := clampf(roll, 0.0, 1.0) * total
	var last := -1
	for tier in SPAWN_TIER_WEIGHTS.size():
		if tier >= available.size() or not available[tier]:
			continue
		last = tier
		if target < SPAWN_TIER_WEIGHTS[tier]:
			return tier
		target -= SPAWN_TIER_WEIGHTS[tier]
	return last
