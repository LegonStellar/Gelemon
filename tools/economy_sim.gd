class_name EconomySim
extends RefCounted
## Headless economy simulator (task P1-5). A simple bot plays Gelemon through GameState for a
## number of simulated minutes and records when it buys upgrades, unlocks areas and reaches 100 %.
## Run it with tools/simulate.gd (see that file for the command line).
##
## The arena (spawner P2-3, team P2-4) does not exist yet, so combat is a small model:
## enemies spawn every Stats.spawn_interval() seconds up to _spawn_cap(), the whole team focuses one
## target, and a kill takes "seek time + enemy HP / team damage per second". Every game number
## (stats, levels, XP, HP, drops, costs, skill bonuses) comes from StatMath, Stats and the data,
## so the simulator follows balance changes without edits. Only the model constants below are
## the simulator's own; align them with the spawner once P2-3 lands.

## Most enemies on the field at once before SPAWN_LIMIT skills. Model assumption; the
## SPAWN_LIMIT ranks bought (Stats.spawn_limit above StatMath.BASE_SPAWN_LIMIT) add to it.
const SPAWN_CAP := 10
## Seconds the team needs to reach the next target at REFERENCE_MOVE_SPEED.
const SEEK_SECONDS := 1.0
const REFERENCE_MOVE_SPEED := 120.0
## The bot moves to the highest unlocked area where an average enemy dies within this many seconds.
const MAX_AVERAGE_KILL_SECONDS := 6.0
const DEFAULT_MINUTES := 180.0
const DEFAULT_SEED := 1
## Purchases closer together than this count as one upgrade moment in the pacing checks.
const SAME_MOMENT_SECONDS := 0.001

## Design targets (docs/DESIGN.md), used only to label the report.
const TARGET_EARLY_GAP_MIN := 20.0
const TARGET_EARLY_GAP_MAX := 60.0
const EARLY_MOMENTS := 10
const TARGET_MAX_GAP := 180.0
const TARGET_RIFT_TO_100_MIN := 3600.0
const TARGET_RIFT_TO_100_MAX := 7200.0

var seed_value: int = DEFAULT_SEED

# --- Results of the last run -------------------------------------------------
var minutes_played: float = 0.0
var time: float = 0.0
var kills: int = 0
## { "time", "skill", "rank", "cost", "material" }
var purchases: Array[Dictionary] = []
## { "time", "area" }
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

# --- Run state ----------------------------------------------------------------
## Enemies on the field: { "id": StringName, "rainbow": bool }
var _field: Array[Dictionary] = []
var _spawn_clock: float = 0.0
var _pool: Array[CreatureDef] = []
var _pool_weights: Array[float] = []
var _team_dirty: bool = true
var _area_dirty: bool = true


## Starts a new game and plays `minutes` of simulated time, or until 100 %.
## Returns the same data as to_dict().
func run(minutes: float = DEFAULT_MINUTES) -> Dictionary:
	_reset()
	minutes_played = minutes
	seed(seed_value)
	_connect_signals()
	# new_game() emits area_changed, which runs _on_area_changed for the starter area.
	GameState.new_game()
	_choose_team()
	_choose_area()
	var end_time := minutes * 60.0
	while time < end_time and not GameState.completed:
		if _field.is_empty():
			_advance(maxf(_spawn_interval() - _spawn_clock, 0.001))
			continue
		var index := _pick_target()
		var target: Dictionary = _field[index]
		var seconds := kill_seconds(target.id, target.rainbow)
		if is_inf(seconds):
			push_error("EconomySim: the team does no damage, stopping.")
			break
		if time + seconds > end_time:
			time = end_time
			break
		_advance(seconds)
		_field.remove_at(index)
		GameState.on_enemy_defeated(target.id, target.rainbow)
		kills += 1
		_spend()
		if _team_dirty:
			_choose_team()
		if _area_dirty:
			_choose_area()
	_disconnect_signals()
	return to_dict()


# --- Combat model ------------------------------------------------------------

## Damage per second of the whole team: sum of damage x fire rate of every attacking member.
## Stats.team_stat already includes the team's BUFF multipliers; BUFF members deal no damage.
func team_dps() -> float:
	var total := 0.0
	for id in GameState.team_members():
		var def := Content.creature(id)
		if def != null and def.is_buff():
			continue
		total += Stats.team_stat(id, &"damage") * Stats.team_stat(id, &"fire_rate")
	return total


## team_dps() for a team that would be `members` (through Stats.team_stat_with, same formulas).
func team_dps_of(members: Array[StringName]) -> float:
	var total := 0.0
	for id in members:
		var def := Content.creature(id)
		if def == null or def.is_buff():
			continue
		total += Stats.team_stat_with(id, &"damage", members) * Stats.team_stat_with(id, &"fire_rate", members)
	return total


## Seconds to walk to the next target, from the team's average move speed.
func seek_seconds() -> float:
	var members := GameState.team_members()
	if members.is_empty():
		return SEEK_SECONDS
	var speed := 0.0
	for id in members:
		speed += Stats.team_stat(id, &"move_speed")
	speed /= members.size()
	return SEEK_SECONDS * REFERENCE_MOVE_SPEED / maxf(speed, 1.0)


## Seconds the current team needs to find and defeat one enemy in the current area.
func kill_seconds(creature_id: StringName, is_rainbow: bool, area_id: StringName = GameState.current_area) -> float:
	var dps := team_dps()
	if dps <= 0.0:
		return INF
	return seek_seconds() + Stats.enemy_hp(creature_id, area_id, is_rainbow) / dps


## Spawn-weighted average kill time of a normal enemy in an area.
func average_kill_seconds(area_id: StringName) -> float:
	var pool := _sorted_pool(area_id)
	var weights := _weights_for(pool)
	var total_weight := 0.0
	var total := 0.0
	for i in pool.size():
		total += weights[i] * kill_seconds(pool[i].id, false, area_id)
		total_weight += weights[i]
	return INF if total_weight <= 0.0 else total / total_weight


func _spawn_interval() -> float:
	return Stats.spawn_interval()


## The model's field cap in the current area: SPAWN_CAP plus the extra enemies from
## SPAWN_LIMIT skills (P4-12), the same bonus the game's spawner gets from Stats.
func _spawn_cap() -> int:
	return SPAWN_CAP + Stats.spawn_limit() - StatMath.BASE_SPAWN_LIMIT


func _advance(seconds: float) -> void:
	time += seconds
	_spawn_clock += seconds
	var interval := _spawn_interval()
	while _spawn_clock >= interval:
		_spawn_clock -= interval
		if _field.size() < _spawn_cap():
			_spawn()


func _spawn() -> void:
	if _pool.is_empty():
		return
	var total := 0.0
	for w in _pool_weights:
		total += w
	var roll := randf() * total
	var def: CreatureDef = _pool.back()
	for i in _pool.size():
		roll -= _pool_weights[i]
		if roll < 0.0:
			def = _pool[i]
			break
	_field.append({"id": def.id, "rainbow": randf() < Stats.rainbow_chance(def, GameState.current_area)})


func _fill_field() -> void:
	_field.clear()
	_spawn_clock = 0.0
	for i in _spawn_cap():
		_spawn()


# --- Bot decisions -------------------------------------------------------------

## Rainbow enemies the player still needs come first, then the quickest kill.
func _pick_target() -> int:
	var best := 0
	var best_key := Vector2(INF, INF)
	for i in _field.size():
		var e: Dictionary = _field[i]
		var priority := 0.0 if e.rainbow and not GameState.is_rainbow(e.id) else 1.0
		var key := Vector2(priority, kill_seconds(e.id, e.rainbow))
		if key.x < best_key.x or (key.x == best_key.x and key.y < best_key.y):
			best_key = key
			best = i
	return best


## Buys every affordable skill, cheapest first, as soon as it can.
func _spend() -> void:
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
		_team_dirty = true
		_area_dirty = true


## Fills the team greedily: each slot gets the unlocked creature that raises team_dps_of() the
## most, so a BUFF creature is worth what its multipliers add to the attackers already picked
## (nothing while no attacker is picked). Ties go to the first id in sort order.
func _choose_team() -> void:
	_team_dirty = false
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
	_area_dirty = true


## The team _choose_team() would pick for the current slots (see there).
func best_team() -> Array[StringName]:
	var pool: Array[StringName] = []
	pool.assign(GameState.creatures.keys())
	pool.sort()
	var best: Array[StringName] = []
	while best.size() < GameState.team_slots and not pool.is_empty():
		var pick := 0
		var pick_dps := -INF
		for i in pool.size():
			var trial := best.duplicate()
			trial.append(pool[i])
			var dps := team_dps_of(trial)
			if dps > pick_dps:
				pick = i
				pick_dps = dps
		best.append(pool[pick])
		pool.remove_at(pick)
	return best


## Where the bot plays. Among unlocked areas where an average enemy dies within
## MAX_AVERAGE_KILL_SECONDS, it picks the highest one that drops the material of the cheapest
## skill it still wants, so it goes back for lower-area materials. If none drops it, it picks the
## highest fast-enough area; if no area is fast enough, the first unlocked area.
func best_area() -> StringName:
	var first: StringName = &""
	var fast: Array[AreaDef] = []
	for area in Content.areas_in_order():
		if not GameState.unlocked_areas.has(area.id):
			continue
		if first == &"":
			first = area.id
		if average_kill_seconds(area.id) <= MAX_AVERAGE_KILL_SECONDS:
			fast.append(area)
	if fast.is_empty():
		return first if first != &"" else GameState.current_area
	var wanted := wanted_material()
	if wanted != &"":
		for i in range(fast.size() - 1, -1, -1):
			if area_drops(fast[i].id, wanted):
				return fast[i].id
	return fast.back().id


## Cost material of the cheapest skill rank the bot can work towards (not at max rank,
## prerequisites owned). Ties go to the lower skill id. Empty when nothing is left.
func wanted_material() -> StringName:
	var ids: Array = Content.skills.keys()
	ids.sort()
	var best_material: StringName = &""
	var best_cost := 0
	for id: StringName in ids:
		var def := Content.skill(id)
		var rank := GameState.skill_rank(id)
		if rank >= def.max_rank:
			continue
		var ready := true
		for pre in def.prerequisites:
			if GameState.skill_rank(pre) < 1:
				ready = false
		if not ready:
			continue
		var cost := def.cost_at(rank)
		if best_material == &"" or cost < best_cost:
			best_material = def.cost_material
			best_cost = cost
	return best_material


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
	var target := best_area()
	if target != GameState.current_area:
		GameState.travel_to(target)


func _sorted_pool(area_id: StringName) -> Array[CreatureDef]:
	var pool := Content.spawn_pool(area_id)
	pool.sort_custom(func(a: CreatureDef, b: CreatureDef) -> bool: return a.id < b.id)
	return pool


## Spawn weight of each creature in `pool`: its tier's weight from Stats.spawn_tier_weights()
## (the game's weights, moved by RARITY_SHIFT skills, P4-14), shared by the creatures of that tier.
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


func _disconnect_signals() -> void:
	EventBus.creature_unlocked.disconnect(_on_creature_unlocked)
	EventBus.creature_became_rainbow.disconnect(_on_creature_became_rainbow)
	EventBus.creature_leveled.disconnect(_on_creature_leveled)
	EventBus.area_unlocked.disconnect(_on_area_unlocked)
	EventBus.area_changed.disconnect(_on_area_changed)
	EventBus.game_completed.disconnect(_on_game_completed)
	EventBus.skill_bought.disconnect(_on_skill_bought)


func _on_creature_unlocked(creature_id: StringName) -> void:
	creature_unlocks.append({"time": time, "creature": String(creature_id)})
	_team_dirty = true


func _on_creature_became_rainbow(creature_id: StringName) -> void:
	rainbows.append({"time": time, "creature": String(creature_id)})
	_team_dirty = true
	_area_dirty = true


func _on_creature_leveled(_creature_id: StringName, _new_level: int) -> void:
	_team_dirty = true
	_area_dirty = true


func _on_area_unlocked(area_id: StringName) -> void:
	area_unlocks.append({"time": time, "area": String(area_id)})
	_area_dirty = true


func _on_area_changed(area_id: StringName) -> void:
	area_visits.append({"time": time, "area": String(area_id)})
	var area := Content.area(area_id)
	if area and area.is_special and rift_reached_at < 0.0:
		rift_reached_at = time
	_pool = _sorted_pool(area_id)
	_pool_weights = _weights_for(_pool)
	_fill_field()


## A RARITY_SHIFT rank changes the spawn mix (P4-14): refresh the cached pool weights.
func _on_skill_bought(skill_id: StringName, _rank: int) -> void:
	var def := Content.skill(skill_id)
	if def == null:
		return
	for effect in def.effects:
		if effect.kind == SkillEffect.Kind.RARITY_SHIFT:
			_pool_weights = _weights_for(_pool)
			return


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
	_field.clear()
	_spawn_clock = 0.0
	_team_dirty = true
	_area_dirty = true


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


func to_dict() -> Dictionary:
	var times: Array[float] = []
	for p in purchases:
		times.append(p.time)
	var moments := upgrade_moments(times)
	return {
		"seed": seed_value,
		"minutes": minutes_played,
		"ended_at": time,
		"kills": kills,
		"completion": GameState.completion(),
		"completed_at": completed_at,
		"rift_reached_at": rift_reached_at,
		"purchases": purchases.duplicate(true),
		"upgrade_moments": moments,
		"purchase_gaps": purchase_gaps(moments, time, skills_left()),
		"area_unlocks": area_unlocks.duplicate(true),
		"area_visits": area_visits.duplicate(true),
		"creature_unlocks": creature_unlocks.duplicate(true),
		"rainbows": rainbows.duplicate(true),
		"team": Array(GameState.team_members()).map(func(s: StringName) -> String: return String(s)),
	}


## Plain-text report of the last run, with the design targets marked OK or MISS.
func format_report() -> String:
	var d := to_dict()
	var lines: PackedStringArray = []
	lines.append("Gelemon economy simulation: seed %d, %s simulated, ended at %s%s" % [
		seed_value, clock(minutes_played * 60.0), clock(time),
		" (100 % reached)" if completed_at >= 0.0 else ""])
	lines.append("Model: spawn every %.2f s, cap %d, tier weights %s, seek %.1f s. Kills: %d. Completion: %.1f %%." % [
		StatMath.BASE_SPAWN_INTERVAL, SPAWN_CAP, "/".join(PackedStringArray(Stats.spawn_tier_weights().map(func(w: float) -> String: return str(roundi(w))))),
		SEEK_SECONDS, kills, d.completion * 100.0])
	lines.append("")
	lines.append("Skill purchases")
	lines.append("  %-9s %-7s %-20s %-5s %s" % ["time", "gap", "skill", "rank", "cost"])
	var previous := 0.0
	for p in purchases:
		lines.append("  %-9s %-7s %-20s %-5d %d %s" % [clock(p.time), clock(p.time - previous), p.skill, p.rank, p.cost, p.material])
		previous = p.time
	if purchases.is_empty():
		lines.append("  (none)")
	lines.append("")
	var gaps: Array[float] = d.purchase_gaps
	var moment_count: int = d.upgrade_moments.size()
	lines.append("Pacing (targets from docs/DESIGN.md; purchases at the same moment count as one upgrade)")
	var early: Array[float] = gaps.slice(0, mini(EARLY_MOMENTS, moment_count))
	if early.is_empty():
		lines.append("  Early upgrades: none bought  MISS")
	else:
		var sorted_early := early.duplicate()
		sorted_early.sort()
		var median: float = sorted_early[sorted_early.size() / 2]
		var in_range := 0
		for g in early:
			if g >= TARGET_EARLY_GAP_MIN and g <= TARGET_EARLY_GAP_MAX:
				in_range += 1
		var ok: bool = median >= TARGET_EARLY_GAP_MIN and median <= TARGET_EARLY_GAP_MAX
		lines.append("  First %d upgrade moments: median gap %s, %d of %d within %s-%s  %s" % [
			early.size(), clock(median), in_range, early.size(),
			clock(TARGET_EARLY_GAP_MIN), clock(TARGET_EARLY_GAP_MAX), "OK" if ok else "MISS"])
	var longest := 0.0
	var longest_at := 0.0
	var last := 0.0
	for g in gaps:
		if g > longest:
			longest = g
			longest_at = last
		last += g
	var open_note := " (still waiting at the end)" if skills_left() and not gaps.is_empty() and longest == gaps.back() else ""
	lines.append("  Longest gap without an upgrade: %s starting at %s%s (target <= about %s)  %s" % [
		clock(longest), clock(longest_at), open_note, clock(TARGET_MAX_GAP), "OK" if longest <= TARGET_MAX_GAP else "MISS"])
	if not skills_left():
		lines.append("  Every skill node is at max rank.")
	if rift_reached_at < 0.0:
		lines.append("  Rift to 100 %%: not measured, the special area was never reached (target %s-%s)" % [
			clock(TARGET_RIFT_TO_100_MIN), clock(TARGET_RIFT_TO_100_MAX)])
	elif completed_at < 0.0:
		lines.append("  Rift to 100 %%: not reached, %s in the rift so far (target %s-%s)  MISS" % [
			clock(time - rift_reached_at), clock(TARGET_RIFT_TO_100_MIN), clock(TARGET_RIFT_TO_100_MAX)])
	else:
		var span := completed_at - rift_reached_at
		var ok_span: bool = span >= TARGET_RIFT_TO_100_MIN and span <= TARGET_RIFT_TO_100_MAX
		lines.append("  Rift to 100 %%: %s (target %s-%s)  %s" % [
			clock(span), clock(TARGET_RIFT_TO_100_MIN), clock(TARGET_RIFT_TO_100_MAX), "OK" if ok_span else "MISS"])
	lines.append("")
	lines.append("Areas")
	for area in Content.areas_in_order():
		var unlocked_at := 0.0 if area.id == GameState.STARTER_AREA else -1.0
		for u in area_unlocks:
			if u.area == String(area.id):
				unlocked_at = u.time
		var visited_at := -1.0
		for v in area_visits:
			if v.area == String(area.id):
				visited_at = v.time
				break
		lines.append("  %-10s unlocked %-9s first visit %s" % [
			area.id, clock(unlocked_at) if unlocked_at >= 0.0 else "never", clock(visited_at) if visited_at >= 0.0 else "never"])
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
	lines.append("Final team: %s" % ", ".join(PackedStringArray(d.team)))
	return "\n".join(lines)
