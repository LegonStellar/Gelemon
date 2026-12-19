class_name TeamSquad
extends Node2D
## The player's team in the arena: one TeamUnit per filled team slot. The squad's goal
## follows the mouse cursor (kept on the `board` diamond) and each unit walks to the goal
## plus its own spot in a loose ring (also kept on the board), so the team moves as a
## cluster. Rebuilds on EventBus changes.

## Distance from the goal to each unit's spot when there is more than one unit.
const CLUSTER_RADIUS := 40.0
## Each spot is nudged by up to this many pixels so the ring does not look rigid.
const CLUSTER_JITTER := 10.0

## Outline of the walkable board in world space (a convex polygon, see Arena.board_polygon).
## The cluster goal and every unit's own goal are kept inside it. Empty = no clamping.
var board: PackedVector2Array = PackedVector2Array()
## When false the goal only changes through set_goal() / place_at() (tests, menus).
var follow_cursor: bool = true
## Where the cluster is heading (world position).
var goal: Vector2 = Vector2.ZERO

var _units: Dictionary[StringName, TeamUnit] = {}
var _mouse_inside: bool = true
## Units, y-sorted so lower creatures draw in front.
var _unit_layer: Node2D
## Projectiles and pulse rings, drawn above the units and enemies (z_index 1; the Arena
## y-sorts units and enemies together at z_index 0).
var _effects_layer: Node2D


func _init() -> void:
	_unit_layer = Node2D.new()
	_unit_layer.name = "Units"
	_unit_layer.y_sort_enabled = true
	add_child(_unit_layer)
	_effects_layer = Node2D.new()
	_effects_layer.name = "Effects"
	_effects_layer.z_index = 1
	add_child(_effects_layer)


func _ready() -> void:
	EventBus.team_changed.connect(rebuild)
	EventBus.game_loaded.connect(rebuild)
	EventBus.creature_leveled.connect(_on_creature_changed)
	EventBus.creature_became_rainbow.connect(_on_creature_changed)
	EventBus.skill_bought.connect(_on_skill_bought)
	rebuild()


## Offset of unit `index` out of `count` from the goal: the centre for a lone unit,
## otherwise evenly spaced on a ring of CLUSTER_RADIUS with a fixed small jitter.
static func formation_offset(index: int, count: int) -> Vector2:
	if count <= 1:
		return Vector2.ZERO
	var angle := TAU * index / count - PI / 2.0
	var jitter := CLUSTER_JITTER * sin(index * 2.3 + 0.7)
	return Vector2.from_angle(angle) * (CLUSTER_RADIUS + jitter)


## Makes the units match GameState.team: adds new members, removes old ones, refreshes stats.
func rebuild() -> void:
	var kept: Dictionary[StringName, TeamUnit] = {}
	for id in GameState.team_members():
		var unit: TeamUnit = _units.get(id)
		if unit == null:
			if Content.creature(id) == null:
				continue
			unit = _make_unit(id)
		else:
			unit.refresh()
		kept[id] = unit
	for id in _units:
		if not kept.has(id):
			_units[id].queue_free()
	_units = kept
	_update_unit_goals()


## The units in team order.
func units() -> Array[TeamUnit]:
	var out: Array[TeamUnit] = []
	out.assign(_units.values())
	return out


## The unit for a creature, or null.
func unit_for(creature_id: StringName) -> TeamUnit:
	return _units.get(creature_id)


## The node projectiles and pulse rings are added to.
func effects_layer() -> Node2D:
	return _effects_layer


## Points the cluster at a world position. The goal may be a little past the board edge (by
## the largest shadow reach) so that units, each clamped by its own shadow, can get right up to it.
func set_goal(world_pos: Vector2) -> void:
	goal = clamp_inside(world_pos, _goal_area())
	_update_unit_goals()


## Moves every unit straight to its spot around `world_pos` (area change, new game).
func place_at(world_pos: Vector2) -> void:
	set_goal(world_pos)
	for unit in _units.values():
		unit.global_position = unit.goal


## Keeps a world position on the board: unchanged inside it, else the closest point of its edge.
func clamp_to_board(pos: Vector2) -> Vector2:
	return clamp_inside(pos, board)


## Keeps a unit's position far enough inside the board that its whole ground shadow
## (`TeamUnit.shadow_outline()`, relative to the position) lies over tiles.
func clamp_unit_to_board(pos: Vector2, shadow: PackedVector2Array) -> Vector2:
	return clamp_inside(pos, inset_board(board, shadow))


## The positions from which a convex footprint (relative to the position) lies entirely inside
## `outline`: the intersection of the outline shifted by minus each footprint point.
## Falls back to `outline` itself when the footprint does not fit at all.
static func inset_board(outline: PackedVector2Array, footprint: PackedVector2Array) -> PackedVector2Array:
	if outline.size() < 3:
		return outline
	var result := PackedVector2Array()
	for corner in footprint:
		var shifted := PackedVector2Array()
		for point in outline:
			shifted.append(point - corner)
		if result.is_empty():
			result = shifted
			continue
		var parts := Geometry2D.intersect_polygons(result, shifted)
		if parts.is_empty():
			return outline
		result = parts[0]
	return outline if result.is_empty() else result


## The board grown by the farthest point any unit's shadow reaches from its position.
func _goal_area() -> PackedVector2Array:
	var reach := 0.0
	for unit in _units.values():
		for point in unit.shadow_outline():
			reach = maxf(reach, point.length())
	if board.size() < 3 or reach <= 0.0:
		return board
	var grown := Geometry2D.offset_polygon(board, reach, Geometry2D.JOIN_MITER)
	return grown[0] if not grown.is_empty() else board


## Keeps `pos` inside a polygon: unchanged inside it, else the closest point of its edge
## (an area of fewer than 3 points leaves it unchanged). The Spawner uses it too.
static func clamp_inside(pos: Vector2, area: PackedVector2Array) -> Vector2:
	if area.size() < 3 or Geometry2D.is_point_in_polygon(pos, area):
		return pos
	var best := pos
	var best_dist := INF
	for i in area.size():
		var p := Geometry2D.get_closest_point_to_segment(pos, area[i], area[(i + 1) % area.size()])
		var dist := p.distance_squared_to(pos)
		if dist < best_dist:
			best = p
			best_dist = dist
	return best


## Frees every projectile and pulse ring at once (area change, game loaded).
func clear_effects() -> void:
	for child in _effects_layer.get_children():
		_effects_layer.remove_child(child)
		child.queue_free()


func _process(_delta: float) -> void:
	if follow_cursor and _mouse_inside:
		set_goal(get_global_mouse_position())


func _make_unit(id: StringName) -> TeamUnit:
	var unit := TeamUnit.new()
	unit.name = String(id)
	unit.effects_parent = _effects_layer
	unit.setup(id)
	_unit_layer.add_child(unit)
	unit.global_position = goal
	return unit


func _update_unit_goals() -> void:
	var list := units()
	for i in list.size():
		list[i].goal = clamp_unit_to_board(goal + formation_offset(i, list.size()), list[i].shadow_outline())


## A BUFF member's level or rainbow changes every attacking member's stats, so all refresh.
func _on_creature_changed(creature_id: StringName, _level: int = 0) -> void:
	var unit := unit_for(creature_id)
	if unit == null:
		return
	if unit.def != null and unit.def.is_buff():
		for other in _units.values():
			other.refresh()
	else:
		unit.refresh()


func _on_skill_bought(_skill_id: StringName, _rank: int) -> void:
	for unit in _units.values():
		unit.refresh()


## True while the mouse is over the game window (the cursor goal is only followed then).
func is_mouse_inside() -> bool:
	return _mouse_inside


func _notification(what: int) -> void:
	# Only the mouse entering or leaving the window counts; focus changes do not.
	match what:
		NOTIFICATION_WM_MOUSE_EXIT:
			_mouse_inside = false
		NOTIFICATION_WM_MOUSE_ENTER:
			_mouse_inside = true
