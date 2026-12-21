extends Node
## The player's progress. The only place progress is changed; everything else reads it
## or listens to EventBus. SaveManager turns it into JSON with to_dict() / from_dict().

const STARTER_CREATURE := &"mossling"
const STARTER_AREA := &"forest"
const MAX_TEAM_SLOTS := 6
## The skill tree's centre node: the first team slot (DESIGN.md, Skill tree). Owned from the start.
const CENTRE_SKILL := &"first_slot"

## creature id -> { "level": int, "xp": float, "rainbow": bool }
## A creature is unlocked when it has an entry here.
var creatures: Dictionary = {}
## One entry per slot; &"" means the slot is empty.
var team: Array[StringName] = []
var team_slots: int = 1
## material id -> amount
var materials: Dictionary = {}
## skill id -> rank bought
var skills: Dictionary = {}
var unlocked_areas: Array[StringName] = []
var current_area: StringName = STARTER_AREA
var completed: bool = false


func _ready() -> void:
	if creatures.is_empty():
		new_game()


func new_game() -> void:
	creatures.clear()
	materials.clear()
	skills.clear()
	team_slots = 1
	team.assign([&""])
	unlocked_areas.assign([STARTER_AREA])
	current_area = STARTER_AREA
	completed = false
	for id in start_skill_ids():
		skills[id] = 1
	unlock_creature(STARTER_CREATURE)
	set_team_slot(0, STARTER_CREATURE)
	# Last, so listeners see the whole new game (the arena rebuilds its ground here).
	EventBus.area_changed.emit(current_area)


# --- Creatures -------------------------------------------------------------

func is_unlocked(creature_id: StringName) -> bool:
	return creatures.has(creature_id)


func level_of(creature_id: StringName) -> int:
	return creatures[creature_id].level if creatures.has(creature_id) else 0


func is_rainbow(creature_id: StringName) -> bool:
	return creatures.has(creature_id) and creatures[creature_id].rainbow


func unlock_creature(creature_id: StringName) -> void:
	if is_unlocked(creature_id):
		return
	creatures[creature_id] = {"level": 1, "xp": 0.0, "rainbow": false}
	EventBus.creature_unlocked.emit(creature_id)


func make_rainbow(creature_id: StringName) -> void:
	if not is_unlocked(creature_id) or creatures[creature_id].rainbow:
		return
	creatures[creature_id].rainbow = true
	EventBus.creature_became_rainbow.emit(creature_id)


## Gives XP to an unlocked creature, on the team or not, and levels it up (P3-10: no banking).
func add_xp(creature_id: StringName, amount: float) -> void:
	if not is_unlocked(creature_id) or amount <= 0.0:
		return
	var entry: Dictionary = creatures[creature_id]
	if apply_xp(entry, amount):
		EventBus.creature_leveled.emit(creature_id, entry.level)
	EventBus.xp_changed.emit(creature_id, entry.xp, entry.level)


## Adds `amount` XP to a creature entry ({ "level": int, "xp": float, ... }) and levels it up,
## without signals. Returns true if it gained a level. add_xp uses it, so levelling has one rule.
static func apply_xp(entry: Dictionary, amount: float) -> bool:
	entry.xp += amount
	var leveled := false
	while entry.level < StatMath.MAX_LEVEL and entry.xp >= StatMath.xp_to_next(entry.level):
		entry.xp -= StatMath.xp_to_next(entry.level)
		entry.level += 1
		leveled = true
	if entry.level >= StatMath.MAX_LEVEL:
		entry.xp = 0.0
	return leveled


# --- Team ------------------------------------------------------------------

func is_on_team(creature_id: StringName) -> bool:
	return creature_id != &"" and team.has(creature_id)


## Puts a creature in a slot. Returns false if the slot does not exist or the creature is locked.
## A creature already on the team moves to the new slot (no duplicates).
func set_team_slot(index: int, creature_id: StringName) -> bool:
	if index < 0 or index >= team_slots:
		return false
	if creature_id != &"" and not is_unlocked(creature_id):
		return false
	var old_index := team.find(creature_id)
	if creature_id != &"" and old_index != -1:
		team[old_index] = &""
	team[index] = creature_id
	EventBus.team_changed.emit()
	return true


func team_members() -> Array[StringName]:
	var out: Array[StringName] = []
	for id in team:
		if id != &"":
			out.append(id)
	return out


func add_team_slot() -> void:
	if team_slots >= MAX_TEAM_SLOTS:
		return
	team_slots += 1
	team.append(&"")
	EventBus.team_changed.emit()


# --- Materials and skills --------------------------------------------------

func material_count(material_id: StringName) -> int:
	return materials.get(material_id, 0)


func add_material(material_id: StringName, amount: int) -> void:
	if amount <= 0:
		return
	materials[material_id] = material_count(material_id) + amount
	EventBus.material_gained.emit(material_id, amount)


## The skill nodes a new game owns (rank 1, nothing paid): the centre node and the starter
## area's unlock node. Their effects are not applied again: the starter area and the first
## team slot are already part of every new game.
func start_skill_ids() -> Array[StringName]:
	var ids: Array[StringName] = [CENTRE_SKILL]
	var starter := Content.area(STARTER_AREA)
	if starter and starter.unlock_skill_id != &"":
		ids.append(starter.unlock_skill_id)
	return ids


func skill_rank(skill_id: StringName) -> int:
	return skills.get(skill_id, 0)


func can_buy_skill(skill_id: StringName) -> bool:
	var def := Content.skill(skill_id)
	if def == null:
		return false
	var rank := skill_rank(skill_id)
	if rank >= def.max_rank:
		return false
	for pre in def.prerequisites:
		if skill_rank(pre) < 1:
			return false
	return material_count(def.cost_material) >= def.cost_at(rank)


func buy_skill(skill_id: StringName) -> bool:
	if not can_buy_skill(skill_id):
		return false
	var def := Content.skill(skill_id)
	var rank := skill_rank(skill_id)
	materials[def.cost_material] = material_count(def.cost_material) - def.cost_at(rank)
	skills[skill_id] = rank + 1
	for effect in def.effects:
		match effect.kind:
			SkillEffect.Kind.TEAM_SLOT:
				add_team_slot()
			SkillEffect.Kind.AREA_UNLOCK:
				unlock_area(effect.scope_id)
	EventBus.skill_bought.emit(skill_id, rank + 1)
	_check_completion()
	return true


# --- Areas -----------------------------------------------------------------

func unlock_area(area_id: StringName) -> void:
	if unlocked_areas.has(area_id):
		return
	unlocked_areas.append(area_id)
	EventBus.area_unlocked.emit(area_id)


func travel_to(area_id: StringName) -> bool:
	if not unlocked_areas.has(area_id):
		return false
	current_area = area_id
	EventBus.area_changed.emit(area_id)
	return true


# --- Combat results --------------------------------------------------------

## Called by the arena when an enemy dies. Handles unlock, rainbow, XP and material drop.
## The enemy was defeated in the current area, whose boosts (P4-6) apply to XP and yield.
## The drop is always the material of the creature's home area at its tier, also in the
## special area. In the special area a rift drop may fall too (P4-11, Stats.rift_drop_chance).
func on_enemy_defeated(creature_id: StringName, was_rainbow: bool) -> void:
	var def := Content.creature(creature_id)
	if def == null:
		return
	unlock_creature(creature_id)
	if was_rainbow:
		make_rainbow(creature_id)
	add_xp(creature_id, Stats.xp_for_defeat(def, current_area))
	var home := Content.area(def.area_id)
	if home and def.tier < home.material_ids.size():
		add_material(home.material_ids[def.tier], Stats.roll_material_amount(def, current_area))
	# P4-11: in the special area, the rift drop may fall alongside the normal drop.
	var chance := Stats.rift_drop_chance(def, was_rainbow, current_area)
	if chance > 0.0 and (chance >= 1.0 or randf() < chance):
		add_material(Content.rift_drop_id(current_area), StatMath.RIFT_DROP_AMOUNT)
	EventBus.enemy_defeated.emit(creature_id, was_rainbow)
	_check_completion()


# --- Completion --------------------------------------------------------------

## 100 % = every creature unlocked and rainbow, and every skill node at max rank.
## Creature levels are deliberately not part of it.
func completion() -> float:
	var total := 0
	var done := 0
	for id in Content.creatures:
		total += 2
		if is_unlocked(id):
			done += 1
		if is_rainbow(id):
			done += 1
	for id in Content.skills:
		var def: SkillNodeDef = Content.skills[id]
		total += def.max_rank
		done += mini(skill_rank(id), def.max_rank)
	return 0.0 if total == 0 else float(done) / total


func _check_completion() -> void:
	if not completed and completion() >= 1.0:
		completed = true
		EventBus.game_completed.emit()


# --- Save data ---------------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"creatures": creatures.duplicate(true),
		"team": Array(team).map(func(s): return String(s)),
		"team_slots": team_slots,
		"materials": materials.duplicate(),
		"skills": skills.duplicate(),
		"unlocked_areas": Array(unlocked_areas).map(func(s): return String(s)),
		"current_area": String(current_area),
		"completed": completed,
	}


func from_dict(data: Dictionary) -> void:
	creatures.clear()
	# Creature ids the game no longer has are dropped (P5-5), like unknown skill ids.
	for key in data.get("creatures", {}):
		if Content.creature(StringName(key)) == null:
			continue
		var e: Dictionary = data.creatures[key]
		creatures[StringName(key)] = {
			"level": clampi(int(e.get("level", 1)), 1, StatMath.MAX_LEVEL),
			"xp": maxf(float(e.get("xp", 0.0)), 0.0),
			"rainbow": bool(e.get("rainbow", false)),
		}
	team_slots = clampi(int(data.get("team_slots", 1)), 1, MAX_TEAM_SLOTS)
	team.assign(Array(data.get("team", [])).map(func(s): return StringName(s)))
	team.resize(team_slots)
	# A slot keeps only a known, unlocked creature that is in no earlier slot (P5-5).
	for i in team.size():
		var id: StringName = team[i]
		if id != &"" and (not is_unlocked(id) or team.find(id) < i):
			id = &""
		team[i] = id
	# The team is never empty: with no usable member left, the starter comes back (new-game value).
	if team_members().is_empty():
		if not is_unlocked(STARTER_CREATURE):
			creatures[STARTER_CREATURE] = {"level": 1, "xp": 0.0, "rainbow": false}
		team[0] = STARTER_CREATURE
	materials.clear()
	for key in data.get("materials", {}):
		materials[StringName(key)] = int(data.materials[key])
	skills.clear()
	# Skill ids the tree no longer has are dropped (no save versioning, P4-14), ranks above a
	# node's max are cut to it, and the start nodes are always owned.
	for key in data.get("skills", {}):
		var def := Content.skill(StringName(key))
		if def != null:
			skills[StringName(key)] = mini(int(data.skills[key]), def.max_rank)
	for id in start_skill_ids():
		if skill_rank(id) < 1:
			skills[id] = 1
	_load_areas(data)
	completed = bool(data.get("completed", false))
	EventBus.team_changed.emit()


## Reads unlocked_areas and current_area from save data (P5-5). Area ids the game does not know
## are dropped, the starter area is always unlocked, an area whose unlock node is owned is
## unlocked, and a current area that is not unlocked falls back to the starter area, so the
## arena always has a board to build.
func _load_areas(data: Dictionary) -> void:
	unlocked_areas.clear()
	for value: Variant in Array(data.get("unlocked_areas", [])):
		var id := StringName(str(value))
		if Content.area(id) != null and not unlocked_areas.has(id):
			unlocked_areas.append(id)
	for def in Content.areas_in_order():
		var owned := def.id == STARTER_AREA or (def.unlock_skill_id != &"" and skill_rank(def.unlock_skill_id) >= 1)
		if owned and not unlocked_areas.has(def.id):
			unlocked_areas.append(def.id)
	current_area = StringName(str(data.get("current_area", STARTER_AREA)))
	if not unlocked_areas.has(current_area):
		current_area = STARTER_AREA
