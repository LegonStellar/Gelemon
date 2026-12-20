class_name ArenaDecor
extends Node2D
## Props drawn on top of the ground tiles (P2-11): trees, bushes, grass tufts, flowers,
## rocks and dirt paths. Which kinds an area uses, and how many, is data on
## AreaDef.decorations. They are placed at random each time `rebuild` runs and sit below
## the units (z_index -1, after the Ground layer). Colours come from Palette ramps only.

enum Kind {
	PATH, ROCK, GRASS, FLOWER, BUSH, TREE,
	MUSHROOM, LOG,
	WATER, REED, LILY, SHELL, CORAL,
	CACTUS, SANDSTONE, BONES, SHRUB, DUNE,
	LAVA, PILLAR, VENT, CHARRED, CRACKS,
	ICE, PINE, DRIFT, ICEPATCH,
	CRYSTAL, SHARD, GLOWCRACK,
}

## Kind names as used in AreaDef.decorations.
const KIND_NAMES: Dictionary[StringName, Kind] = {
	&"path": Kind.PATH, &"rock": Kind.ROCK, &"grass": Kind.GRASS,
	&"flower": Kind.FLOWER, &"bush": Kind.BUSH, &"tree": Kind.TREE,
	&"mushroom": Kind.MUSHROOM, &"log": Kind.LOG,
	&"water": Kind.WATER, &"reed": Kind.REED, &"lily": Kind.LILY, &"shell": Kind.SHELL,
	&"coral": Kind.CORAL,
	&"cactus": Kind.CACTUS, &"sandstone": Kind.SANDSTONE, &"bones": Kind.BONES,
	&"shrub": Kind.SHRUB, &"dune": Kind.DUNE,
	&"lava": Kind.LAVA, &"pillar": Kind.PILLAR, &"vent": Kind.VENT, &"charred": Kind.CHARRED,
	&"cracks": Kind.CRACKS,
	&"ice": Kind.ICE, &"pine": Kind.PINE, &"drift": Kind.DRIFT, &"icepatch": Kind.ICEPATCH,
	&"crystal": Kind.CRYSTAL, &"shard": Kind.SHARD, &"glowcrack": Kind.GLOWCRACK,
}
## The one rule for tall vs flat. A prop is tall when its kind is listed here and its drawn
## scale (prop_scale) is at least the listed minimum. Tall props block their tile for enemies
## and draw y-sorted with the units. Everything else (small variants, kinds not listed) is
## flat: drawn on the ground under everything, never blocking.
## Rocks are low (about creature-foot height), so every rock is flat.
## P4-9: the upright kinds of the other areas (reeds, coral, cacti, pillars, charred trees, ice,
## pines, crystals, shards) block their tile too.
const TALL_MIN_SCALE: Dictionary[Kind, float] = {
	Kind.BUSH: 0.0, Kind.TREE: 0.0,
	Kind.REED: 0.0, Kind.CORAL: 0.0, Kind.CACTUS: 0.0,
	Kind.PILLAR: 0.0, Kind.CHARRED: 0.0,
	Kind.ICE: 0.0, Kind.PINE: 0.0, Kind.CRYSTAL: 0.0, Kind.SHARD: 0.0,
}
## Ground-level kinds that block their tiles but are drawn flat, under every unit (a unit that
## walks onto a pool or lava river must not sink below it): water pools and the lava river.
const BLOCKING_FLAT: Array[Kind] = [Kind.WATER, Kind.LAVA]
## Free tiles kept per enemy of the spawn cap, so solid props never starve the Spawner.
const FREE_TILES_PER_ENEMY := 2
## Tries to find a spot (free cell, footprint on the board) for one prop before it is dropped.
const PLACE_TRIES := 30
## Trees only grow this many cells in from the board edge, so the middle stays open.
const TREE_EDGE_BAND := 2
## Cells in one dirt path (a random walk).
const PATH_STEPS := 10
## Shadow / base footprints at scale 1 (radii in pixels); the draw functions use the same.
## Path patch: long axis along the walk direction (an iso axis), wide enough to overlap.
const PATH_RADII := Vector2(38.0, 12.0)
## Extra radius of the darker path edge.
const PATH_EDGE := 2.5
## Iso axis angle: cell +x walks along (2, 1), cell +y along (-2, 1).
const PATH_ANGLE := 0.4636476
const ROCK_RADII := Vector2(11.0, 7.0)
## Bush shadow: covers the outer blobs (x -19..17 at y -6) and the bottom of the bush.
const BUSH_RADII := Vector2(21.0, 9.0)
const BUSH_OFFSET := Vector2(-1.0, -5.0)
## Tree shadow: as wide as the widest crown (22 + outline), shifted right by the light.
const TREE_SHADOW_RADII := Vector2(26.0, 9.0)
const TREE_SHADOW_OFFSET := Vector2(2.0, 0.0)
## Drawn parts, as [centre, radii, ramp index] at scale 1 (used by drawing and by bounds).
const BUSH_PARTS: Array[Array] = [
	[Vector2(-9.0, -6.0), Vector2(10.0, 8.0), 1],
	[Vector2(8.0, -6.0), Vector2(9.0, 7.0), 1],
	[Vector2(0.0, -12.0), Vector2(11.0, 9.0), 1],
]
const TREE_CROWNS: Array[Array] = [
	[Vector2(0.0, -30.0), Vector2(22.0, 15.0), 1],
	[Vector2(0.0, -43.0), Vector2(17.0, 12.0), 2],
	[Vector2(0.0, -54.0), Vector2(11.0, 9.0), 2],
]
const TREE_TRUNK := Rect2(-4.0, -22.0, 8.0, 22.0)
const GRASS_RADII := Vector2(8.0, 3.0)
const FLOWER_RADII := Vector2(7.0, 3.0)
## Shadow / footprint radii (pixels, scale 1) of the P4-9 kinds, solid and flat. Kinds in
## ANGLED lie along an iso axis (like paths) and use `path_angle`.
const SHADOW_RADII: Dictionary[Kind, Vector2] = {
	Kind.MUSHROOM: Vector2(7.0, 3.5), Kind.LOG: Vector2(17.0, 7.0),
	Kind.WATER: Vector2(25.0, 11.0), Kind.REED: Vector2(12.0, 4.0),
	Kind.LILY: Vector2(11.0, 5.5), Kind.SHELL: Vector2(7.0, 3.5), Kind.CORAL: Vector2(14.0, 5.0),
	Kind.CACTUS: Vector2(12.0, 5.0), Kind.SANDSTONE: Vector2(14.0, 7.0),
	Kind.BONES: Vector2(14.0, 7.0), Kind.SHRUB: Vector2(10.0, 4.5), Kind.DUNE: Vector2(36.0, 11.0),
	Kind.LAVA: Vector2(58.0, 15.0), Kind.PILLAR: Vector2(14.0, 5.0), Kind.VENT: Vector2(10.0, 5.0),
	Kind.CHARRED: Vector2(14.0, 5.0), Kind.CRACKS: Vector2(32.0, 9.0),
	Kind.ICE: Vector2(15.0, 5.0), Kind.PINE: Vector2(17.0, 6.0), Kind.DRIFT: Vector2(17.0, 7.0),
	Kind.ICEPATCH: Vector2(19.0, 8.0),
	Kind.CRYSTAL: Vector2(16.0, 6.0), Kind.SHARD: Vector2(11.0, 4.0),
	Kind.GLOWCRACK: Vector2(32.0, 9.0),
}
const ANGLED: Array[Kind] = [Kind.LAVA, Kind.DUNE, Kind.CRACKS, Kind.GLOWCRACK]
## Drawn extent of each solid P4-9 kind above its base point at scale 1 (outline included).
## The shadow is merged in by `drawn_bounds`. The lava river is mirrored, so it is symmetric.
const SOLID_BOUNDS: Dictionary[Kind, Rect2] = {
	Kind.WATER: Rect2(-27.0, -15.0, 54.0, 26.0), Kind.REED: Rect2(-14.0, -43.0, 28.0, 43.0),
	Kind.CORAL: Rect2(-17.0, -35.0, 34.0, 35.0), Kind.CACTUS: Rect2(-16.0, -42.0, 32.0, 42.0),
	Kind.LAVA: Rect2(-56.0, -30.0, 112.0, 60.0), Kind.PILLAR: Rect2(-17.0, -46.0, 34.0, 46.0),
	Kind.CHARRED: Rect2(-20.0, -56.0, 40.0, 56.0), Kind.ICE: Rect2(-18.0, -46.0, 36.0, 46.0),
	Kind.PINE: Rect2(-19.0, -64.0, 38.0, 64.0), Kind.CRYSTAL: Rect2(-19.0, -54.0, 38.0, 54.0),
	Kind.SHARD: Rect2(-13.0, -62.0, 26.0, 62.0),
}
## Distances of the lava river's blobs from its centre along the iso axis (four blobs,
## about as long as a run of path ovals).
const LAVA_OFFSETS: Array[float] = [-40.0, -14.0, 14.0, 40.0]
## Ramps of the P4-9 kinds that are not the area colour.
const MUSHROOM_RAMP := &"bloom"
const WATER_RAMP := &"lagoon"
const REED_RAMP := &"forest"
const CORAL_RAMP := &"bloom"
const CACTUS_RAMP := &"forest"
const BONE_RAMP := &"desert"
const LAVA_RAMP := &"volcano"
const CRYSTAL_RAMP := &"rift"
const ICE_RAMP := &"lagoon"
## Points checked around a footprint ellipse.
const FOOTPRINT_SAMPLES := 16
## Random offset of a prop inside its cell, in pixels (x, y).
const JITTER := Vector2(14.0, 7.0)
## Path patches only shift along the walk axis, by up to this many pixels.
const PATH_JITTER := 6.0
## Ramps used for props that are not the area colour.
const TRUNK_RAMP := &"desert"
const ROCK_RAMP := &"stone"
const PATH_RAMP := &"desert"
const FLOWER_RAMPS: Array[StringName] = [&"bloom", &"desert", &"frost"]

## One planned prop: {"kind": Kind, "cell": Vector2i, "pos": Vector2, "variant": int}.
var props: Array[Dictionary] = []
## Node the solid props are added to (a y-sorted node shared with enemies and team units).
var tall_parent: Node2D

var _ramp: StringName = &"forest"


## True when a prop blocks its tile and is drawn y-sorted with the units (see TALL_MIN_SCALE).
static func is_tall(kind: Kind, variant: int) -> bool:
	return TALL_MIN_SCALE.has(kind) and prop_scale(kind, variant) >= TALL_MIN_SCALE[kind]


## True when a prop blocks its tiles for enemies: every tall prop and the BLOCKING_FLAT kinds.
static func blocks(kind: Kind, variant: int) -> bool:
	return is_tall(kind, variant) or BLOCKING_FLAT.has(kind)


## Cells a tall prop hides or stands on: its own cell plus every grid cell whose centre lies
## inside the prop's drawn bounds (so an enemy never spawns behind a crown).
static func covered_cells(prop: Dictionary, grid: Vector2i, cell_to_world: Callable) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [prop.cell]
	var bounds := drawn_bounds(prop.kind, prop.variant)
	bounds.position += prop.pos as Vector2
	for y in grid.y:
		for x in grid.x:
			var c := Vector2i(x, y)
			if c != prop.cell and bounds.has_point(cell_to_world.call(c) as Vector2):
				cells.append(c)
	return cells


## Rectangle (relative to the prop's base point) that the drawing covers, outline included.
## Only the tall kinds have one; others return an empty rect at the base.
static func drawn_bounds(kind: Kind, variant: int) -> Rect2:
	var s := prop_scale(kind, variant)
	var pad := Palette.OUTLINE_WIDTH / 2.0
	var parts: Array[Array] = []
	var rect := Rect2()
	match kind:
		Kind.TREE:
			parts = TREE_CROWNS
			rect = Rect2(TREE_TRUNK.position * s, TREE_TRUNK.size * s)
		Kind.BUSH:
			parts = BUSH_PARTS
			rect = Rect2(Vector2.ZERO, Vector2.ZERO)
		_:
			if not SOLID_BOUNDS.has(kind):
				return Rect2()
			var b: Rect2 = SOLID_BOUNDS[kind]
			rect = Rect2(b.position * s, b.size * s)
	var fp := footprint(kind, variant)
	var shadow_radii: Vector2 = fp.radii
	rect = rect.merge(Rect2((fp.offset as Vector2) - shadow_radii, shadow_radii * 2.0))
	for part in parts:
		var centre: Vector2 = (part[0] as Vector2) * s
		var radii: Vector2 = (part[1] as Vector2) * s + Vector2.ONE * pad
		rect = rect.merge(Rect2(centre - radii, radii * 2.0))
	return rect


## Most tiles solid props may block on a grid, keeping FREE_TILES_PER_ENEMY free for each
## enemy of the highest possible spawn limit (StatMath.MAX_SPAWN_LIMIT, P4-12).
static func max_blocked(grid: Vector2i) -> int:
	return maxi(grid.x * grid.y - StatMath.MAX_SPAWN_LIMIT * FREE_TILES_PER_ENEMY, 0)


## Picks random props for `counts` (kind name -> amount) on a grid. `cell_to_world` maps a
## cell to its world position. Returns dictionaries {kind, cell, pos, variant}, back to
## front. Solid props never share a cell and stop at `max_blocked` tiles in total.
static func plan(counts: Dictionary, grid: Vector2i, cell_to_world: Callable,
		rng: RandomNumberGenerator, max_blocked_tiles: int = -1,
		board: PackedVector2Array = PackedVector2Array()) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var blocked: Dictionary = {}
	if max_blocked_tiles < 0:
		max_blocked_tiles = max_blocked(grid)
	if grid.x <= 0 or grid.y <= 0:
		return result
	for key: Variant in counts.keys():
		var kind_name := StringName(str(key))
		if not KIND_NAMES.has(kind_name):
			push_warning("ArenaDecor: unknown decoration kind '%s'" % kind_name)
			continue
		var kind: Kind = KIND_NAMES[kind_name]
		for i in int(counts[key]):
			if kind == Kind.PATH:
				_plan_path(result, grid, cell_to_world, rng, board)
				continue
			var prop := _place(kind, grid, cell_to_world, rng, board, blocked)
			if prop.is_empty():
				continue
			if blocks(kind, prop.variant):
				var covered := covered_cells(prop, grid, cell_to_world)
				# Solid props never overlap: skip one that would cover a blocked cell.
				var overlaps := false
				for c in covered:
					if blocked.has(c):
						overlaps = true
						break
				if overlaps or blocked.size() + covered.size() > max_blocked_tiles:
					continue
				for c in covered:
					blocked[c] = true
				prop["blocked"] = covered
			result.append(prop)
	# Back to front: paths and ground marks first, then by screen height.
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.kind != b.kind and (a.kind == Kind.PATH or b.kind == Kind.PATH):
			return a.kind == Kind.PATH
		return a.pos.y < b.pos.y)
	return result


## Random scale of a prop (also used by its draw function), from its variant.
static func prop_scale(kind: Kind, variant: int) -> float:
	match kind:
		Kind.PATH:
			return 0.9 + float(variant % 5) * 0.06
		Kind.ROCK:
			return 0.8 + float(variant % 4) * 0.15
		Kind.BUSH:
			return 0.85 + float(variant % 4) * 0.1
		Kind.TREE:
			return 0.9 + float(variant % 4) * 0.1
		_:
			if SHADOW_RADII.has(kind):
				return 0.9 + float(variant % 4) * 0.07
			return 1.0


## Rotation of a path patch: bit 8 of the variant picks the +y walk axis, else +x.
static func path_angle(variant: int) -> float:
	return -PATH_ANGLE if (variant >> 8) & 1 == 1 else PATH_ANGLE


## Base footprint (shadow ellipse) of a prop: {"offset": Vector2, "radii": Vector2}.
static func footprint(kind: Kind, variant: int) -> Dictionary:
	var s := prop_scale(kind, variant)
	match kind:
		Kind.PATH:
			return {"offset": Vector2.ZERO, "radii": (PATH_RADII + Vector2.ONE * PATH_EDGE) * s,
					"angle": path_angle(variant)}
		Kind.ROCK:
			return {"offset": Vector2.ZERO, "radii": ROCK_RADII * s}
		Kind.BUSH:
			return {"offset": BUSH_OFFSET * s, "radii": BUSH_RADII * s}
		Kind.TREE:
			return {"offset": TREE_SHADOW_OFFSET * s, "radii": TREE_SHADOW_RADII * s}
		Kind.GRASS:
			return {"offset": Vector2.ZERO, "radii": GRASS_RADII}
		_:
			if SHADOW_RADII.has(kind):
				var result := {"offset": Vector2.ZERO, "radii": SHADOW_RADII[kind] * s}
				if ANGLED.has(kind):
					result["angle"] = path_angle(variant)
				return result
			return {"offset": Vector2.ZERO, "radii": FLOWER_RADII}


## Lowest point of a prop's ground shadow (its footprint ellipse), relative to its base point.
## A tall prop's DecorProp node sits there, so it y-sorts by the same ground point as the
## creatures (CreatureView.ground_offset).
static func ground_offset(kind: Kind, variant: int) -> Vector2:
	var fp := footprint(kind, variant)
	var radii: Vector2 = fp.radii
	var angle: float = fp.get("angle", 0.0)
	# Lowest point of a rotated ellipse: sqrt((rx sin a)^2 + (ry cos a)^2) below its centre.
	var reach := Vector2(radii.x * sin(angle), radii.y * cos(angle)).length()
	return Vector2(0.0, (fp.offset as Vector2).y + reach)


## True when the whole footprint of a prop at `pos` lies inside `board` (an empty board
## accepts everything).
static func footprint_inside(kind: Kind, pos: Vector2, variant: int,
		board: PackedVector2Array) -> bool:
	if board.size() < 3:
		return true
	var fp := footprint(kind, variant)
	var center: Vector2 = pos + (fp.offset as Vector2)
	var radii: Vector2 = fp.radii
	for i in FOOTPRINT_SAMPLES:
		var a := TAU * float(i) / float(FOOTPRINT_SAMPLES)
		var offset := (Vector2(cos(a), sin(a)) * radii).rotated(fp.get("angle", 0.0) as float)
		if not Geometry2D.is_point_in_polygon(center + offset, board):
			return false
	return true


## One prop on a random cell whose footprint is on the board (and, for solid props, whose
## cell is free). Empty if no spot is found in PLACE_TRIES tries.
static func _place(kind: Kind, grid: Vector2i, cell_to_world: Callable, rng: RandomNumberGenerator,
		board: PackedVector2Array, blocked: Dictionary) -> Dictionary:
	for t in PLACE_TRIES:
		var cell := _random_cell(grid, rng, kind == Kind.TREE)
		var prop := _prop(kind, cell, cell_to_world, rng)
		if blocks(kind, prop.variant):
			# Solid props never overlap: every cell it would cover must be free.
			var overlaps := false
			for c in covered_cells(prop, grid, cell_to_world):
				if blocked.has(c):
					overlaps = true
					break
			if overlaps:
				continue
		if footprint_inside(kind, prop.pos, prop.variant, board):
			return prop
	return {}


static func _prop(kind: Kind, cell: Vector2i, cell_to_world: Callable,
		rng: RandomNumberGenerator) -> Dictionary:
	var jitter := Vector2(rng.randf_range(-JITTER.x, JITTER.x), rng.randf_range(-JITTER.y, JITTER.y))
	return {"kind": kind, "cell": cell,
			"pos": (cell_to_world.call(cell) as Vector2) + jitter, "variant": rng.randi()}


static func _random_cell(grid: Vector2i, rng: RandomNumberGenerator, edge_only: bool) -> Vector2i:
	if not edge_only:
		return Vector2i(rng.randi_range(0, grid.x - 1), rng.randi_range(0, grid.y - 1))
	# Resample until the cell is in the edge band (the band is never empty: it includes the border).
	while true:
		var cell := Vector2i(rng.randi_range(0, grid.x - 1), rng.randi_range(0, grid.y - 1))
		var edge_dist := mini(mini(cell.x, cell.y), mini(grid.x - 1 - cell.x, grid.y - 1 - cell.y))
		if edge_dist < TREE_EDGE_BAND:
			return cell
	return Vector2i.ZERO


static func _plan_path(result: Array[Dictionary], grid: Vector2i, cell_to_world: Callable,
		rng: RandomNumberGenerator, board: PackedVector2Array) -> void:
	var cell := Vector2i(rng.randi_range(0, grid.x - 1), rng.randi_range(0, grid.y - 1))
	var dir := Vector2i(1, 0) if rng.randf() < 0.5 else Vector2i(0, 1)
	if rng.randf() < 0.5:
		dir = -dir
	var visited: Dictionary = {}
	for i in PATH_STEPS:
		visited[cell] = true
		result.append_array(_path_patch(cell, dir, cell_to_world, rng, board))
		# Mostly straight, sometimes a turn. Never leave the grid or revisit a cell: try the
		# other iso axis, and end the walk when nothing is free.
		var turn_a := Vector2i(dir.y, dir.x)
		var options: Array[Vector2i] = [dir, turn_a, -turn_a]
		if rng.randf() < 0.3:
			options = [turn_a, -turn_a, dir]
		if rng.randf() < 0.5:
			var swap := options[1]
			options[1] = options[2]
			options[2] = swap
		var moved := false
		for d in options:
			var next := cell + d
			if next.x >= 0 and next.y >= 0 and next.x < grid.x and next.y < grid.y \
					and not visited.has(next):
				dir = d
				cell = next
				moved = true
				break
		if not moved:
			break


## One path patch (an array with 0 or 1 prop): on the cell centre, shifted only along the walk
## axis, kept if its footprint is on the board.
static func _path_patch(cell: Vector2i, dir: Vector2i, cell_to_world: Callable,
		rng: RandomNumberGenerator, board: PackedVector2Array) -> Array[Dictionary]:
	var along_y := dir.y != 0
	var axis := Vector2(-2.0, 1.0).normalized() if along_y else Vector2(2.0, 1.0).normalized()
	var variant := (rng.randi() & ~256) | (256 if along_y else 0)
	var prop := {"kind": Kind.PATH, "cell": cell, "variant": variant,
			"pos": (cell_to_world.call(cell) as Vector2) + axis * rng.randf_range(-PATH_JITTER, PATH_JITTER)}
	var out: Array[Dictionary] = []
	if footprint_inside(Kind.PATH, prop.pos, prop.variant, board):
		out.append(prop)
	return out


## Cells blocked by solid props, as a set (cell -> true).
func blocked_cells() -> Dictionary:
	var blocked: Dictionary = {}
	for prop in props:
		for c: Vector2i in prop.get("blocked", []):
			blocked[c] = true
	return blocked


## Replaces the props with a fresh random set for an area. Flat props are drawn by this
## node; solid ones become DecorProp nodes under `tall_parent` (if set).
func rebuild(def: AreaDef, cell_to_world: Callable, board: PackedVector2Array = PackedVector2Array(),
		rng: RandomNumberGenerator = null) -> void:
	_ramp = def.tile_ramp
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	props = plan(def.decorations, def.grid_size, cell_to_world, rng, -1, board)
	if tall_parent != null:
		for child in tall_parent.get_children():
			if child is DecorProp:
				tall_parent.remove_child(child)
				child.queue_free()
		for prop in props:
			if is_tall(prop.kind, prop.variant):
				var node := DecorProp.new()
				node.setup(self, prop.kind, prop.variant)
				# The node sits on the bottom of the prop's shadow and draws back up from it.
				node.position = tall_parent.to_local(to_global(
						(prop.pos as Vector2) + ground_offset(prop.kind, prop.variant)))
				tall_parent.add_child(node)
	queue_redraw()


func _draw() -> void:
	# Paths first, in two passes so the dark edge only shows around the whole strip.
	for stage in 2:
		for prop in props:
			if prop.kind == Kind.PATH:
				_draw_path(self, prop.pos, prop.variant, stage)
	for prop in props:
		if prop.kind != Kind.PATH and not is_tall(prop.kind, prop.variant):
			draw_prop(self, prop.kind, prop.pos, prop.variant)


## Sets the area ramp the props are drawn in, for drawing props without rebuild (the arena's
## area bar, P3-5).
func set_ramp(ramp_name: StringName) -> void:
	_ramp = ramp_name


## Draws one prop on `ci` at `pos` (used by this node for flat props and by DecorProp).
func draw_prop(ci: CanvasItem, kind: Kind, pos: Vector2, variant: int) -> void:
	match kind:
		Kind.ROCK:
			_draw_rock(ci, pos, variant)
		Kind.GRASS:
			_draw_grass(ci, pos, variant)
		Kind.FLOWER:
			_draw_flower(ci, pos, variant)
		Kind.BUSH:
			_draw_bush(ci, pos, variant)
		Kind.TREE:
			_draw_tree(ci, pos, variant)
		_:
			_draw_area_prop(ci, kind, pos, variant)


## Filled ellipse with the standard outline.
func _blob(ci: CanvasItem, center: Vector2, radii: Vector2, fill: Color) -> void:
	var points := PackedVector2Array()
	for i in 20:
		var a := TAU * float(i) / 20.0
		points.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	ci.draw_colored_polygon(points, fill)
	points.append(points[0])
	ci.draw_polyline(points, Palette.OUTLINE, Palette.OUTLINE_WIDTH, true)


## Highlight dot toward the light on a blob.
func _glint(ci: CanvasItem, center: Vector2, radii: Vector2, color: Color) -> void:
	ci.draw_circle(center + Palette.LIGHT_DIR * radii * 0.45, minf(radii.x, radii.y) * 0.3, color)


func _draw_path(ci: CanvasItem, pos: Vector2, variant: int, stage: int) -> void:
	var radii := PATH_RADII * prop_scale(Kind.PATH, variant)
	var angle := path_angle(variant)
	if stage == 0:
		ci.draw_colored_polygon(_ellipse(pos, radii + Vector2.ONE * PATH_EDGE, angle),
				Palette.shade(PATH_RAMP, 0))
	else:
		ci.draw_colored_polygon(_ellipse(pos, radii, angle), Palette.shade(PATH_RAMP, 1))
		ci.draw_colored_polygon(_ellipse(pos + Palette.LIGHT_DIR * 2.0, radii * 0.7, angle),
				Palette.shade(PATH_RAMP, 2))


func _ellipse(center: Vector2, radii: Vector2, angle: float = 0.0) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 20:
		var a := TAU * float(i) / 20.0
		points.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y).rotated(angle))
	return points


func _draw_rock(ci: CanvasItem, pos: Vector2, variant: int) -> void:
	var radii := ROCK_RADII * prop_scale(Kind.ROCK, variant)
	var c := pos + Vector2(0.0, -radii.y * 0.5)
	_blob(ci, c, radii, Palette.shade(ROCK_RAMP, 1))
	_blob(ci, c + Palette.LIGHT_DIR * 2.0, radii * 0.6, Palette.shade(ROCK_RAMP, 2))
	_glint(ci, c, radii, Palette.shade(ROCK_RAMP, 3))


func _draw_grass(ci: CanvasItem, pos: Vector2, variant: int) -> void:
	var count := 3 + variant % 2
	for i in count:
		var x := (float(i) - float(count - 1) / 2.0) * 5.0
		var h := 9.0 + float((variant >> (i + 2)) % 4) * 2.0
		var blade := PackedVector2Array([pos + Vector2(x - 3.0, 0.0), pos + Vector2(x + x * 0.2, -h),
				pos + Vector2(x + 3.0, 0.0)])
		ci.draw_colored_polygon(blade, Palette.shade(_ramp, 2))
		ci.draw_polyline(PackedVector2Array([blade[0], blade[1], blade[2]]), Palette.OUTLINE,
				Palette.OUTLINE_WIDTH, true)


func _draw_flower(ci: CanvasItem, pos: Vector2, variant: int) -> void:
	var petal := Palette.shade(FLOWER_RAMPS[variant % FLOWER_RAMPS.size()], 2)
	ci.draw_line(pos, pos + Vector2(0.0, -9.0), Palette.OUTLINE, Palette.OUTLINE_WIDTH + 1.0)
	ci.draw_line(pos, pos + Vector2(0.0, -9.0), Palette.shade(_ramp, 0), 1.0)
	var head := pos + Vector2(0.0, -11.0)
	for i in 5:
		var a := TAU * float(i) / 5.0
		_blob(ci, head + Vector2(cos(a), sin(a)) * 3.5, Vector2(3.0, 3.0), petal)
	_blob(ci, head, Vector2(2.5, 2.5), Palette.shade(&"desert", 3))


func _draw_bush(ci: CanvasItem, pos: Vector2, variant: int) -> void:
	var s := prop_scale(Kind.BUSH, variant)
	ci.draw_colored_polygon(_ellipse(pos + BUSH_OFFSET * s, BUSH_RADII * s), Palette.shade(_ramp, 0))
	for part in BUSH_PARTS:
		_blob(ci, pos + (part[0] as Vector2) * s, (part[1] as Vector2) * s, Palette.shade(_ramp, part[2] as int))
	for part in BUSH_PARTS:
		_glint(ci, pos + (part[0] as Vector2) * s, (part[1] as Vector2) * s, Palette.shade(_ramp, 3))


func _draw_tree(ci: CanvasItem, pos: Vector2, variant: int) -> void:
	var s := prop_scale(Kind.TREE, variant)
	# Shadow on the ground, trunk, then three stacked crowns.
	ci.draw_colored_polygon(_ellipse(pos + TREE_SHADOW_OFFSET * s, TREE_SHADOW_RADII * s), Palette.shade(_ramp, 0))
	var trunk := Rect2(pos + TREE_TRUNK.position * s, TREE_TRUNK.size * s)
	ci.draw_rect(trunk, Palette.shade(TRUNK_RAMP, 0))
	ci.draw_rect(Rect2(trunk.position, Vector2(trunk.size.x * 0.4, trunk.size.y)), Palette.shade(TRUNK_RAMP, 1))
	ci.draw_rect(trunk, Palette.OUTLINE, false, Palette.OUTLINE_WIDTH)
	for crown in TREE_CROWNS:
		var c := pos + (crown[0] as Vector2) * s
		var r := (crown[1] as Vector2) * s
		_blob(ci, c, r, Palette.shade(_ramp, crown[2] as int))
		_glint(ci, c, r, Palette.shade(_ramp, 3))


# ---- P4-9: props of the other areas. Each function draws at `pos` (the base point) with the
# ---- scale from prop_scale; shapes are in pixels at scale 1 (y up is negative).

func _draw_area_prop(ci: CanvasItem, kind: Kind, pos: Vector2, variant: int) -> void:
	match kind:
		Kind.MUSHROOM:
			_draw_mushroom(ci, pos, variant)
		Kind.LOG:
			_draw_log(ci, pos, variant)
		Kind.WATER:
			_draw_water(ci, pos, variant)
		Kind.REED:
			_draw_reed(ci, pos, variant)
		Kind.LILY:
			_draw_lily(ci, pos, variant)
		Kind.SHELL:
			_draw_shell(ci, pos, variant)
		Kind.CORAL:
			_draw_coral(ci, pos, variant)
		Kind.CACTUS:
			_draw_cactus(ci, pos, variant)
		Kind.SANDSTONE:
			_draw_sandstone(ci, pos, variant)
		Kind.BONES:
			_draw_bones(ci, pos, variant)
		Kind.SHRUB:
			_draw_shrub(ci, pos, variant)
		Kind.DUNE:
			_draw_dune(ci, pos, variant)
		Kind.LAVA:
			_draw_lava(ci, pos, variant)
		Kind.PILLAR:
			_draw_pillar(ci, pos, variant)
		Kind.VENT:
			_draw_vent(ci, pos, variant)
		Kind.CHARRED:
			_draw_charred(ci, pos, variant)
		Kind.CRACKS:
			_draw_crack(ci, kind, pos, variant, LAVA_RAMP, false)
		Kind.ICE:
			_draw_ice(ci, pos, variant)
		Kind.PINE:
			_draw_pine(ci, pos, variant)
		Kind.DRIFT:
			_draw_drift(ci, pos, variant)
		Kind.ICEPATCH:
			_draw_icepatch(ci, pos, variant)
		Kind.CRYSTAL:
			_draw_crystal(ci, pos, variant)
		Kind.SHARD:
			_draw_shard(ci, pos, variant)
		Kind.GLOWCRACK:
			_draw_crack(ci, kind, pos, variant, CRYSTAL_RAMP, true)


## Ground shadow of a P4-9 kind (its footprint ellipse) in the area's darkest shade.
func _shadow(ci: CanvasItem, kind: Kind, pos: Vector2, variant: int) -> void:
	var fp := footprint(kind, variant)
	ci.draw_colored_polygon(_ellipse(pos + (fp.offset as Vector2), fp.radii as Vector2,
			fp.get("angle", 0.0) as float), Palette.shade(_ramp, 0))


## Filled, outlined polygon from points at scale 1 (convex or simple shapes only).
func _poly(ci: CanvasItem, pos: Vector2, s: float, pts: PackedVector2Array, fill: Color,
		outline: bool = true) -> void:
	var out := PackedVector2Array()
	for v in pts:
		out.append(pos + v * s)
	ci.draw_colored_polygon(out, fill)
	if outline:
		out.append(out[0])
		ci.draw_polyline(out, Palette.OUTLINE, Palette.OUTLINE_WIDTH, true)


## Thick rounded strokes, each [from, to, width] at scale 1: every outline first, then every
## fill, so touching strokes merge into one outlined shape.
func _strokes(ci: CanvasItem, pos: Vector2, s: float, segs: Array[Array], fill: Color) -> void:
	for pass_index in 2:
		for seg in segs:
			var a := pos + (seg[0] as Vector2) * s
			var b := pos + (seg[1] as Vector2) * s
			var w := (seg[2] as float) * s
			if pass_index == 0:
				w += Palette.OUTLINE_WIDTH
			var colour := Palette.OUTLINE if pass_index == 0 else fill
			ci.draw_line(a, b, colour, w, true)
			ci.draw_circle(a, w / 2.0, colour)
			ci.draw_circle(b, w / 2.0, colour)


func _draw_mushroom(ci: CanvasItem, pos: Vector2, variant: int) -> void:
	var s := prop_scale(Kind.MUSHROOM, variant)
	_shadow(ci, Kind.MUSHROOM, pos, variant)
	_poly(ci, pos, s, PackedVector2Array([Vector2(-2.0, 0.0), Vector2(-2.0, -6.0),
			Vector2(2.0, -6.0), Vector2(2.0, 0.0)]), Palette.shade(BONE_RAMP, 3))
	_blob(ci, pos + Vector2(0.0, -7.0) * s, Vector2(7.0, 4.5) * s, Palette.shade(MUSHROOM_RAMP, 2))
	ci.draw_circle(pos + Vector2(-2.5, -8.0) * s, 1.3 * s, Palette.shade(MUSHROOM_RAMP, 3))
	ci.draw_circle(pos + Vector2(2.5, -6.5) * s, 1.0 * s, Palette.shade(MUSHROOM_RAMP, 3))


func _draw_log(ci: CanvasItem, pos: Vector2, variant: int) -> void:
	var s := prop_scale(Kind.LOG, variant)
	_shadow(ci, Kind.LOG, pos, variant)
	_poly(ci, pos, s, PackedVector2Array([Vector2(-14.0, -8.0), Vector2(10.0, -8.0),
			Vector2(10.0, 0.0), Vector2(-14.0, 0.0)]), Palette.shade(TRUNK_RAMP, 1))
	ci.draw_line(pos + Vector2(-13.0, -6.0) * s, pos + Vector2(9.0, -6.0) * s,
			Palette.shade(TRUNK_RAMP, 2), 1.5 * s)
	_blob(ci, pos + Vector2(10.0, -4.0) * s, Vector2(3.5, 4.5) * s, Palette.shade(TRUNK_RAMP, 2))
	_blob(ci, pos + Vector2(10.0, -4.0) * s, Vector2(1.6, 2.4) * s, Palette.shade(TRUNK_RAMP, 1))


func _draw_water(ci: CanvasItem, pos: Vector2, variant: int) -> void:
	var s := prop_scale(Kind.WATER, variant)
	var c := pos + Vector2(0.0, -3.0) * s
	_blob(ci, c, Vector2(24.0, 10.0) * s, Palette.shade(WATER_RAMP, 3))
	_blob(ci, c, Vector2(21.0, 8.0) * s, Palette.shade(WATER_RAMP, 1))
	ci.draw_colored_polygon(_ellipse(c + Palette.LIGHT_DIR * 2.0 * s, Vector2(15.0, 5.5) * s),
			Palette.shade(WATER_RAMP, 2))
	ci.draw_arc(c + Vector2(-5.0, 0.0) * s, 4.0 * s, PI * 0.1, PI * 0.9, 8, Palette.shade(WATER_RAMP, 3), 1.0)
	ci.draw_arc(c + Vector2(8.0, 1.5) * s, 3.0 * s, PI * 0.1, PI * 0.9, 8, Palette.shade(WATER_RAMP, 3), 1.0)


func _draw_reed(ci: CanvasItem, pos: Vector2, variant: int) -> void:
	var s := prop_scale(Kind.REED, variant)
	_shadow(ci, Kind.REED, pos, variant)
	var segs: Array[Array] = [
		[Vector2(-8.0, 0.0), Vector2(-11.0, -30.0), 2.0], [Vector2(-3.0, 0.0), Vector2(-3.0, -38.0), 2.0],
		[Vector2(3.0, 0.0), Vector2(4.0, -34.0), 2.0], [Vector2(8.0, 0.0), Vector2(11.0, -28.0), 2.0],
	]
	_strokes(ci, pos, s, segs, Palette.shade(REED_RAMP, 2))
	for tip: Vector2 in [Vector2(-3.0, -38.0), Vector2(4.0, -34.0)]:
		_blob(ci, pos + (tip + Vector2(0.0, 1.0)) * s, Vector2(2.2, 5.0) * s, Palette.shade(TRUNK_RAMP, 0))


func _draw_lily(ci: CanvasItem, pos: Vector2, variant: int) -> void:
	var s := prop_scale(Kind.LILY, variant)
	var c := pos + Vector2(0.0, -2.0) * s
	_blob(ci, c, Vector2(10.0, 5.0) * s, Palette.shade(REED_RAMP, 1))
	# A wedge cut out of the pad, in the water colour.
	ci.draw_colored_polygon(PackedVector2Array([c, c + Vector2(10.0, -2.0) * s, c + Vector2(10.0, 2.0) * s]),
			Palette.shade(_ramp, 1))
	_blob(ci, c + Vector2(-3.0, -1.0) * s, Vector2(2.5, 1.8) * s, Palette.shade(MUSHROOM_RAMP, 2))


func _draw_shell(ci: CanvasItem, pos: Vector2, variant: int) -> void:
	var s := prop_scale(Kind.SHELL, variant)
	var c := pos + Vector2(0.0, -2.0) * s
	_blob(ci, c, Vector2(6.0, 3.5) * s, Palette.shade(MUSHROOM_RAMP, 3))
	for i in 3:
		var x := (float(i) - 1.0) * 2.4
		ci.draw_line(c + Vector2(x * 0.3, 2.0) * s, c + Vector2(x, -2.5) * s, Palette.shade(MUSHROOM_RAMP, 1), 1.0)


func _draw_coral(ci: CanvasItem, pos: Vector2, variant: int) -> void:
	var s := prop_scale(Kind.CORAL, variant)
	_shadow(ci, Kind.CORAL, pos, variant)
	var segs: Array[Array] = [
		[Vector2(0.0, -2.0), Vector2(-9.0, -20.0), 4.5], [Vector2(0.0, -2.0), Vector2(0.0, -29.0), 4.5],
		[Vector2(0.0, -2.0), Vector2(9.0, -22.0), 4.5], [Vector2(-9.0, -20.0), Vector2(-13.0, -28.0), 3.5],
		[Vector2(9.0, -22.0), Vector2(13.0, -30.0), 3.5],
	]
	_strokes(ci, pos, s, segs, Palette.shade(CORAL_RAMP, 1))
	for seg in segs:
		ci.draw_line(pos + (seg[0] as Vector2) * s + Vector2(-1.0, 0.0) * s,
				pos + (seg[1] as Vector2) * s + Vector2(-1.0, 0.0) * s, Palette.shade(CORAL_RAMP, 2), 1.2 * s)
	for tip: Vector2 in [Vector2(-13.0, -28.0), Vector2(0.0, -29.0), Vector2(13.0, -30.0)]:
		ci.draw_circle(pos + tip * s, 1.6 * s, Palette.shade(CORAL_RAMP, 3))


func _draw_cactus(ci: CanvasItem, pos: Vector2, variant: int) -> void:
	var s := prop_scale(Kind.CACTUS, variant)
	_shadow(ci, Kind.CACTUS, pos, variant)
	var segs: Array[Array] = [
		[Vector2(0.0, -4.0), Vector2(0.0, -32.0), 10.0],
		[Vector2(0.0, -14.0), Vector2(-11.0, -14.0), 6.0], [Vector2(-11.0, -14.0), Vector2(-11.0, -25.0), 6.0],
		[Vector2(0.0, -21.0), Vector2(11.0, -21.0), 6.0], [Vector2(11.0, -21.0), Vector2(11.0, -29.0), 6.0],
	]
	_strokes(ci, pos, s, segs, Palette.shade(CACTUS_RAMP, 1))
	ci.draw_line(pos + Vector2(-2.0, -6.0) * s, pos + Vector2(-2.0, -30.0) * s,
			Palette.shade(CACTUS_RAMP, 2), 2.0 * s)
	ci.draw_circle(pos + Vector2(0.0, -37.0) * s, 2.5 * s, Palette.shade(MUSHROOM_RAMP, 2))


func _draw_sandstone(ci: CanvasItem, pos: Vector2, variant: int) -> void:
	var s := prop_scale(Kind.SANDSTONE, variant)
	_blob(ci, pos + Vector2(0.0, -3.0) * s, Vector2(13.0, 6.0) * s, Palette.shade(BONE_RAMP, 0))
	_blob(ci, pos + Vector2(-1.0, -6.5) * s, Vector2(10.0, 4.5) * s, Palette.shade(BONE_RAMP, 1))
	_blob(ci, pos + Vector2(-2.0, -9.5) * s, Vector2(6.5, 3.0) * s, Palette.shade(BONE_RAMP, 2))


## One bone: a shaft with a rounded knob pair at each end, lit from the top left.
func _bone(ci: CanvasItem, pos: Vector2, from: Vector2, to: Vector2, s: float) -> void:
	var dir := (to - from).normalized()
	var perp := Vector2(-dir.y, dir.x)
	var knobs: Array[Vector2] = []
	for end: Vector2 in [from, to]:
		knobs.append(end + perp * 1.9)
		knobs.append(end - perp * 1.9)
	for pass_index in 2:
		var colour := Palette.OUTLINE if pass_index == 0 else Palette.shade(BONE_RAMP, 3)
		var extra := Palette.OUTLINE_WIDTH / 2.0 if pass_index == 0 else 0.0
		ci.draw_line((pos + (from) * s), (pos + (to) * s), colour, (3.0 + extra * 2.0) * s)
		for k in knobs:
			ci.draw_circle((pos + (k) * s), (2.2 + extra) * s, colour)
	# Shade on the lower side of the shaft and a highlight on the upper side.
	ci.draw_line((pos + (from + perp * 0.9) * s), (pos + (to + perp * 0.9) * s), Palette.shade(BONE_RAMP, 2), 1.0 * s)
	ci.draw_line((pos + (from - perp * 0.9) * s), (pos + (to - perp * 0.9) * s), Palette.shade(BONE_RAMP, 3), 0.8 * s)


func _draw_bones(ci: CanvasItem, pos: Vector2, variant: int) -> void:
	var s := prop_scale(Kind.BONES, variant)
	_shadow(ci, Kind.BONES, pos, variant)
	# A crossed pair of bones with a small skull on top.
	_bone(ci, pos, Vector2(-11.0, -2.0), Vector2(10.0, -8.0), s)
	_bone(ci, pos, Vector2(-11.0, -8.0), Vector2(10.0, -2.0), s)
	_blob(ci, pos + Vector2(0.0, -7.0) * s, Vector2(4.6, 4.0) * s, Palette.shade(BONE_RAMP, 3))
	_blob(ci, pos + Vector2(0.0, -3.6) * s, Vector2(2.6, 1.8) * s, Palette.shade(BONE_RAMP, 2))
	ci.draw_circle(pos + Vector2(-1.7, -7.2) * s, 1.1 * s, Palette.OUTLINE)
	ci.draw_circle(pos + Vector2(1.7, -7.2) * s, 1.1 * s, Palette.OUTLINE)


func _draw_shrub(ci: CanvasItem, pos: Vector2, variant: int) -> void:
	var s := prop_scale(Kind.SHRUB, variant)
	var segs: Array[Array] = []
	for tip: Vector2 in [Vector2(-9.0, -9.0), Vector2(-4.0, -12.0), Vector2(2.0, -13.0),
			Vector2(8.0, -10.0), Vector2(11.0, -5.0)]:
		segs.append([Vector2.ZERO, tip, 1.8])
	_strokes(ci, pos, s, segs, Palette.shade(BONE_RAMP, 0))
	for seg in segs:
		ci.draw_circle(pos + (seg[1] as Vector2) * s, 1.4 * s, Palette.shade(BONE_RAMP, 2))


func _draw_dune(ci: CanvasItem, pos: Vector2, variant: int) -> void:
	var s := prop_scale(Kind.DUNE, variant)
	var radii := SHADOW_RADII[Kind.DUNE] * s
	var angle := path_angle(variant)
	ci.draw_colored_polygon(_ellipse(pos, radii, angle), Palette.shade(_ramp, 0))
	ci.draw_colored_polygon(_ellipse(pos + Palette.LIGHT_DIR * 3.0 * s, radii * 0.88, angle), Palette.shade(_ramp, 2))
	ci.draw_colored_polygon(_ellipse(pos + Palette.LIGHT_DIR * 5.0 * s, radii * Vector2(0.6, 0.45), angle),
			Palette.shade(_ramp, 3))


func _draw_lava(ci: CanvasItem, pos: Vector2, variant: int) -> void:
	var s := prop_scale(Kind.LAVA, variant)
	var axis := Vector2(-2.0, 1.0).normalized() if (variant >> 8) & 1 == 1 else Vector2(2.0, 1.0).normalized()
	var parts: Array[Array] = []
	for i in LAVA_OFFSETS.size():
		parts.append([LAVA_OFFSETS[i], Vector2(17.0, 9.0) if i % 3 != 0 else Vector2(15.0, 8.0)])
	for part in parts:
		_blob(ci, pos + axis * (part[0] as float) * s, ((part[1] as Vector2) + Vector2(2.5, 2.0)) * s,
				Palette.shade(&"stone", 0))
	for part in parts:
		var c := pos + axis * (part[0] as float) * s
		ci.draw_colored_polygon(_ellipse(c, (part[1] as Vector2) * s), Palette.shade(LAVA_RAMP, 2))
	for part in parts:
		var c := pos + axis * (part[0] as float) * s
		ci.draw_colored_polygon(_ellipse(c + Palette.LIGHT_DIR * 1.5 * s, (part[1] as Vector2) * 0.55 * s),
				Palette.shade(LAVA_RAMP, 3))


func _draw_pillar(ci: CanvasItem, pos: Vector2, variant: int) -> void:
	var s := prop_scale(Kind.PILLAR, variant)
	_shadow(ci, Kind.PILLAR, pos, variant)
	# [centre x, width, height], the tall middle column first.
	for col: Array in [[0.0, 10.0, 38.0], [-9.0, 8.0, 24.0], [9.0, 8.0, 30.0]]:
		var x: float = col[0]
		var hw: float = (col[1] as float) / 2.0
		var h: float = col[2]
		_poly(ci, pos, s, PackedVector2Array([Vector2(x - hw, 0.0), Vector2(x - hw, -h),
				Vector2(x + hw, -h), Vector2(x + hw, 0.0)]), Palette.shade(&"stone", 0))
		ci.draw_rect(Rect2(pos + Vector2(x - hw, -h) * s, Vector2(hw * 0.9, h) * s), Palette.shade(&"stone", 1))
		_blob(ci, pos + Vector2(x, -h) * s, Vector2(hw, 2.5) * s, Palette.shade(&"stone", 2))
	ci.draw_line(pos + Vector2(0.0, -8.0) * s, pos + Vector2(1.0, -18.0) * s, Palette.shade(LAVA_RAMP, 2), 1.2 * s)


func _draw_vent(ci: CanvasItem, pos: Vector2, variant: int) -> void:
	var s := prop_scale(Kind.VENT, variant)
	_blob(ci, pos + Vector2(0.0, -3.0) * s, Vector2(9.0, 4.0) * s, Palette.shade(&"stone", 1))
	_blob(ci, pos + Vector2(0.0, -5.0) * s, Vector2(5.0, 2.2) * s, Palette.shade(&"stone", 0))
	ci.draw_colored_polygon(_ellipse(pos + Vector2(0.0, -5.0) * s, Vector2(3.0, 1.0) * s), Palette.shade(LAVA_RAMP, 2))
	_blob(ci, pos + Vector2(-1.0, -12.0) * s, Vector2(3.5, 3.5) * s, Palette.shade(&"stone", 2))
	_blob(ci, pos + Vector2(2.0, -18.0) * s, Vector2(4.5, 4.5) * s, Palette.shade(&"stone", 3))
	_blob(ci, pos + Vector2(-2.0, -24.0) * s, Vector2(3.0, 3.0) * s, Palette.shade(&"stone", 3))


func _draw_charred(ci: CanvasItem, pos: Vector2, variant: int) -> void:
	var s := prop_scale(Kind.CHARRED, variant)
	_shadow(ci, Kind.CHARRED, pos, variant)
	var segs: Array[Array] = [
		[Vector2(0.0, -1.0), Vector2(1.0, -30.0), 7.0],
		[Vector2(0.0, -18.0), Vector2(-13.0, -30.0), 3.5], [Vector2(1.0, -26.0), Vector2(12.0, -38.0), 3.5],
		[Vector2(-13.0, -30.0), Vector2(-16.0, -40.0), 2.5], [Vector2(12.0, -38.0), Vector2(14.0, -48.0), 2.5],
		[Vector2(1.0, -30.0), Vector2(-2.0, -44.0), 3.0],
	]
	_strokes(ci, pos, s, segs, Palette.shade(&"stone", 0))
	ci.draw_line(pos + Vector2(-1.5, -3.0) * s, pos + Vector2(-0.5, -28.0) * s, Palette.shade(&"stone", 1), 2.0 * s)
	for tip: Vector2 in [Vector2(-16.0, -40.0), Vector2(14.0, -48.0), Vector2(-2.0, -44.0)]:
		ci.draw_circle(pos + tip * s, 1.5 * s, Palette.shade(LAVA_RAMP, 3))
	ci.draw_circle(pos + Vector2(2.0, -12.0) * s, 1.2 * s, Palette.shade(LAVA_RAMP, 2))


func _draw_crack(ci: CanvasItem, kind: Kind, pos: Vector2, variant: int, ramp: StringName,
		glow: bool) -> void:
	var s := prop_scale(kind, variant)
	var angle := path_angle(variant)
	var pts := PackedVector2Array()
	for i in 6:
		var jitter := float((variant >> (i * 2)) & 3) - 1.5
		pts.append(pos + Vector2(-26.0 + float(i) * 10.4, jitter * 2.0).rotated(angle) * s)
	var branch := PackedVector2Array([pts[2], pts[2] + Vector2(4.0, -7.0).rotated(angle) * s])
	var widths: Array[float] = []
	var colours: Array[Color] = []
	if glow:
		widths.assign([5.0, 3.0, 1.2])
		colours.assign([Palette.shade(ramp, 1), Palette.shade(ramp, 2), Palette.shade(ramp, 3)])
	else:
		widths.assign([4.0, 2.5, 1.0])
		colours.assign([Palette.shade(_ramp, 0), Palette.shade(ramp, 2), Palette.shade(ramp, 3)])
	for i in 3:
		ci.draw_polyline(pts, colours[i], widths[i] * s, true)
		ci.draw_polyline(branch, colours[i], widths[i] * 0.7 * s, true)


func _draw_ice(ci: CanvasItem, pos: Vector2, variant: int) -> void:
	var s := prop_scale(Kind.ICE, variant)
	_shadow(ci, Kind.ICE, pos, variant)
	# [left base, right base, tip] of each spike; the big middle one is drawn last.
	for spike: Array in [[-13.0, -3.0, -9.0, -26.0], [3.0, 13.0, 9.0, -30.0], [-7.0, 7.0, 1.0, -44.0]]:
		var bl := Vector2(spike[0] as float, 0.0)
		var br := Vector2(spike[1] as float, 0.0)
		var tip := Vector2(spike[2] as float, spike[3] as float)
		_poly(ci, pos, s, PackedVector2Array([bl, tip, br]), Palette.shade(ICE_RAMP, 2))
		_poly(ci, pos, s, PackedVector2Array([bl, tip, (bl + br) / 2.0]), Palette.shade(ICE_RAMP, 3), false)


func _draw_pine(ci: CanvasItem, pos: Vector2, variant: int) -> void:
	var s := prop_scale(Kind.PINE, variant)
	_shadow(ci, Kind.PINE, pos, variant)
	ci.draw_rect(Rect2(pos + Vector2(-3.0, -10.0) * s, Vector2(6.0, 10.0) * s), Palette.shade(TRUNK_RAMP, 0))
	ci.draw_rect(Rect2(pos + Vector2(-3.0, -10.0) * s, Vector2(6.0, 10.0) * s), Palette.OUTLINE, false, Palette.OUTLINE_WIDTH)
	# [half width, base y, apex y], bottom tier first.
	for tier: Array in [[17.0, -8.0, -30.0], [13.0, -22.0, -44.0], [9.0, -36.0, -60.0]]:
		var hw: float = tier[0]
		var bl := Vector2(-hw, tier[1] as float)
		var br := Vector2(hw, tier[1] as float)
		var apex := Vector2(0.0, tier[2] as float)
		_poly(ci, pos, s, PackedVector2Array([bl, apex, br]), Palette.shade(REED_RAMP, 0))
		_poly(ci, pos, s, PackedVector2Array([apex, apex.lerp(br, 0.55), apex.lerp(bl, 0.55)]),
				Palette.shade(&"frost", 3), false)


func _draw_drift(ci: CanvasItem, pos: Vector2, variant: int) -> void:
	var s := prop_scale(Kind.DRIFT, variant)
	_blob(ci, pos + Vector2(0.0, -2.5) * s, Vector2(16.0, 5.5) * s, Palette.shade(&"frost", 2))
	_blob(ci, pos + Vector2(-1.5, -4.0) * s, Vector2(12.0, 3.8) * s, Palette.shade(&"frost", 3))


func _draw_icepatch(ci: CanvasItem, pos: Vector2, variant: int) -> void:
	var s := prop_scale(Kind.ICEPATCH, variant)
	var radii := SHADOW_RADII[Kind.ICEPATCH] * s
	ci.draw_colored_polygon(_ellipse(pos, radii + Vector2.ONE * 1.5), Palette.shade(ICE_RAMP, 2))
	ci.draw_colored_polygon(_ellipse(pos + Palette.LIGHT_DIR * 1.5, radii * 0.88), Palette.shade(ICE_RAMP, 3))
	ci.draw_line(pos + Vector2(-9.0, -1.0) * s, pos + Vector2(-3.0, -3.0) * s, Palette.shade(&"frost", 3), 1.5 * s)
	ci.draw_line(pos + Vector2(2.0, 1.0) * s, pos + Vector2(7.0, -1.0) * s, Palette.shade(&"frost", 3), 1.5 * s)


func _draw_crystal(ci: CanvasItem, pos: Vector2, variant: int) -> void:
	var s := prop_scale(Kind.CRYSTAL, variant)
	_shadow(ci, Kind.CRYSTAL, pos, variant)
	# Small prisms first, then the tall one; each [outline points], the left half is lit.
	for prism: Array in [
			[Vector2(-15.0, -2.0), Vector2(-15.0, -20.0), Vector2(-10.0, -32.0), Vector2(-5.0, -20.0), Vector2(-4.0, -2.0)],
			[Vector2(5.0, -2.0), Vector2(6.0, -16.0), Vector2(11.0, -26.0), Vector2(16.0, -16.0), Vector2(15.0, -2.0)],
			[Vector2(-8.0, -2.0), Vector2(-9.0, -32.0), Vector2(0.0, -50.0), Vector2(9.0, -32.0), Vector2(8.0, -2.0)]]:
		var pts := PackedVector2Array(prism)
		var mid := pts[2].x
		_poly(ci, pos, s, pts, Palette.shade(CRYSTAL_RAMP, 1))
		_poly(ci, pos, s, PackedVector2Array([pts[0], pts[1], pts[2], Vector2(mid, -2.0)]),
				Palette.shade(CRYSTAL_RAMP, 2), false)
		ci.draw_line(pos + pts[1] * s + Vector2(2.0, 0.0) * s, pos + pts[2] * s + Vector2(0.0, 3.0) * s,
				Palette.shade(CRYSTAL_RAMP, 3), 1.2 * s)


func _draw_shard(ci: CanvasItem, pos: Vector2, variant: int) -> void:
	var s := prop_scale(Kind.SHARD, variant)
	_shadow(ci, Kind.SHARD, pos, variant)
	var pts := PackedVector2Array([Vector2(0.0, -60.0), Vector2(9.0, -38.0), Vector2(0.0, -18.0), Vector2(-9.0, -38.0)])
	_poly(ci, pos, s, pts, Palette.shade(CRYSTAL_RAMP, 1))
	_poly(ci, pos, s, PackedVector2Array([pts[0], pts[3], pts[2]]), Palette.shade(CRYSTAL_RAMP, 2), false)
	ci.draw_line(pos + Vector2(-3.0, -44.0) * s, pos + Vector2(-1.0, -52.0) * s, Palette.shade(CRYSTAL_RAMP, 3), 1.5 * s)

