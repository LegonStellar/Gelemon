class_name EconomySim
extends RefCounted
## Headless economy simulator (task P1-5, reworked in P4-7). A bot plays Gelemon through
## GameState for a number of simulated minutes and records when it buys upgrades, unlocks areas
## and reaches 100 %. Run it with tools/simulate.gd (see that file for the command line).
##
## Game rules come from the game itself: spawn interval (Stats.spawn_interval), the enemy limit
## (Stats.spawn_limit, the Spawner's own cap), the rarity mix (Stats.spawn_tier_weights), rainbow
## chance (Stats.rainbow_chance), enemy HP (Stats.enemy_hp), team stats (StatMath.team_stat and
## StatMath.buff_multiplier with the skill multipliers from Stats), XP, material yield and the
## rift drop (Stats), costs and purchases (GameState). Results that only change when a skill is
## bought, the team changes or a creature levels are cached; tests check the caches against Stats.
##
## Only the arena itself is a model (the MODEL constants below): enemies stand on random tiles
## of the area's board, the team walks to the nearest one, every attacker fires at it, SPREAD
## lands part of its fan on the target, and PULSE also hits the other enemies in its range.

# --- Model constants (the simulator's own) ---------------------------------------------
## Distance from the team to the nearest enemy, as a share of sqrt(board area / enemies): the
## expected nearest-neighbour distance of random points is 0.5 of that.
const SEEK_SPREAD := 0.5
## Share of a SPREAD volley's damage that lands on the aimed target (the centre shot plus the
## side shots at close range).
const SPREAD_HIT_SHARE := 0.6
## The bot reconsiders its team and area at least this often (and after every purchase,
## unlock or new rainbow).
const REPICK_SECONDS := 20.0
## The bot only travels when the new area is at least this much better (no flip-flopping).
const TRAVEL_MARGIN := 1.15
## Outside a run, team choice scores PULSE splash as if this share of the enemy limit stood on
## the board; during a run it uses the recent average number of enemies on the board.
const TEAM_FIELD_SHARE := 0.5
## Weight of the newest board count in that running average (per defeat).
const FIELD_AVERAGE_WEIGHT := 0.02
const DEFAULT_MINUTES := 300.0
const DEFAULT_SEED := 1
## Purchases closer together than this count as one upgrade moment in the pacing checks.
const SAME_MOMENT_SECONDS := 0.001

## Design targets (docs/DESIGN.md, Balance targets), used only to label the report.
const TARGET_EARLY_GAP_MIN := 20.0
const TARGET_EARLY_GAP_MAX := 60.0
const EARLY_MOMENTS := 10
const TARGET_MAX_GAP := 300.0
const TARGET_RIFT_OPEN := 3.0 * 3600.0
const TARGET_100_MIN := 4.0 * 3600.0
const TARGET_100_MAX := 5.0 * 3600.0
const TARGET_RIFT_TO_100_MIN := 3600.0
const TARGET_RIFT_TO_100_MAX := 7200.0
const TARGET_HITS_COMMON_MIN := 3.0
const TARGET_HITS_COMMON_MAX := 5.0
const TARGET_HITS_RARE_MIN := 10.0
const TARGET_HITS_RARE_MAX := 20.0
const TARGET_BUFFS_MIN := 2
const TARGET_BUFFS_MAX := 3

var seed_value: int = DEFAULT_SEED

# --- Results of the last run -------------------------------------------------
var minutes_played: float = 0.0
var time: float = 0.0
var kills: int = 0
## { "time", "skill", "rank", "cost", "material" }
var purchases: Array[Dictionary] = []
## { "time", "area", "common_hits", "rare_hits", "previous_common_hits", "best_hit", "team" }
var area_unlocks: Array[Dictionary] = []
## { "time", "area" }: every move of the bot to another area.
var area_visits: Array[Dictionary] = []
## { "time", "creature" }
var creature_unlocks: Array[Dictionary] = []
## { "time", "creature" }
var rainbows: Array[Dictionary] = []
## Seconds when the bot first entered the special area, or -1.
var rift_reached_at: float = -1.0
## Seconds when GameState reported 100 %, or -1.
var completed_at: float = -1.0
## Seconds when every skill node was at max rank, or -1.
var skills_done_at: float = -1.0
## Real seconds the last run took.
var real_seconds: float = 0.0
## Most enemies that stood on the board at once during the last run.
var max_field_seen: int = 0
## Running average of the enemies on the board when the team picks a target.
var _field_average: float = 1.0
## When 0 or more, team choice assumes this many enemies on the board (tests, planning).
var field_override: float = -1.0

# --- Run state ----------------------------------------------------------------
## Enemies on the field: { "id": StringName, "rainbow": bool, "hp": float, "dmg": float }
var _field: Array[Dictionary] = []
var _spawn_clock: float = 0.0
var _running: bool = false
var _team_dirty: bool = true
var _area_dirty: bool = true
var _next_repick: float = 0.0

# --- Caches (cleared by _on_skill_bought, team and level changes) -------------------
## "home area/tier/stat" -> Stats skill multiplier. Only purchases change it.
var _skill_mult: Dictionary = {}
## creature id -> Stats.buff_power(def). Only purchases change it.
var _buff_power: Dictionary = {}
## area id -> cached per-area numbers (see _area_info).
var _area_cache: Dictionary = {}
## Attackers of the current team: { "id", "style", "hit", "on_target", "rate", "range" }
var _attackers: Array[Dictionary] = []
var _team_speed: float = 0.0
var _team_range: float = 0.0
var _team_cache_ok: bool = false
## material -> cost of the cheapest rank it could buy now (prerequisites owned, not at max).
## Only purchases change it. Empty = recompute.
var _cheapest_cost: Dictionary = {}
## area id -> board area in pixels (never changes).
var _board_cache: Dictionary = {}
## True when some creature levelled since the bot last chose its team.
var _levels_changed: bool = false


## Starts a new game and plays `minutes` of simulated time, or until 100 %.
## Returns the same data as to_dict().
func run(minutes: float = DEFAULT_MINUTES) -> Dictionary:
	var started := Time.get_ticks_msec()
	_reset()
	minutes_played = minutes
	seed(seed_value)
	_connect_signals()
	_running = true
	# new_game() emits area_changed, which clears the field for the starter area.
	GameState.new_game()
	_clear_caches()
	_choose_team()
	_choose_area()
	var end_time := minutes * 60.0
	while time < end_time and not GameState.completed:
		if _field.is_empty():
			_advance(maxf(_spawn_interval() - _spawn_clock, 0.001))
			continue
		var index := _pick_target()
		var target: Dictionary = _field[index]
		var n := _field.size()
		_field_average = lerpf(_field_average, float(n), FIELD_AVERAGE_WEIGHT)
		var fight := _fight_seconds(target.hp - target.dmg)
		var seconds := seek_seconds(n) + fight
		if is_inf(seconds):
			push_error("EconomySim: the team does no damage, stopping.")
			break
		if time + seconds > end_time:
			time = end_time
			break
		_splash(index, fight)
		_advance(seconds)
		_field.remove_at(index)
		_defeat(target.id, target.rainbow)
		_defeat_splashed()
		_spend()
		if time >= _next_repick:
			_team_dirty = _team_dirty or _levels_changed
			_area_dirty = true
		if _team_dirty:
			_choose_team()
		if _area_dirty:
			_choose_area()
	_running = false
	_disconnect_signals()
	real_seconds = (Time.get_ticks_msec() - started) / 1000.0
	return to_dict()


# --- Cached game numbers ------------------------------------------------------------

func _clear_caches() -> void:
	_skill_mult.clear()
	_buff_power.clear()
	_area_cache.clear()
	_cheapest_cost.clear()
	_team_cache_ok = false


## Stats' skill multiplier for one team stat of `id` (StatMath.team_stat's skill_mult). With no
## area given, Stats matches a creature by its home area and tier, so creatures that share both
## share the cached value.
func _skill_mult_of(id: StringName, stat: StringName) -> float:
	var def := Content.creature(id)
	if not _running:
		return Stats.multiplier(SkillEffect.Kind.STAT_MULT, def, stat)
	var key := "%s/%d/%s" % [def.area_id, def.tier, stat]
	if not _skill_mult.has(key):
		_skill_mult[key] = Stats.multiplier(SkillEffect.Kind.STAT_MULT, def, stat)
	return _skill_mult[key]


func _buff_power_of(def: CreatureDef) -> float:
	if not _running:
		return Stats.buff_power(def)
	if not _buff_power.has(def.id):
		_buff_power[def.id] = Stats.buff_power(def)
	return _buff_power[def.id]


## Final stat of `id` before any team BUFF, the same formula as Stats.team_stat.
func raw_stat(id: StringName, stat: StringName) -> float:
	var def := Content.creature(id)
	if def == null:
		return 0.0
	return StatMath.team_stat(def.get(stat), GameState.level_of(id), GameState.is_rainbow(id), _skill_mult_of(id, stat))


## Product of the BUFF multipliers of `members` for `stat` (Stats.buff_multiplier_of).
func buff_of(members: Array[StringName], stat: StringName) -> float:
	var mult := 1.0
	for id in members:
		var def := Content.creature(id)
		if def == null or not def.is_buff() or not def.buffs.has(stat):
			continue
		mult *= StatMath.buff_multiplier(def.buffs[stat], GameState.level_of(id), GameState.is_rainbow(id), _buff_power_of(def))
	return mult


## Attackers of a team that would be `members`: per-hit damage, damage on the aimed target,
## fire rate and range, with the BUFF multipliers of `members`.
func attackers_of(members: Array[StringName]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var buffs := {}
	for stat in Stats.TEAM_STATS:
		buffs[stat] = buff_of(members, stat)
	for id in members:
		var def := Content.creature(id)
		if def == null or def.is_buff():
			continue
		var damage: float = raw_stat(id, &"damage") * buffs[&"damage"]
		var hit := damage
		var on_target := damage
		if def.attack_style == CreatureDef.AttackStyle.SPREAD:
			hit = StatMath.spread_shot_damage(damage)
			on_target = damage * SPREAD_HIT_SHARE
		out.append({
			"id": id,
			"style": def.attack_style,
			"hit": hit,
			"on_target": on_target,
			"rate": 1.0 / StatMath.shot_interval(raw_stat(id, &"fire_rate") * buffs[&"fire_rate"]),
			"range": raw_stat(id, &"attack_range") * buffs[&"attack_range"],
		})
	return out


func _team_snapshot() -> void:
	if _team_cache_ok and _running:
		return
	var members := GameState.team_members()
	_attackers = attackers_of(members)
	_team_speed = 0.0
	var speed_buff := buff_of(members, &"move_speed")
	for id in members:
		var def := Content.creature(id)
		_team_speed += raw_stat(id, &"move_speed") * (1.0 if def.is_buff() else speed_buff)
	_team_speed = _team_speed / members.size() if not members.is_empty() else 0.0
	_team_range = 0.0
	for a in _attackers:
		_team_range += a.range
	_team_range = _team_range / _attackers.size() if not _attackers.is_empty() else 0.0
	_team_cache_ok = true


## Board area in pixels of the current area (its grid of isometric tiles).
func board_area(area_id: StringName = GameState.current_area) -> float:
	if _board_cache.has(area_id):
		return _board_cache[area_id]
	var area := Content.area(area_id)
	var grid := area.grid_size if area else Vector2i(16, 16)
	_board_cache[area_id] = grid.x * grid.y * IsoTiles.TILE_SIZE.x * IsoTiles.TILE_SIZE.y * 0.5
	return _board_cache[area_id]


## Chance that an enemy on the board stands within `radius` of the team.
func _in_range_share(radius: float, area_id: StringName = GameState.current_area) -> float:
	return clampf(PI * radius * radius / board_area(area_id), 0.0, 1.0)


# --- Combat model ------------------------------------------------------------

## Damage per second of the whole team on one target (Stats.team_stat formulas, BUFFs included).
func team_dps() -> float:
	_team_snapshot()
	var total := 0.0
	for a in _attackers:
		total += a.on_target * a.rate
	return total


## team_dps() for a team that would be `members`.
func team_dps_of(members: Array[StringName]) -> float:
	var total := 0.0
	for a in attackers_of(members):
		total += a.on_target * a.rate
	return total


## Team choice score: damage per second, with PULSE counting the enemies its burst reaches
## (see _team_field()).
func team_score_of(members: Array[StringName]) -> float:
	var n := _team_field()
	var total := 0.0
	for a in attackers_of(members):
		var reach := 1.0
		if a.style == CreatureDef.AttackStyle.PULSE:
			reach += _in_range_share(a.range) * (n - 1.0)
		total += a.on_target * a.rate * reach
	return total


## Seconds to walk into range of the nearest of `enemies` enemies on the board.
func seek_seconds(enemies: int = 1, area_id: StringName = GameState.current_area) -> float:
	_team_snapshot()
	var distance := SEEK_SPREAD * sqrt(board_area(area_id) / maxf(enemies, 1.0))
	return maxf(distance - _team_range, 0.0) / maxf(_team_speed, 1.0)


## Seconds of firing to defeat a target with `hp` left: the whole team's damage on it, but no
## faster than if each attacker had to land whole hits on its own target (no overkill bonus).
func _fight_seconds(hp: float) -> float:
	_team_snapshot()
	if hp <= 0.0:
		return 0.0
	var focus := 0.0
	var separate := 0.0
	for a in _attackers:
		if a.on_target <= 0.0:
			continue
		focus += a.on_target * a.rate
		separate += a.rate / ceilf(hp / a.on_target)
	if focus <= 0.0:
		return INF
	return maxf(hp / focus, 1.0 / separate)


## Seconds the current team needs to find and defeat one enemy in an area.
func kill_seconds(creature_id: StringName, is_rainbow: bool, area_id: StringName = GameState.current_area) -> float:
	var fight := _fight_seconds(Stats.enemy_hp(creature_id, area_id, is_rainbow))
	return seek_seconds(1, area_id) + fight


## Hits the team's best attacker (largest damage per hit) needs to defeat a normal `creature_id`
## in `area_id`.
func hits_to_kill(creature_id: StringName, area_id: StringName) -> float:
	var best := best_hit()
	if best <= 0.0:
		return INF
	return ceilf(Stats.enemy_hp(creature_id, area_id, false) / best - 0.000001)


## Largest damage per hit among the team's attackers (one SPREAD shot is one hit).
func best_hit() -> float:
	_team_snapshot()
	var best := 0.0
	for a in _attackers:
		best = maxf(best, a.hit)
	return best


## PULSE attackers also hit the other enemies in range while the team fights for `fight` seconds.
func _splash(target_index: int, fight: float) -> void:
	for a in _attackers:
		if a.style != CreatureDef.AttackStyle.PULSE:
			continue
		var dealt: float = a.on_target * a.rate * fight * _in_range_share(a.range)
		for i in _field.size():
			if i != target_index:
				_field[i].dmg += dealt


func _defeat_splashed() -> void:
	var i := _field.size() - 1
	while i >= 0:
		var e: Dictionary = _field[i]
		if e.dmg >= e.hp:
			_field.remove_at(i)
			_defeat(e.id, e.rainbow)
		i -= 1


func _spawn_interval() -> float:
	return _area_info(GameState.current_area).interval


## The field cap: the game Spawner's own cap, Stats.spawn_limit().
func _spawn_cap() -> int:
	if not _running:
		return Stats.spawn_limit()
	return _area_info(GameState.current_area).limit


## Moves time on. Spawns follow the Spawner: one attempt per interval, and an attempt while
## the board is at the enemy limit is lost.
func _advance(seconds: float) -> void:
	time += seconds
	_spawn_clock += seconds
	var interval := _spawn_interval()
	while _spawn_clock >= interval:
		_spawn_clock -= interval
		if _field.size() < _spawn_cap():
			_spawn()


func _spawn() -> void:
	var info := _area_info(GameState.current_area)
	var pool: Array[CreatureDef] = info.pool
	if pool.is_empty():
		return
	var weights: Array[float] = info.weights
	var roll := randf() * float(info.total_weight)
	var def: CreatureDef = pool.back()
	for i in pool.size():
		roll -= weights[i]
		if roll < 0.0:
			def = pool[i]
			break
	var rainbow := randf() < float(info.rainbow)
	_field.append({"id": def.id, "rainbow": rainbow,
			"hp": Stats.enemy_hp(def.id, GameState.current_area, rainbow), "dmg": 0.0})
	max_field_seen = maxi(max_field_seen, _field.size())


## One defeat. New creatures and new rainbows go through GameState.on_enemy_defeated itself;
## other defeats use the same rules with Stats numbers cached until the next purchase.
func _defeat(id: StringName, was_rainbow: bool) -> void:
	kills += 1
	if not GameState.is_unlocked(id) or (was_rainbow and not GameState.is_rainbow(id)):
		GameState.on_enemy_defeated(id, was_rainbow)
		return
	var info := _area_info(GameState.current_area)
	var per: Dictionary = info.per_creature[id]
	GameState.add_xp(id, per.xp)
	if per.material != &"":
		GameState.add_material(per.material, roll_amount(per.yield))
	var chance: float = per.rift_rainbow if was_rainbow else per.rift
	if chance > 0.0 and (chance >= 1.0 or randf() < chance):
		GameState.add_material(info.rift_drop, StatMath.RIFT_DROP_AMOUNT)


## Whole materials for a yield (Stats.roll_material_amount's rule).
static func roll_amount(yield_amount: float) -> int:
	var whole := floori(yield_amount)
	return whole + (1 if randf() < yield_amount - whole else 0)


## Numbers of an area that only purchases change: spawn interval and limit, pool and spawn
## weights, rainbow chance, and per creature its HP, XP, material, yield and rift drop chance.
## With an area given, Stats' XP, yield and rift drop rules depend only on the creature's tier
## (AREA scope matches the area fought in), so they are asked once per tier.
func _area_info(area_id: StringName) -> Dictionary:
	if _running and _area_cache.has(area_id):
		return _area_cache[area_id]
	var pool := _sorted_pool(area_id)
	var weights := _weights_for(pool)
	var total := 0.0
	for w in weights:
		total += w
	var per_creature := {}
	var per_tier := {}
	for def in pool:
		if not per_tier.has(def.tier):
			per_tier[def.tier] = {
				"xp": Stats.xp_for_defeat(def, area_id),
				"yield": Stats.multiplier(SkillEffect.Kind.MATERIAL_YIELD, def, &"", area_id) * Stats.area_yield_boost(area_id),
				"rift": Stats.rift_drop_chance(def, false, area_id),
				"rift_rainbow": Stats.rift_drop_chance(def, true, area_id),
			}
		var home := Content.area(def.area_id)
		var entry: Dictionary = per_tier[def.tier].duplicate()
		entry.material = home.material_ids[def.tier] if home and def.tier < home.material_ids.size() else &""
		entry.hp = Stats.enemy_hp(def.id, area_id, false)
		per_creature[def.id] = entry
	var info := {
		"pool": pool,
		"weights": weights,
		"total_weight": total,
		"interval": Stats.spawn_interval(area_id),
		"limit": Stats.spawn_limit(),
		"rainbow": Stats.rainbow_chance(null, area_id),
		"rift_drop": Content.rift_drop_id(area_id),
		"per_creature": per_creature,
	}
	if _running:
		_area_cache[area_id] = info
	return info


# --- Bot decisions -------------------------------------------------------------

## Rainbow enemies the player still needs come first, then the quickest kill.
func _pick_target() -> int:
	var best := 0
	var best_need := false
	var best_hp := INF
	for i in _field.size():
		var e: Dictionary = _field[i]
		var need: bool = e.rainbow and not GameState.is_rainbow(e.id)
		var hp: float = e.hp - e.dmg
		if (need and not best_need) or (need == best_need and hp < best_hp):
			best = i
			best_need = need
			best_hp = hp
	return best


## Buys every affordable skill, cheapest first, as soon as it can.
func _spend() -> void:
	if _running and not _anything_affordable():
		return
	var ids: Array = Content.skills.keys()
	ids.sort()
	while true:
		var best_id: StringName = &""
		var best_cost := 0
		for id: StringName in ids:
			if not GameState.can_buy_skill(id):
				continue
			var cost := Content.skill(id).cost_at(GameState.skill_rank(id))
			if best_id == &"" or cost < best_cost:
				best_id = id
				best_cost = cost
		if best_id == &"":
			return
		var def := Content.skill(best_id)
		GameState.buy_skill(best_id)
		purchases.append({
			"time": time,
			"skill": String(best_id),
			"rank": GameState.skill_rank(best_id),
			"cost": best_cost,
			"material": String(def.cost_material),
		})
		if skills_done_at < 0.0 and not skills_left():
			skills_done_at = time


## True if some material reaches the cost of the cheapest skill rank it could buy now.
func _anything_affordable() -> bool:
	if _cheapest_cost.is_empty():
		for c in buyable_costs():
			var mat: StringName = c.material
			if not _cheapest_cost.has(mat) or c.cost < _cheapest_cost[mat]:
				_cheapest_cost[mat] = c.cost
		if _cheapest_cost.is_empty():
			_cheapest_cost[&""] = INF
	for material: StringName in _cheapest_cost:
		if material != &"" and GameState.material_count(material) >= _cheapest_cost[material]:
			return true
	return false


## Every skill rank the bot could work towards now (prerequisites owned, not at max rank):
## [{ "id", "material", "cost" }].
func buyable_costs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: StringName in Content.skills:
		var def := Content.skill(id)
		var rank := GameState.skill_rank(id)
		if rank >= def.max_rank:
			continue
		var ready := true
		for pre in def.prerequisites:
			if GameState.skill_rank(pre) < 1:
				ready = false
				break
		if ready:
			out.append({"id": id, "material": def.cost_material, "cost": def.cost_at(rank)})
	return out


## Fills the team (see best_team) and puts it in the slots if it differs.
func _choose_team() -> void:
	_team_dirty = false
	_levels_changed = false
	var best := best_team()
	var current := GameState.team_members()
	var same := current.size() == best.size()
	for id in best:
		if not current.has(id):
			same = false
	if same:
		return
	for i in GameState.team_slots:
		GameState.set_team_slot(i, best[i] if i < best.size() else &"")
	_team_cache_ok = false
	_area_dirty = true


## Greedy team: each slot gets the unlocked creature that raises team_score_of() the most, so a
## BUFF creature is worth what its multipliers add to the attackers already picked. Then each
## member is swapped for any bench creature while that raises the score (a BUFF creature may
## replace a weak attacker, and the other way round).
func best_team() -> Array[StringName]:
	var pool: Array[StringName] = []
	pool.assign(GameState.creatures.keys())
	pool.sort()
	var parts := {}
	var n := _team_field()
	for id in pool:
		parts[id] = _score_parts(id, n)
	var best: Array[StringName] = []
	while best.size() < GameState.team_slots and not pool.is_empty():
		var pick := 0
		var pick_score := -INF
		for i in pool.size():
			var trial := best.duplicate()
			trial.append(pool[i])
			var score := _fast_score(trial, parts)
			if score > pick_score:
				pick = i
				pick_score = score
		best.append(pool[pick])
		pool.remove_at(pick)
	var score_now := _fast_score(best, parts)
	var improved := true
	while improved:
		improved = false
		for slot in best.size():
			for i in pool.size():
				var trial := best.duplicate()
				trial[slot] = pool[i]
				var score := _fast_score(trial, parts)
				if score > score_now * 1.000001:
					pool[i] = best[slot]
					best = trial
					score_now = score
					improved = true
	return best


## Enemies on the board that team choice assumes: field_override if set, the running average
## during a run, else TEAM_FIELD_SHARE of the enemy limit.
func _team_field() -> float:
	if field_override >= 0.0:
		return maxf(field_override, 1.0)
	if _running:
		return maxf(_field_average, 1.0)
	return maxf(float(_spawn_cap()) * TEAM_FIELD_SHARE, 1.0)


## One creature's share of team_score_of(), split so teams can be scored without asking
## Stats again: its own damage, fire rate and range before BUFFs, or its BUFF multipliers.
func _score_parts(id: StringName, field: float) -> Dictionary:
	var def := Content.creature(id)
	var out := {"buff": def.is_buff(), "mults": {}}
	if def.is_buff():
		var single: Array[StringName] = [id]
		for stat in Stats.TEAM_STATS:
			out.mults[stat] = buff_of(single, stat)
		return out
	out.damage = raw_stat(id, &"damage")
	out.fire_rate = raw_stat(id, &"fire_rate")
	out.range = raw_stat(id, &"attack_range")
	out.share = SPREAD_HIT_SHARE if def.attack_style == CreatureDef.AttackStyle.SPREAD else 1.0
	out.pulse = def.attack_style == CreatureDef.AttackStyle.PULSE
	out.field = field
	return out


## team_score_of() from _score_parts() entries (the same formula).
func _fast_score(members: Array[StringName], parts: Dictionary) -> float:
	var damage_buff := 1.0
	var rate_buff := 1.0
	var range_buff := 1.0
	for id in members:
		var p: Dictionary = parts[id]
		if p.buff:
			damage_buff *= p.mults[&"damage"]
			rate_buff *= p.mults[&"fire_rate"]
			range_buff *= p.mults[&"attack_range"]
	var total := 0.0
	for id in members:
		var p: Dictionary = parts[id]
		if p.buff:
			continue
		var reach := 1.0
		if p.pulse:
			reach += _in_range_share(p.range * range_buff) * (p.field - 1.0)
		total += p.damage * damage_buff * p.share * 1.0 / StatMath.shot_interval(p.fire_rate * rate_buff) * reach
	return total


## Kills per second the current team manages in `area_id`: no more than it spawns, and no more
## than the team can defeat with the enemy limit on the board.
func kill_rate(area_id: StringName) -> float:
	_team_snapshot()
	var info := _area_info(area_id)
	var pool: Array[CreatureDef] = info.pool
	if pool.is_empty() or _attackers.is_empty():
		return 0.0
	var n: float = info.limit
	var weights: Array[float] = info.weights
	var total_weight: float = info.total_weight
	var focus := 0.0
	for a in _attackers:
		var reach := 1.0
		if a.style == CreatureDef.AttackStyle.PULSE:
			reach += _in_range_share(a.range, area_id) * (n - 1.0)
		focus += a.on_target * a.rate * reach
	var seconds := 0.0
	for i in pool.size():
		var hp: float = info.per_creature[pool[i].id].hp
		seconds += weights[i] / total_weight * (hp / focus + _separate_floor(hp))
	seconds += seek_seconds(int(n), area_id)
	return minf(1.0 / float(info.interval), 1.0 / maxf(seconds, 0.000001))


## The part of a kill that whole hits add on top of the team's focused damage (0 when the team
## needs many hits anyway, up to one shot interval when every attacker kills in one hit).
func _separate_floor(hp: float) -> float:
	var focus := 0.0
	var separate := 0.0
	for a in _attackers:
		if a.on_target <= 0.0:
			continue
		focus += a.on_target * a.rate
		separate += a.rate / ceilf(hp / a.on_target)
	if focus <= 0.0 or separate <= 0.0:
		return INF
	return maxf(1.0 / separate - hp / focus, 0.0)


## Spawn-weighted average seconds per kill in an area (1 / kill_rate).
func average_kill_seconds(area_id: StringName) -> float:
	var rate := kill_rate(area_id)
	return INF if rate <= 0.0 else 1.0 / rate


## Materials per second the current team earns in `area_id`: { material id -> amount }.
func income(area_id: StringName) -> Dictionary:
	var info := _area_info(area_id)
	var rate := kill_rate(area_id)
	var out := {}
	if rate <= 0.0:
		return out
	var pool: Array[CreatureDef] = info.pool
	var weights: Array[float] = info.weights
	var total_weight: float = info.total_weight
	var rainbow: float = info.rainbow
	for i in pool.size():
		var share := rate * weights[i] / total_weight
		var per: Dictionary = info.per_creature[pool[i].id]
		if per.material != &"":
			out[per.material] = out.get(per.material, 0.0) + share * per.yield
		if info.rift_drop != &"":
			var drop: float = (1.0 - rainbow) * per.rift + rainbow * per.rift_rainbow
			out[info.rift_drop] = out.get(info.rift_drop, 0.0) + share * drop
	return out


## Seconds until the bot could afford its next skill rank while playing `area_id`.
func seconds_to_next_purchase(area_id: StringName, wants: Array[Dictionary] = buyable_costs()) -> float:
	var earn := income(area_id)
	var best := INF
	for w in wants:
		var need: float = w.cost - GameState.material_count(w.material)
		if need <= 0.0:
			return 0.0
		var per_second: float = earn.get(w.material, 0.0)
		if per_second > 0.0:
			best = minf(best, need / per_second)
	return best


## New rainbows (and unlocks) per second the current team finds in `area_id`, counting only
## creatures that still need one.
func rainbow_rate(area_id: StringName) -> float:
	var info := _area_info(area_id)
	var rate := kill_rate(area_id)
	var pool: Array[CreatureDef] = info.pool
	var weights: Array[float] = info.weights
	var total_weight: float = info.total_weight
	var share := 0.0
	for i in pool.size():
		var id := pool[i].id
		if not GameState.is_rainbow(id):
			share += weights[i] / total_weight * (float(info.rainbow) + (0.0 if GameState.is_unlocked(id) else 1.0))
	return rate * share


## Where the bot plays. While skill ranks are left, the unlocked area where its next purchase
## comes soonest (ties: the higher area); once every rank is bought, the area that finds the
## missing rainbows fastest.
func best_area() -> StringName:
	return _best_of(area_scores())


func _best_of(scores: Dictionary) -> StringName:
	var best: StringName = GameState.current_area
	var best_score := -INF
	for area_id: StringName in scores:
		if scores[area_id] >= best_score:
			best = area_id
			best_score = scores[area_id]
	return best


## Higher is better: area id -> score (see best_area), unlocked areas in order.
func area_scores() -> Dictionary:
	var out := {}
	var wants := buyable_costs()
	for area in Content.areas_in_order():
		if not GameState.unlocked_areas.has(area.id):
			continue
		if wants.is_empty():
			out[area.id] = rainbow_rate(area.id)
		else:
			out[area.id] = -seconds_to_next_purchase(area.id, wants)
	return out


## Material of the skill rank the bot could afford soonest, farming each material in the
## unlocked area that earns it fastest. Empty when nothing is left.
func wanted_material() -> StringName:
	var earn := {}
	for area_id in GameState.unlocked_areas:
		var area_income := income(area_id)
		for material_id in area_income:
			earn[material_id] = maxf(earn.get(material_id, 0.0), area_income[material_id])
	var best: StringName = &""
	var best_seconds := INF
	for w in buyable_costs():
		var need: float = w.cost - GameState.material_count(w.material)
		var per_second: float = earn.get(w.material, 0.0)
		var seconds := 0.0 if need <= 0.0 else (need / per_second if per_second > 0.0 else INF)
		if best == &"" or seconds < best_seconds:
			best = w.material
			best_seconds = seconds
	return best


## True if some creature that spawns in `area_id` drops `material_id`
## (a defeat drops the material of the creature's own area and tier), or if it is the
## area's rift drop (P4-11).
func area_drops(area_id: StringName, material_id: StringName) -> bool:
	if Content.rift_drop_id(area_id) == material_id and material_id != &"":
		return true
	for def in Content.spawn_pool(area_id):
		var home := Content.area(def.area_id)
		if home and def.tier < home.material_ids.size() and home.material_ids[def.tier] == material_id:
			return true
	return false


func _choose_area() -> void:
	_area_dirty = false
	_next_repick = time + REPICK_SECONDS
	var scores := area_scores()
	var target := _best_of(scores)
	if target == GameState.current_area or not scores.has(GameState.current_area):
		if target != GameState.current_area:
			GameState.travel_to(target)
		return
	var here: float = scores[GameState.current_area]
	var there: float = scores[target]
	# Scores are negative waits (or positive rates): travel only for a clear gain.
	var better := there > 0.0 and there > here * TRAVEL_MARGIN if here > 0.0 else there * TRAVEL_MARGIN > here
	if better or is_inf(here):
		GameState.travel_to(target)


func _sorted_pool(area_id: StringName) -> Array[CreatureDef]:
	var pool := Content.spawn_pool(area_id)
	pool.sort_custom(func(a: CreatureDef, b: CreatureDef) -> bool: return a.id < b.id)
	return pool


## Spawn weight of each creature in `pool`: its tier's weight from Stats.spawn_tier_weights()
## (the game's weights, moved by RARITY_SHIFT skills, P4-14), shared by the creatures of that
## tier, as the Spawner picks a tier first and then a creature of it.
func _weights_for(pool: Array[CreatureDef]) -> Array[float]:
	var tier_weights := Stats.spawn_tier_weights()
	var per_tier: Array[int] = [0, 0, 0]
	for def in pool:
		per_tier[def.tier] += 1
	var weights: Array[float] = []
	for def in pool:
		weights.append(tier_weights[def.tier] / per_tier[def.tier])
	return weights


# --- EventBus listeners ----------------------------------------------------------

func _connect_signals() -> void:
	EventBus.creature_unlocked.connect(_on_creature_unlocked)
	EventBus.creature_became_rainbow.connect(_on_creature_became_rainbow)
	EventBus.creature_leveled.connect(_on_creature_leveled)
	EventBus.area_unlocked.connect(_on_area_unlocked)
	EventBus.area_changed.connect(_on_area_changed)
	EventBus.game_completed.connect(_on_game_completed)
	EventBus.skill_bought.connect(_on_skill_bought)
	EventBus.team_changed.connect(_on_team_changed)


func _disconnect_signals() -> void:
	EventBus.creature_unlocked.disconnect(_on_creature_unlocked)
	EventBus.creature_became_rainbow.disconnect(_on_creature_became_rainbow)
	EventBus.creature_leveled.disconnect(_on_creature_leveled)
	EventBus.area_unlocked.disconnect(_on_area_unlocked)
	EventBus.area_changed.disconnect(_on_area_changed)
	EventBus.game_completed.disconnect(_on_game_completed)
	EventBus.skill_bought.disconnect(_on_skill_bought)
	EventBus.team_changed.disconnect(_on_team_changed)


func _on_creature_unlocked(creature_id: StringName) -> void:
	creature_unlocks.append({"time": time, "creature": String(creature_id)})
	_team_dirty = true
	_area_dirty = true


func _on_creature_became_rainbow(creature_id: StringName) -> void:
	rainbows.append({"time": time, "creature": String(creature_id)})
	if GameState.is_on_team(creature_id):
		_team_cache_ok = false
	_team_dirty = true
	_area_dirty = true


## A level changes that creature's stats; the team is reconsidered at the next repick.
func _on_creature_leveled(creature_id: StringName, _new_level: int) -> void:
	_levels_changed = true
	if GameState.is_on_team(creature_id):
		_team_cache_ok = false


func _on_team_changed() -> void:
	_team_cache_ok = false


func _on_area_unlocked(area_id: StringName) -> void:
	var entry := {"time": time, "area": String(area_id), "best_hit": best_hit(),
			"team": Array(GameState.team_members()).map(func(s: StringName) -> String: return String(s))}
	entry.merge(unlock_hits(area_id))
	area_unlocks.append(entry)
	_area_dirty = true


## Hits the best attacker needs, now, against a common and the rare of `area_id`, and against a
## common of the area before it (-1 where there is none).
func unlock_hits(area_id: StringName) -> Dictionary:
	var out := {"common_hits": -1.0, "rare_hits": -1.0, "previous_common_hits": -1.0}
	var common := _creature_of_tier(area_id, CreatureDef.Tier.COMMON)
	var rare := _creature_of_tier(area_id, CreatureDef.Tier.RARE)
	if common != &"":
		out.common_hits = hits_to_kill(common, area_id)
	if rare != &"":
		out.rare_hits = hits_to_kill(rare, area_id)
	var area := Content.area(area_id)
	for other in Content.areas_in_order():
		if area and other.order == area.order - 1:
			var prev := _creature_of_tier(other.id, CreatureDef.Tier.COMMON)
			if prev != &"":
				out.previous_common_hits = hits_to_kill(prev, other.id)
	return out


func _creature_of_tier(area_id: StringName, tier: int) -> StringName:
	for def in _sorted_pool(area_id):
		if def.tier == tier:
			return def.id
	return &""


func _on_area_changed(area_id: StringName) -> void:
	area_visits.append({"time": time, "area": String(area_id)})
	var area := Content.area(area_id)
	if area and area.is_special and rift_reached_at < 0.0:
		rift_reached_at = time
	# The arena reloads: the Spawner clears the board and its timer.
	_field.clear()
	_spawn_clock = 0.0


## A purchase can change any cached number.
func _on_skill_bought(_skill_id: StringName, _rank: int) -> void:
	_clear_caches()
	_team_dirty = true
	_area_dirty = true


func _on_game_completed() -> void:
	if completed_at < 0.0:
		completed_at = time


func _reset() -> void:
	time = 0.0
	kills = 0
	purchases.clear()
	area_unlocks.clear()
	area_visits.clear()
	creature_unlocks.clear()
	rainbows.clear()
	rift_reached_at = -1.0
	completed_at = -1.0
	skills_done_at = -1.0
	max_field_seen = 0
	_field_average = 1.0
	_field.clear()
	_spawn_clock = 0.0
	_team_dirty = true
	_area_dirty = true
	_next_repick = 0.0
	_clear_caches()


# --- Report --------------------------------------------------------------------

## Purchase times with purchases made at the same moment merged into one "upgrade moment":
## the bot buys everything affordable at once, and that counts as one upgrade for pacing.
static func upgrade_moments(purchase_times: Array[float]) -> Array[float]:
	var moments: Array[float] = []
	for t in purchase_times:
		if moments.is_empty() or t - moments.back() > SAME_MOMENT_SECONDS:
			moments.append(t)
	return moments


## Seconds between upgrade moments: the first gap starts at 0. If `open_end` (skills are left to
## buy at the end), the time since the last moment is added as an open gap.
static func purchase_gaps(moment_times: Array[float], end_time: float, open_end: bool) -> Array[float]:
	var gaps: Array[float] = []
	var last := 0.0
	for t in moment_times:
		gaps.append(t - last)
		last = t
	if open_end:
		gaps.append(end_time - last)
	return gaps


## "m:ss", or "h:mm:ss" from one hour.
static func clock(seconds: float) -> String:
	if seconds < 0.0:
		return "-"
	var s := roundi(seconds)
	if s >= 3600:
		return "%d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]
	return "%d:%02d" % [s / 60, s % 60]


func skills_left() -> bool:
	for id in Content.skills:
		if GameState.skill_rank(id) < Content.skill(id).max_rank:
			return true
	return false


## Number of BUFF creatures in `members`.
static func buff_count(members: Array) -> int:
	var count := 0
	for id in members:
		var def := Content.creature(StringName(id))
		if def != null and def.is_buff():
			count += 1
	return count


## Pacing numbers: early (first EARLY_MOMENTS gaps) median and longest, and the longest later gap.
static func pacing(gaps: Array[float]) -> Dictionary:
	var early: Array[float] = gaps.slice(0, mini(EARLY_MOMENTS, gaps.size()))
	var later: Array[float] = gaps.slice(mini(EARLY_MOMENTS, gaps.size()))
	var sorted_early := early.duplicate()
	sorted_early.sort()
	return {
		"early_median": sorted_early[sorted_early.size() / 2] if not sorted_early.is_empty() else -1.0,
		"early_longest": sorted_early.back() if not sorted_early.is_empty() else -1.0,
		"later_longest": later.max() if not later.is_empty() else -1.0,
	}


func to_dict() -> Dictionary:
	var times: Array[float] = []
	for p in purchases:
		times.append(p.time)
	var moments := upgrade_moments(times)
	var gaps := purchase_gaps(moments, time, skills_left())
	var team := Array(GameState.team_members()).map(func(s: StringName) -> String: return String(s))
	return {
		"seed": seed_value,
		"minutes": minutes_played,
		"ended_at": time,
		"real_seconds": real_seconds,
		"kills": kills,
		"completion": GameState.completion(),
		"completed_at": completed_at,
		"rift_reached_at": rift_reached_at,
		"skills_done_at": skills_done_at,
		"purchases": purchases.duplicate(true),
		"upgrade_moments": moments,
		"purchase_gaps": gaps,
		"pacing": pacing(gaps),
		"area_unlocks": area_unlocks.duplicate(true),
		"area_visits": area_visits.duplicate(true),
		"creature_unlocks": creature_unlocks.duplicate(true),
		"rainbows": rainbows.duplicate(true),
		"team": team,
		"team_buffs": buff_count(team),
		"field_average": _field_average,
		"max_field": max_field_seen,
	}


static func _ok(good: bool) -> String:
	return "OK" if good else "MISS"


## Plain-text report of the last run, with the design targets marked OK or MISS.
func format_report(with_purchases: bool = true) -> String:
	var d := to_dict()
	var lines: PackedStringArray = []
	lines.append("Gelemon economy simulation: seed %d, %s simulated, ended at %s%s, %.1f s real" % [
		seed_value, clock(minutes_played * 60.0), clock(time),
		" (100 % reached)" if completed_at >= 0.0 else "", real_seconds])
	lines.append("Model: spawn interval %.2f s at the start (floor %.2f s), enemy limit %d to %d, tier weights %s now. Kills: %d. Completion: %.1f %%." % [
		StatMath.BASE_SPAWN_INTERVAL, StatMath.MIN_SPAWN_INTERVAL, StatMath.BASE_SPAWN_LIMIT, StatMath.MAX_SPAWN_LIMIT,
		"/".join(PackedStringArray(Stats.spawn_tier_weights().map(func(w: float) -> String: return str(roundi(w))))),
		kills, d.completion * 100.0])
	if with_purchases:
		lines.append("")
		lines.append("Skill purchases")
		lines.append("  %-9s %-7s %-22s %-5s %s" % ["time", "gap", "skill", "rank", "cost"])
		var previous := 0.0
		for p in purchases:
			lines.append("  %-9s %-7s %-22s %-5d %d %s" % [clock(p.time), clock(p.time - previous), p.skill, p.rank, p.cost, p.material])
			previous = p.time
		if purchases.is_empty():
			lines.append("  (none)")
	lines.append("")
	var gaps: Array[float] = d.purchase_gaps
	var pace: Dictionary = d.pacing
	lines.append("Pacing (targets from docs/DESIGN.md, Balance targets; purchases at the same moment count as one upgrade)")
	if gaps.is_empty():
		lines.append("  Early upgrades: none bought  MISS")
	else:
		var early: Array[float] = gaps.slice(0, mini(EARLY_MOMENTS, gaps.size()))
		var in_range := 0
		for g in early:
			if g >= TARGET_EARLY_GAP_MIN and g <= TARGET_EARLY_GAP_MAX:
				in_range += 1
		lines.append("  First %d upgrade moments: median gap %s, longest %s, %d of %d within %s-%s  %s" % [
			early.size(), clock(pace.early_median), clock(pace.early_longest), in_range, early.size(),
			clock(TARGET_EARLY_GAP_MIN), clock(TARGET_EARLY_GAP_MAX),
			_ok(pace.early_median >= TARGET_EARLY_GAP_MIN and pace.early_median <= TARGET_EARLY_GAP_MAX)])
	var longest := 0.0
	var longest_at := 0.0
	var last := 0.0
	for i in gaps.size():
		if i >= EARLY_MOMENTS and gaps[i] > longest:
			longest = gaps[i]
			longest_at = last
		last += gaps[i]
	var open_note := " (still waiting at the end)" if skills_left() and not gaps.is_empty() and longest == gaps.back() else ""
	lines.append("  Longest mid/late gap without an upgrade: %s starting at %s%s (target <= %s)  %s" % [
		clock(longest), clock(longest_at), open_note, clock(TARGET_MAX_GAP), _ok(longest <= TARGET_MAX_GAP)])
	if not skills_left():
		lines.append("  Every skill node is at max rank (at %s)." % clock(skills_done_at))
	var rift_open := -1.0
	for u in area_unlocks:
		var a := Content.area(StringName(u.area))
		if a and a.is_special:
			rift_open = u.time
	lines.append("  Rift opens at %s (target about %s)" % [clock(rift_open), clock(TARGET_RIFT_OPEN)])
	if rift_reached_at < 0.0:
		lines.append("  Rift to 100 %%: not measured, the special area was never reached (target %s-%s)" % [
			clock(TARGET_RIFT_TO_100_MIN), clock(TARGET_RIFT_TO_100_MAX)])
	elif completed_at < 0.0:
		lines.append("  Rift to 100 %%: not reached, %s in the rift so far (target %s-%s)  MISS" % [
			clock(time - rift_reached_at), clock(TARGET_RIFT_TO_100_MIN), clock(TARGET_RIFT_TO_100_MAX)])
	else:
		var span := completed_at - rift_reached_at
		lines.append("  Rift to 100 %%: %s (target %s-%s)  %s" % [
			clock(span), clock(TARGET_RIFT_TO_100_MIN), clock(TARGET_RIFT_TO_100_MAX),
			_ok(span >= TARGET_RIFT_TO_100_MIN and span <= TARGET_RIFT_TO_100_MAX)])
	if completed_at < 0.0:
		lines.append("  Time to 100 %%: not reached in %s (target %s-%s)" % [clock(time), clock(TARGET_100_MIN),
			clock(TARGET_100_MAX)])
	else:
		lines.append("  Time to 100 %%: %s (target %s-%s)  %s" % [clock(completed_at), clock(TARGET_100_MIN),
			clock(TARGET_100_MAX), _ok(completed_at >= TARGET_100_MIN and completed_at <= TARGET_100_MAX)])
	lines.append("")
	lines.append("Areas (hits from the best attacker at the moment the area unlocks)")
	for area in Content.areas_in_order():
		var unlock: Dictionary = {}
		for u in area_unlocks:
			if u.area == String(area.id):
				unlock = u
		var visited_at := -1.0
		for v in area_visits:
			if v.area == String(area.id):
				visited_at = v.time
				break
		if area.id == GameState.STARTER_AREA:
			lines.append("  %-10s unlocked 0:00      first visit 0:00" % area.id)
			continue
		if unlock.is_empty():
			lines.append("  %-10s unlocked never" % area.id)
			continue
		var common_ok: bool = unlock.common_hits >= TARGET_HITS_COMMON_MIN and unlock.common_hits <= TARGET_HITS_COMMON_MAX
		var rare_ok: bool = unlock.rare_hits >= TARGET_HITS_RARE_MIN and unlock.rare_hits <= TARGET_HITS_RARE_MAX
		lines.append("  %-10s unlocked %-9s first visit %-9s common %d hits, rare %d hits, previous common %d  %s" % [
			area.id, clock(unlock.time), clock(visited_at), unlock.common_hits, unlock.rare_hits,
			unlock.previous_common_hits, _ok(common_ok and rare_ok and unlock.previous_common_hits <= 1.0)])
	lines.append("")
	lines.append("Creatures: %d of %d unlocked, %d rainbow" % [
		GameState.creatures.size(), Content.creatures.size(), rainbows.size()])
	for c in creature_unlocks:
		var rainbow_at := -1.0
		for r in rainbows:
			if r.creature == c.creature:
				rainbow_at = r.time
		lines.append("  %-12s unlocked %-9s rainbow %-9s level %d" % [
			c.creature, clock(c.time), clock(rainbow_at) if rainbow_at >= 0.0 else "no", GameState.level_of(StringName(c.creature))])
	lines.append("Final team: %s (%d BUFF, target %d-%d)  %s" % [", ".join(PackedStringArray(d.team)), d.team_buffs,
		TARGET_BUFFS_MIN, TARGET_BUFFS_MAX, _ok(d.team_buffs >= TARGET_BUFFS_MIN and d.team_buffs <= TARGET_BUFFS_MAX)])
	return "\n".join(lines)
