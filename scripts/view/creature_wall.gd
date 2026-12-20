class_name CreatureWall
extends Control
## Start screen background (P3-5): a tiled grid of creatures that slowly scrolls to the left.
## Every tile is a creature picked with equal chance from the creatures of every unlocked area
## (creature_pool), and it rolls whether it is rainbow with the game's rainbow chance. A tile
## that scrolls off the left edge wraps to the right edge and rolls a new creature.
## The owner sets its opacity (modulate) and may seed `rng` for repeatable rolls.

## Size of one grid tile in pixels.
const CELL := 140.0
## Scroll speed in pixels per second.
const SCROLL_SPEED := 18.0
## Every other row is shifted by this share of a cell, so the grid reads as a pattern.
const ROW_SHIFT := 0.5
## Scale of the creature drawings.
const CREATURE_SCALE := 1.2

var rng := RandomNumberGenerator.new()
## Creatures the tiles pick from. Filled from GameState on ready; tests may set it.
var pool: Array[CreatureDef] = []

var _views: Array[CreatureView] = []
var _columns: int = 0
var _rows: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	if pool.is_empty():
		pool = creature_pool()
	resized.connect(rebuild)
	rebuild()


## Creatures of every unlocked area in GameState, each once, in id order. The special area
## adds every creature. With no unlocked area (should not happen) it falls back to the
## starter area.
static func creature_pool() -> Array[CreatureDef]:
	var areas: Array[StringName] = GameState.unlocked_areas.duplicate()
	if areas.is_empty():
		areas.append(GameState.STARTER_AREA)
	var seen: Dictionary[StringName, CreatureDef] = {}
	for area_id in areas:
		for def in Content.spawn_pool(area_id):
			seen[def.id] = def
	var ids: Array[StringName] = seen.keys()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	var result: Array[CreatureDef] = []
	for id in ids:
		result.append(seen[id])
	return result


## One roll: {"creature": CreatureDef, "rainbow": bool}. Every pool creature is equally likely;
## rainbow uses Stats.rainbow_chance for that creature.
func roll() -> Dictionary:
	if pool.is_empty():
		return {"creature": null, "rainbow": false}
	var def: CreatureDef = pool[rng.randi_range(0, pool.size() - 1)]
	return {"creature": def, "rainbow": rng.randf() < Stats.rainbow_chance(def)}


## The creature views of the grid.
func views() -> Array[CreatureView]:
	return _views


## Fills the visible area (plus one spare column) with freshly rolled tiles.
func rebuild() -> void:
	for view in _views:
		remove_child(view)
		view.queue_free()
	_views.clear()
	_columns = ceili(size.x / CELL) + 2
	_rows = ceili(size.y / CELL) + 1
	for row in _rows:
		for col in _columns:
			var view := CreatureView.new()
			view.scale = Vector2.ONE * CREATURE_SCALE
			view.position = Vector2((float(col) + _row_shift(row)) * CELL, (float(row) + 0.5) * CELL)
			_reroll(view)
			add_child(view)
			_views.append(view)


func _process(delta: float) -> void:
	scroll(SCROLL_SPEED * delta)


## Moves every tile left by `pixels`; tiles that leave the left edge wrap and roll again.
func scroll(pixels: float) -> void:
	var span := float(_columns) * CELL
	for view in _views:
		view.position.x -= pixels
		if view.position.x < -CELL:
			view.position.x += span
			_reroll(view)


func _reroll(view: CreatureView) -> void:
	var pick := roll()
	view.creature = pick.creature
	view.rainbow = pick.rainbow
	view.queue_redraw()


func _row_shift(row: int) -> float:
	return ROW_SHIFT if row % 2 == 1 else 0.0
