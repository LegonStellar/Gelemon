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
## Each level of a BUFF creature adds this share of its base bonus (the part of the
## multiplier above x1). Smaller than LEVEL_STEP. Tuned in task P4-7.
const BUFF_LEVEL_STEP := 0.01
const RAINBOW_ENEMY_HP_MULT := 3.0
const BASE_RAINBOW_CHANCE := 1.0 / 200.0
## Enemy HP grows by this factor per area (each new area is this much tougher than the last).
## The rift, the sixth area, follows the same rule. Placeholder: tuned later in task P4-7.
const AREA_DIFFICULTY_STEP := 4.0
## Seconds between enemy spawns before SPAWN_RATE skills.
const BASE_SPAWN_INTERVAL := 1.5
## The spawner never goes faster than this, however many SPAWN_RATE ranks are bought.
const MIN_SPAWN_INTERVAL := 0.2

## Team attacks. A SINGLE shot or a PULSE deals the unit's damage; a SPREAD volley splits it.
## Projectile flight speed in pixels per second.
const PROJECTILE_SPEED := 420.0
## A projectile hits the first enemy whose centre is this close (pixels).
const PROJECTILE_HIT_RADIUS := 20.0
## A projectile flies this many times the unit's attack range, then fades out.
const PROJECTILE_RANGE_MULT := 1.25
## SPREAD fires this many shots in a fan.
const SPREAD_SHOTS := 3
## Angle between the outermost shots of a SPREAD fan (radians).
const SPREAD_ARC := PI / 6.0
## Lowest fire rate used for timing, so a 0 never means "wait forever".
const MIN_FIRE_RATE := 0.01
## Chance weight of each tier (common, uncommon, rare) when the spawner picks an enemy.
## Tiers with no creature in the area's pool are skipped. Tuned in task P4-7.
const SPAWN_TIER_WEIGHTS: Array[float] = [80.0, 17.0, 3.0]
## Most enemies alive in the arena at once before SPAWN_LIMIT skills.
const BASE_SPAWN_LIMIT := 5
## The spawn limit never goes above this, however many SPAWN_LIMIT ranks are bought. Arena
## decorations keep free tiles for this many enemies (ArenaDecor.max_blocked, P2-11).
const MAX_SPAWN_LIMIT := 12
## Added before rounding the spawn limit down, so float sums like 0.1 x 10 ranks reach 1.
const SPAWN_LIMIT_EPSILON := 0.000001
## Chance that a defeat in the special area also drops a rift drop, by CreatureDef.Tier
## (common, uncommon, rare), before RIFT_DROP_CHANCE skills (P4-11). Tuned in task P4-7.
const RIFT_DROP_CHANCE_BY_TIER: Array[float] = [0.02, 0.05, 0.10]
## Rift drops per successful roll. Material yield does not apply to it.
const RIFT_DROP_AMOUNT := 1


static func level_multiplier(level: int) -> float:
	return 1.0 + LEVEL_STEP * (clampi(level, 1, MAX_LEVEL) - 1)


## XP needed to go from `level` to `level + 1`. Returns INF at the cap.
static func xp_to_next(level: int) -> float:
	if level >= MAX_LEVEL:
		return INF
	return ceilf(XP_BASE * pow(XP_GROWTH, level))


static func xp_for_defeat(tier: int) -> float:
	return XP_PER_DEFEAT[clampi(tier, 0, XP_PER_DEFEAT.size() - 1)]


## Final stat of a team creature. `buff_mult` is the team's BUFF multiplier for this stat
## (see buff_multiplier); it multiplies the value after level, rainbow and skills.
static func team_stat(base: float, level: int, is_rainbow: bool, skill_mult: float = 1.0,
		buff_mult: float = 1.0) -> float:
	var value := base * level_multiplier(level) * skill_mult
	if is_rainbow:
		value *= RAINBOW_TEAM_MULT
	return value * buff_mult


## Multiplier one BUFF creature gives for one stat. Level, rainbow and BUFF_POWER skills grow
## only the bonus (the part of `base_mult` above x1), so the result is never below x1: each
## level past 1 adds BUFF_LEVEL_STEP of the base bonus, rainbow multiplies the bonus by
## RAINBOW_TEAM_MULT, and `power_mult` (1 + BUFF_POWER bonus, P4-12) multiplies it too.
## Example: base x1.2 at level 50 gives 1 + 0.2 x 1.49 = x1.298; rainbow x1.447.
static func buff_multiplier(base_mult: float, level: int, is_rainbow: bool,
		power_mult: float = 1.0) -> float:
	var bonus := maxf(base_mult - 1.0, 0.0)
	bonus *= 1.0 + BUFF_LEVEL_STEP * (clampi(level, 1, MAX_LEVEL) - 1)
	if is_rainbow:
		bonus *= RAINBOW_TEAM_MULT
	return 1.0 + bonus * maxf(power_mult, 0.0)


static func enemy_hp(base_hp: float, area_difficulty: float, is_rainbow: bool) -> float:
	var value := base_hp * area_difficulty
	if is_rainbow:
		value *= RAINBOW_ENEMY_HP_MULT
	return value


static func default_area_difficulty(order: int) -> float:
	return pow(AREA_DIFFICULTY_STEP, maxi(order, 1) - 1)


static func rainbow_chance(skill_mult: float = 1.0) -> float:
	return clampf(BASE_RAINBOW_CHANCE * skill_mult, 0.0, 1.0)


## Chance that a defeated enemy of `tier` in the special area also drops a rift drop.
## A rainbow enemy always drops one. Clamped to 0..1.
static func rift_drop_chance(tier: int, is_rainbow: bool, skill_mult: float = 1.0) -> float:
	if is_rainbow:
		return 1.0
	if tier < 0 or tier >= RIFT_DROP_CHANCE_BY_TIER.size():
		return 0.0
	return clampf(RIFT_DROP_CHANCE_BY_TIER[tier] * skill_mult, 0.0, 1.0)


## Seconds between spawns; a skill multiplier of 2.0 halves the base interval.
static func spawn_interval(skill_mult: float = 1.0) -> float:
	return maxf(BASE_SPAWN_INTERVAL / maxf(skill_mult, 0.01), MIN_SPAWN_INTERVAL)


## Most enemies on the board at once with `bonus` extra enemies from SPAWN_LIMIT skills.
## Fractions round down; the result stays from BASE_SPAWN_LIMIT to MAX_SPAWN_LIMIT.
static func spawn_limit(bonus: float = 0.0) -> int:
	return clampi(BASE_SPAWN_LIMIT + floori(bonus + SPAWN_LIMIT_EPSILON), BASE_SPAWN_LIMIT, MAX_SPAWN_LIMIT)


## Seconds between two attacks at `fire_rate` shots per second.
static func shot_interval(fire_rate: float) -> float:
	return 1.0 / maxf(fire_rate, MIN_FIRE_RATE)


## Damage of each SPREAD shot: one volley of `count` shots deals `damage` in total.
static func spread_shot_damage(damage: float, count: int = SPREAD_SHOTS) -> float:
	return damage / maxi(count, 1)


## Angle offsets (radians) of `count` shots spread evenly over `arc`, centred on 0.
static func spread_angles(count: int = SPREAD_SHOTS, arc: float = SPREAD_ARC) -> Array[float]:
	var out: Array[float] = []
	if count <= 1:
		out.append(0.0)
		return out
	for i in count:
		out.append(-arc / 2.0 + arc * i / (count - 1))
	return out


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
