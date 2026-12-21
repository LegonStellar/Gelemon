extends Node
## Final numbers for the running game: StatMath formulas plus the player's skill bonuses.
## Every system asks here; nothing else adds up skill effects.

const TEAM_STATS: Array[StringName] = [&"damage", &"fire_rate", &"attack_range", &"move_speed"]

## Team stat -> product of every BUFF team member's multiplier for it (missing = x1).
var _buff_mults: Dictionary[StringName, float] = {}
## True when the team, or a BUFF member's level or rainbow, changed since the last refresh.
var _buffs_dirty: bool = true


func _ready() -> void:
	# SIGNAL ORDER: these handlers only mark the team's BUFF cache stale; the next read
	# recomputes it. That is correct only because Stats is an autoload, so it connects to
	# these signals before any scene node does, and Godot calls handlers in connection order.
	# Anything new that reads team stats in response to team_changed, game_loaded,
	# creature_leveled or creature_became_rainbow must connect AFTER Stats (any scene node
	# does). An autoload placed before Stats in project.godot that reads team stats from these
	# signals would get the old buffs.
	EventBus.team_changed.connect(mark_buffs_dirty)
	EventBus.game_loaded.connect(mark_buffs_dirty)
	EventBus.creature_leveled.connect(_on_creature_changed)
	EventBus.creature_became_rainbow.connect(_on_creature_changed)
	# A BUFF_POWER rank changes the team buff (P4-12).
	EventBus.skill_bought.connect(_on_skill_bought)
	mark_buffs_dirty()


## Final stat of a team creature, e.g. Stats.team_stat(&"mossling", &"damage").
## An attacking creature on the team also gets the team's BUFF multiplier (DESIGN.md, Creatures).
func team_stat(creature_id: StringName, stat: StringName) -> float:
	var def := Content.creature(creature_id)
	if def == null or not stat in TEAM_STATS:
		return 0.0
	var buff := 1.0
	if not def.is_buff() and GameState.is_on_team(creature_id):
		buff = team_buff_multiplier(stat)
	return _final_team_stat(def, stat, buff)


## Final stat `creature_id` would have if the team were `members` (the creature's own level,
## rainbow and skills, plus the BUFF multiplier of `members` if it is one of them and attacks).
## For planning (the economy simulator); the game reads team_stat().
func team_stat_with(creature_id: StringName, stat: StringName, members: Array[StringName]) -> float:
	var def := Content.creature(creature_id)
	if def == null or not stat in TEAM_STATS:
		return 0.0
	var buff := 1.0
	if not def.is_buff() and members.has(creature_id):
		buff = buff_multiplier_of(members, stat)
	return _final_team_stat(def, stat, buff)


## Multiplier the BUFF creatures on the team give every attacking member for `stat`.
## Several BUFF creatures stack by multiplying. x1 when there is none.
func team_buff_multiplier(stat: StringName) -> float:
	if _buffs_dirty:
		refresh_buffs()
	return _buff_mults.get(stat, 1.0)


## Multiplier the BUFF creatures among `members` give for `stat` (product, x1 when none).
## Uses each creature's current level and rainbow from GameState, and its BUFF_POWER skills.
func buff_multiplier_of(members: Array[StringName], stat: StringName) -> float:
	var mult := 1.0
	for id in members:
		var def := Content.creature(id)
		if def == null or not def.is_buff() or not def.buffs.has(stat):
			continue
		mult *= StatMath.buff_multiplier(def.buffs[stat], GameState.level_of(id), GameState.is_rainbow(id),
				buff_power(def))
	return mult


## Multiplier on the bonus part of a BUFF creature's boosts (P4-12): 1 plus its BUFF_POWER
## effects, ALL scope and AREA scope matching the creature's home area (designer, P4-6:
## team effects check the home area). 1 for a creature that is not BUFF.
func buff_power(def: CreatureDef) -> float:
	if def == null or not def.is_buff():
		return 1.0
	return multiplier(SkillEffect.Kind.BUFF_POWER, def)


## Recomputes the team's BUFF multipliers now. Runs on its own the next time one is read
## after the team changes or a BUFF member levels up or turns rainbow; call it directly
## after changing Content or GameState without a signal (tests).
func refresh_buffs() -> void:
	_buffs_dirty = false
	_buff_mults.clear()
	var members := GameState.team_members()
	for id in members:
		var def := Content.creature(id)
		if def == null or not def.is_buff():
			continue
		for stat in def.buffs:
			if not stat in TEAM_STATS:
				push_warning("Creature %s buffs unknown stat %s" % [id, stat])
	for stat in TEAM_STATS:
		_buff_mults[stat] = buff_multiplier_of(members, stat)


## Makes the next read recompute the team's BUFF multipliers.
func mark_buffs_dirty() -> void:
	_buffs_dirty = true


func _final_team_stat(def: CreatureDef, stat: StringName, buff: float) -> float:
	var base: float = def.get(stat)
	return StatMath.team_stat(
		base,
		GameState.level_of(def.id),
		GameState.is_rainbow(def.id),
		multiplier(SkillEffect.Kind.STAT_MULT, def, stat),
		buff,
	)


func _on_skill_bought(skill_id: StringName, _rank: int) -> void:
	var def := Content.skill(skill_id)
	if def == null:
		return
	for effect in def.effects:
		if effect.kind == SkillEffect.Kind.BUFF_POWER:
			_buffs_dirty = true


func _on_creature_changed(creature_id: StringName, _level: int = 0) -> void:
	var def := Content.creature(creature_id)
	if def != null and def.is_buff() and GameState.is_on_team(creature_id):
		_buffs_dirty = true


func enemy_hp(creature_id: StringName, area_id: StringName, is_rainbow: bool) -> float:
	var def := Content.creature(creature_id)
	var area := Content.area(area_id)
	if def == null or area == null:
		return 0.0
	return StatMath.enemy_hp(def.hp, area.enemy_difficulty(), is_rainbow)


## Rainbow chance for one spawn in `spawn_area_id`. RAINBOW_CHANCE effects are global (P4-14:
## only ALL scope counts). The area's rainbow boost (AreaDef.rainbow_boost, P4-6; no area: no
## boost) sets the starting chance and the skills move it to the cap
## (StatMath.area_rainbow_chance). `creature` is kept for callers that pass it; the chance no
## longer depends on it.
func rainbow_chance(_creature: CreatureDef = null, spawn_area_id: StringName = &"") -> float:
	return StatMath.area_rainbow_chance(global_bonus(SkillEffect.Kind.RAINBOW_CHANCE),
			area_rainbow_boost(spawn_area_id))


## XP a creature gives when defeated in `area_id`: the tier's XP, times its XP_RATE skills,
## times that area's XP boost (AreaDef.xp_boost, P4-6). AREA-scoped effects match the area
## fought in (designer, P4-6). No area: the creature's home area is matched and no area boost.
func xp_for_defeat(creature: CreatureDef, area_id: StringName = &"") -> float:
	if creature == null:
		return 0.0
	return StatMath.xp_for_defeat(creature.tier) \
			* multiplier(SkillEffect.Kind.XP_RATE, creature, &"", area_id) \
			* area_xp_boost(area_id)


## Chance that `creature`, defeated in `area_id`, also drops the area's rift drop (P4-11).
## 0 outside the special area (or a special area with no rift drop). A rainbow enemy always
## drops one; otherwise the tier's chance times its RIFT_DROP_CHANCE skills.
func rift_drop_chance(creature: CreatureDef, was_rainbow: bool, area_id: StringName) -> float:
	if creature == null or Content.rift_drop_id(area_id) == &"":
		return 0.0
	return StatMath.rift_drop_chance(creature.tier, was_rainbow,
			multiplier(SkillEffect.Kind.RIFT_DROP_CHANCE, creature, &"", area_id))


## Multiplier on XP per defeat in an area (1 for an unknown area or no area).
func area_xp_boost(area_id: StringName) -> float:
	var area := Content.area(area_id)
	return area.xp_boost if area != null else 1.0


## Multiplier on the rainbow chance of a spawn in an area (1 for an unknown area or no area).
func area_rainbow_boost(area_id: StringName) -> float:
	var area := Content.area(area_id)
	return area.rainbow_boost if area != null else 1.0


## Multiplier on the material yield of a drop in an area (1 for an unknown area or no area).
func area_yield_boost(area_id: StringName) -> float:
	var area := Content.area(area_id)
	return area.yield_boost if area != null else 1.0


## Seconds between enemy spawns in `area_id` (default: the current area). The spawner (P2-3)
## asks here. SPAWN_RATE effects with ALL scope and with AREA scope matching `area_id` add up
## (like every other effect); TIER scope never applies. The StatMath floor still holds.
func spawn_interval(area_id: StringName = &"") -> float:
	return StatMath.spawn_interval(1.0 + _area_bonus(SkillEffect.Kind.SPAWN_RATE, area_id))


## Most enemies on the board at once, in every area. The spawner asks here (P4-12). Only
## SPAWN_LIMIT effects with ALL scope count (P4-14). Stays within StatMath's base and maximum.
func spawn_limit() -> int:
	return StatMath.spawn_limit(global_bonus(SkillEffect.Kind.SPAWN_LIMIT))


## Summed RARITY_SHIFT value of every bought rank (P4-14, global only).
func rarity_shift() -> float:
	return global_bonus(SkillEffect.Kind.RARITY_SHIFT)


## Spawn weight of each tier (common, uncommon, rare) after RARITY_SHIFT skills. The spawner
## and the economy simulator pick tiers with it.
func spawn_tier_weights() -> Array[float]:
	return StatMath.spawn_tier_weights(rarity_shift())


## Sum of every bought effect of `kind` with ALL scope (value per rank x rank). For the
## global-only kinds (P4-14): rainbow chance, spawn limit and rarity shift.
func global_bonus(kind: SkillEffect.Kind) -> float:
	var bonus := 0.0
	for skill_id in GameState.skills:
		var rank: int = GameState.skills[skill_id]
		var def := Content.skill(skill_id)
		if def == null or rank <= 0:
			continue
		for effect in def.effects:
			if effect.kind == kind and effect.scope == SkillEffect.Scope.ALL:
				bonus += effect.value_per_rank * rank
	return bonus


## Sum of every bought effect of `kind` with ALL scope, or AREA scope naming `area_id`
## (default: the current area). For effects on the area itself (spawn rate).
func _area_bonus(kind: SkillEffect.Kind, area_id: StringName = &"") -> float:
	var area: StringName = area_id if area_id != &"" else GameState.current_area
	var bonus := 0.0
	for skill_id in GameState.skills:
		var rank: int = GameState.skills[skill_id]
		var def := Content.skill(skill_id)
		if def == null or rank <= 0:
			continue
		for effect in def.effects:
			if effect.kind != kind:
				continue
			if effect.scope == SkillEffect.Scope.ALL \
					or (effect.scope == SkillEffect.Scope.AREA and effect.scope_id == area):
				bonus += effect.value_per_rank * rank
	return bonus


## Whole materials per drop; a yield of 1.4 gives 1, plus 1 more 40 % of the time.
## `area_id` is where the enemy was defeated: its yield boost (AreaDef.yield_boost, P4-6)
## multiplies the yield, and AREA-scoped effects match it (the area fought in, designer, P4-6).
## No area: the creature's home area is matched and no area boost.
func roll_material_amount(creature: CreatureDef, area_id: StringName = &"") -> int:
	var yield_amount := multiplier(SkillEffect.Kind.MATERIAL_YIELD, creature, &"", area_id) \
			* area_yield_boost(area_id)
	var whole := floori(yield_amount)
	return whole + (1 if randf() < yield_amount - whole else 0)


## 1.0 plus the sum of every bought effect of `kind` that applies to `creature`.
## `stat` only matters for STAT_MULT. A null creature matches only ALL-scope effects (and
## AREA scope when `area_id` is given); TIER scope matches creatures of that tier.
## A non-empty `area_id` replaces the creature's home area when matching AREA scope.
func multiplier(kind: SkillEffect.Kind, creature: CreatureDef = null, stat: StringName = &"",
		area_id: StringName = &"") -> float:
	var bonus := 0.0
	for skill_id in GameState.skills:
		var rank: int = GameState.skills[skill_id]
		var def := Content.skill(skill_id)
		if def == null or rank <= 0:
			continue
		for effect in def.effects:
			if effect.kind != kind:
				continue
			if kind == SkillEffect.Kind.STAT_MULT and effect.stat != stat:
				continue
			if not _in_scope(effect, creature, area_id):
				continue
			bonus += effect.value_per_rank * rank
	return 1.0 + bonus


func _in_scope(effect: SkillEffect, creature: CreatureDef, area_id: StringName = &"") -> bool:
	match effect.scope:
		SkillEffect.Scope.ALL:
			return true
		SkillEffect.Scope.AREA:
			if area_id != &"":
				return area_id == effect.scope_id
			return creature != null and creature.area_id == effect.scope_id
		SkillEffect.Scope.TIER:
			return creature != null and creature.tier == effect.tier
	return false
