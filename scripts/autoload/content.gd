extends Node
## Loads every definition in res://data at start and finds them by id.

const DATA_DIRS := {
	"creatures": "res://data/creatures",
	"areas": "res://data/areas",
	"materials": "res://data/materials",
	"skills": "res://data/skills",
}

var creatures: Dictionary[StringName, CreatureDef] = {}
var areas: Dictionary[StringName, AreaDef] = {}
var materials: Dictionary[StringName, MaterialDef] = {}
var skills: Dictionary[StringName, SkillNodeDef] = {}


func _init() -> void:
	reload()


func reload() -> void:
	creatures.clear()
	areas.clear()
	materials.clear()
	skills.clear()
	for res in _load_dir(DATA_DIRS.creatures):
		if res is CreatureDef:
			creatures[res.id] = res
	for res in _load_dir(DATA_DIRS.areas):
		if res is AreaDef:
			areas[res.id] = res
	for res in _load_dir(DATA_DIRS.materials):
		if res is MaterialDef:
			materials[res.id] = res
	for res in _load_dir(DATA_DIRS.skills):
		if res is SkillNodeDef:
			skills[res.id] = res


func creature(id: StringName) -> CreatureDef:
	return creatures.get(id)


func area(id: StringName) -> AreaDef:
	return areas.get(id)


func material(id: StringName) -> MaterialDef:
	return materials.get(id)


func skill(id: StringName) -> SkillNodeDef:
	return skills.get(id)


## Areas sorted by `order` (main areas first, special area last).
func areas_in_order() -> Array[AreaDef]:
	var list: Array[AreaDef] = []
	list.assign(areas.values())
	list.sort_custom(func(a: AreaDef, b: AreaDef) -> bool: return a.order < b.order)
	return list


## Area id of the skill tree arm a node belongs to (DESIGN.md, Skill tree), or &"" for the
## centre. An area unlock node belongs to the area it unlocks; any other node to the area of
## the material it costs.
func arm_of(def: SkillNodeDef) -> StringName:
	if def == null:
		return &""
	for effect in def.effects:
		if effect.kind == SkillEffect.Kind.AREA_UNLOCK:
			return effect.scope_id
	var mat := material(def.cost_material)
	return mat.area_id if mat else &""


## The rift drop of an area (P4-11): the special area's only material, or &"" for a main area,
## an unknown area or a special area without one.
func rift_drop_id(area_id: StringName) -> StringName:
	var a := area(area_id)
	if a == null or not a.is_special or a.material_ids.is_empty():
		return &""
	return a.material_ids[0]


## Creatures that can spawn in an area. The special area spawns every creature.
func spawn_pool(area_id: StringName) -> Array[CreatureDef]:
	var result: Array[CreatureDef] = []
	var a := area(area_id)
	if a == null:
		return result
	if a.is_special:
		result.assign(creatures.values())
	else:
		for cid in a.creature_ids:
			var c := creature(cid)
			if c:
				result.append(c)
	return result


func _load_dir(path: String) -> Array[Resource]:
	var out: Array[Resource] = []
	var dir := DirAccess.open(path)
	if dir == null:
		return out
	for file in dir.get_files():
		# Exported builds list "x.tres.remap"; strip it so load() finds the resource.
		var name := file.trim_suffix(".remap")
		if name.ends_with(".tres") or name.ends_with(".res"):
			var res := load(path.path_join(name))
			if res:
				out.append(res)
	return out
