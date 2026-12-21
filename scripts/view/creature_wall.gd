class_name CreatureWall
extends Control
## Start screen background (P3-5): a tiled grid of creatures that slowly scrolls to the left.
## Every tile is a creature picked with equal chance from the creatures of every unlocked area
## (creature_pool), and it rolls whether it is rainbow with the game's rainbow chance. A tile
## that scrolls off the left edge wraps to the right edge and rolls a new creature.
## The owner sets its `opacity` and may seed `rng` for repeatable rolls.
##
## Speed (P5-6): drawing every tile's CreatureView again each frame made the start screen lag.
## Each pool creature is now drawn once, in its rest pose, into one shared texture (an atlas in a
## DrawingBake), and the tiles are sprites showing their creature's part of it: they batch into a
## few draw calls. The tiles still wobble (the sprite is squashed like CreatureView squashes its
## body), and rainbow tiles share one rainbow material. The opacity is baked in, shape by shape,
## so the faint creatures look as they did when each shape was drawn see-through on the screen.

## A tile of the wall: a sprite showing its creature's drawing from the atlas.
class Tile extends Sprite2D:
	## The creature shown.
	var creature: CreatureDef
	## True if the creature rolled rainbow.
	var rainbow: bool = false
	## Wobble phase in seconds, so the tiles do not wobble in step.
	var phase: float = 0.0

## Size of one grid tile in pixels.
const CELL := 140.0
## Scroll speed in pixels per second.
const SCROLL_SPEED := 18.0
## Every other row is shifted by this share of a cell, so the grid reads as a pattern.
const ROW_SHIFT := 0.5
## Scale of the creature drawings.
const CREATURE_SCALE := 1.2
## Rainbow for the baked (premultiplied) tiles.
const RAINBOW_PREMUL_SHADER := preload("res://scripts/view/rainbow_premul.gdshader")

## Longest random wobble phase, in seconds (as CreatureView's random start time).
const MAX_PHASE := 10.0
## Empty space round each drawing in the atlas, in pixels, so neighbours never bleed in.
const ATLAS_PADDING := 4.0

var rng := RandomNumberGenerator.new()
## Opacity of every shape of the creatures (use this, not modulate: it is baked into the atlas).
var opacity: float = 1.0:
	set(value):
		opacity = value
		if _built:
			_rebake()
## Creatures the tiles pick from. Filled from GameState on ready; tests may set it, which draws
## the atlas again and rolls new tiles.
var pool: Array[CreatureDef] = []:
	set(value):
		pool = value
		if _built:
			_bake_atlas()
			rebuild()
## How many times the atlas was drawn and the tiles were built (tests check nothing is done twice).
var bake_count: int = 0
var rebuild_count: int = 0

var _tiles: Array[Tile] = []
var _columns: int = 0
var _rows: int = 0
var _time: float = 0.0
var _atlas: DrawingBake
## Creature id -> its slot in the atlas, in logical units.
var _slots: Dictionary[StringName, Rect2] = {}
## Where the body centre sits inside every slot, in logical units.
var _slot_centre: Vector2 = Vector2.ZERO
var _rainbow_material: ShaderMaterial
## True once _ready() has drawn the atlas and built the tiles; until then setters only store.
var _built: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_rainbow_material = ShaderMaterial.new()
	_rainbow_material.shader = RAINBOW_PREMUL_SHADER
	_rainbow_material.set_shader_parameter("rainbow_on", true)
	_atlas = DrawingBake.new()
	add_child(_atlas)
	if pool.is_empty():
		pool = creature_pool()
	_bake_atlas()
	rebuild()
	_built = true
	resized.connect(_on_resized)
	get_viewport().size_changed.connect(_on_viewport_size_changed)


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


## The tiles of the grid.
func tiles() -> Array[Tile]:
	return _tiles


## The atlas every pool creature is drawn into once.
func atlas() -> DrawingBake:
	return _atlas


## The atlas slot of a creature, in logical units (empty if it is not in the pool).
func slot(id: StringName) -> Rect2:
	return _slots.get(id, Rect2())


## The material every rainbow tile shares.
func rainbow_material() -> ShaderMaterial:
	return _rainbow_material


## Fills the visible area (plus one spare column) with freshly rolled tiles.
func rebuild() -> void:
	rebuild_count += 1
	for tile in _tiles:
		remove_child(tile)
		tile.queue_free()
	_tiles.clear()
	_columns = ceili(size.x / CELL) + 2
	_rows = ceili(size.y / CELL) + 1
	for row in _rows:
		for col in _columns:
			var tile := Tile.new()
			tile.centered = false
			tile.region_enabled = true
			tile.phase = randf() * MAX_PHASE
			tile.position = Vector2((float(col) + _row_shift(row)) * CELL, (float(row) + 0.5) * CELL)
			_reroll(tile)
			add_child(tile)
			_tiles.append(tile)
	_wobble()


func _process(delta: float) -> void:
	_time += delta
	scroll(SCROLL_SPEED * delta)
	_wobble()


## Moves every tile left by `pixels`; tiles that leave the left edge wrap and roll again.
func scroll(pixels: float) -> void:
	var span := float(_columns) * CELL
	for tile in _tiles:
		tile.position.x -= pixels
		if tile.position.x < -CELL:
			tile.position.x += span
			_reroll(tile)


## Draws every pool creature once into the atlas, in its rest pose, at the screen's pixel density.
## Slots are all the same size, big enough for the biggest creature's drawn extent.
func _bake_atlas() -> void:
	bake_count += 1
	_atlas.clear_drawings()
	_slots.clear()
	var radius := 1.0
	for def in pool:
		radius = maxf(radius, CreatureView.body_radius(def) * CREATURE_SCALE)
	var pad := ATLAS_PADDING + Palette.OUTLINE_WIDTH * CREATURE_SCALE
	# Whole units, so the drawings sit on the texture's pixel grid as they would on the screen.
	var slot_size := (Vector2(CreatureView.EXTENT_HALF_WIDTH * 2.0,
			CreatureView.EXTENT_UP + CreatureView.EXTENT_DOWN) * radius + Vector2.ONE * pad * 2.0).ceil()
	_slot_centre = Vector2(slot_size.x / 2.0, pad + CreatureView.EXTENT_UP * radius).ceil()
	var columns := maxi(1, ceili(sqrt(float(pool.size()))))
	var rows := maxi(1, ceili(float(pool.size()) / float(columns)))
	_atlas.setup(Vector2(columns, rows) * slot_size, DrawingBake.screen_density(self))
	for i in pool.size():
		var def := pool[i]
		var corner := Vector2(i % columns, i / columns) * slot_size
		_slots[def.id] = Rect2(corner, slot_size)
		var view := CreatureView.new()
		view.creature = def
		view.live = true
		view.hold_pose()
		view.modulate.a = opacity
		view.scale = Vector2.ONE * CREATURE_SCALE
		view.position = corner + _slot_centre
		_atlas.add_drawing(view)


## Shows the tile's creature: its atlas slot, with the body centre on the tile's position.
func _show(tile: Tile) -> void:
	var d := _atlas.density
	var area: Rect2 = _slots.get(tile.creature.id, Rect2()) if tile.creature != null else Rect2()
	tile.texture = _atlas.get_texture()
	tile.region_rect = Rect2(area.position * d, area.size * d)
	tile.offset = -_slot_centre * d
	tile.material = _rainbow_material if tile.rainbow else DrawingBake.premultiplied_material()


## Squashes every tile like CreatureView's wobble, around the body centre (the tile's origin).
func _wobble() -> void:
	var unit := 1.0 / _atlas.density
	for tile in _tiles:
		var squash := 1.0 + CreatureView.WOBBLE_AMOUNT * sin((_time + tile.phase) * CreatureView.WOBBLE_SPEED)
		tile.scale = Vector2(unit / squash, unit * squash)


func _on_viewport_size_changed() -> void:
	if is_equal_approx(DrawingBake.clamp_density(DrawingBake.screen_density(self)), _atlas.density):
		return
	_rebake()


## Draws the atlas again (new density or opacity) and points every tile at its new slot.
func _rebake() -> void:
	_bake_atlas()
	for tile in _tiles:
		_show(tile)
	_wobble()


func _on_resized() -> void:
	# The grid only needs building again when the number of rows or columns changes.
	if ceili(size.x / CELL) + 2 != _columns or ceili(size.y / CELL) + 1 != _rows:
		rebuild()


func _reroll(tile: Tile) -> void:
	var pick := roll()
	tile.creature = pick.creature
	tile.rainbow = pick.rainbow
	_show(tile)


func _row_shift(row: int) -> float:
	return ROW_SHIFT if row % 2 == 1 else 0.0
