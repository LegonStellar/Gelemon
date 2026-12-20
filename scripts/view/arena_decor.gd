class_name ArenaDecor
extends Node2D
## Props drawn on top of the ground tiles (P2-11): trees, bushes, grass tufts, flowers,
## rocks and dirt paths. Which kinds an area uses, and how many, is data on
## AreaDef.decorations. They are placed at random each time `rebuild` runs and sit below
## the units (z_index -1, after the Ground layer). Colours come from Palette ramps only.

enum Kind { PATH, ROCK, GRASS, FLOWER, BUSH, TREE }

## Kind names as used in AreaDef.decorations.
const KIND_NAMES: Dictionary[StringName, Kind] = {
	&"path": Kind.PATH, &"rock": Kind.ROCK, &"grass": Kind.GRASS,
	&"flower": Kind.FLOWER, &"bush": Kind.BUSH, &"tree": Kind.TREE,
}
## The one rule for tall vs flat. A prop is tall when its kind is listed here and its drawn
## scale (prop_scale) is at least the listed minimum. Tall props block their tile for enemies
## and draw y-sorted with the units. Everything else (small variants, kinds not listed) is
## flat: drawn on the ground under everything, never blocking.
## Rocks are low (about creature-foot height), so every rock is flat.
const TALL_MIN_SCALE: Dictionary[Kind, float] = {Kind.BUSH: 0.0, Kind.TREE: 0.0}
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
			return Rect2()
	var fp := footprint(kind, variant)
	var shadow_radii: Vector2 = fp.radii
	rect = rect.merge(Rect2((fp.offset as Vector2) - shadow_radii, shadow_radii * 2.0))
	for part in parts:
		var centre: Vector2 = (part[0] as Vector2) * s
		var radii: Vector2 = (part[1] as Vector2) * s + Vector2.ONE * pad
		rect = rect.merge(Rect2(centre - radii, radii * 2.0))
	return rect


## Most tiles solid props may block on a grid, keeping FREE_TILES_PER_ENEMY per enemy free.
static func max_blocked(grid: Vector2i) -> int:
	return maxi(grid.x * grid.y - StatMath.MAX_ENEMIES * FREE_TILES_PER_ENEMY, 0)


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
			if is_tall(kind, prop.variant):
				var covered := covered_cells(prop, grid, cell_to_world)
				var added := 0
				for c in covered:
					if not blocked.has(c):
						added += 1
				if blocked.size() + added > max_blocked_tiles:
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
		if is_tall(kind, prop.variant) and blocked.has(cell):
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
