class_name IsoTiles
extends RefCounted
## Draws isometric ground tiles in code and builds a TileSet from them at runtime.
## Every colour comes from Palette: the area's 4-shade ramp plus Palette.OUTLINE.
##
## The atlas is one row of VARIANT_COUNT tiles. Each tile is a diamond top face
## (TILE_SIZE) with a short block side (TILE_DEPTH) below it, so the map reads as a
## raised board. Lower rows cover the sides of the rows above, so the sides only show
## along the bottom edges of the map.

enum Variant { PLAIN, TUFT, PEBBLES, FLOWER }

const VARIANT_COUNT := 4
## Pixel size of one diamond top face (width, height). 2:1 isometric.
const TILE_SIZE := Vector2i(64, 32)
## Height in pixels of the block side drawn under the top face.
const TILE_DEPTH := 8
## Source id of the atlas inside the TileSet.
const SOURCE_ID := 0
## Share of cells that get each Variant when a map is filled (sums to 1).
const VARIANT_WEIGHTS: Array[float] = [0.7, 0.12, 0.1, 0.08]
## Width of the lit band along the top-left edges of the top face.
const HIGHLIGHT_WIDTH := 2.5
## Gap between the silhouette and the texture edge so the outline is not cut off.
const INSET := 1.0
## Samples per pixel along each axis, for smooth (anti-aliased) edges.
const SUPERSAMPLE := 3

## Ramp indices (see Palette): [0] shadow, [1] base, [2] light, [3] highlight.
const SHADE_SHADOW := 0
const SHADE_BASE := 1
const SHADE_LIGHT := 2
const SHADE_HIGHLIGHT := 3

static var _texture_cache: Dictionary[StringName, ImageTexture] = {}


## Size of one atlas region: the top face plus the block side.
static func region_size() -> Vector2i:
	return Vector2i(TILE_SIZE.x, TILE_SIZE.y + TILE_DEPTH)


## Atlas coordinates of a variant in the TileSet built by build_tile_set().
static func atlas_coords(variant: int) -> Vector2i:
	return Vector2i(clampi(variant, 0, VARIANT_COUNT - 1), 0)


## Maps a roll in [0, 1) to a Variant using VARIANT_WEIGHTS.
static func pick_variant(roll: float) -> int:
	var total := 0.0
	for i in VARIANT_WEIGHTS.size():
		total += VARIANT_WEIGHTS[i]
		if roll < total:
			return i
	return Variant.PLAIN


## An isometric (diamond-down) TileSet whose atlas is drawn from the given Palette ramp.
static func build_tile_set(ramp_name: StringName) -> TileSet:
	var tile_set := TileSet.new()
	tile_set.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	tile_set.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	tile_set.tile_size = TILE_SIZE
	var source := TileSetAtlasSource.new()
	source.texture = atlas_texture(ramp_name)
	source.texture_region_size = region_size()
	tile_set.add_source(source, SOURCE_ID)
	for i in VARIANT_COUNT:
		var coords := atlas_coords(i)
		source.create_tile(coords)
		# Shift the texture down so the diamond top face, not the whole block, sits on the cell.
		source.get_tile_data(coords, 0).texture_origin = Vector2i(0, -TILE_DEPTH / 2)
	return tile_set


## The atlas texture for a ramp, drawn once and cached.
static func atlas_texture(ramp_name: StringName) -> ImageTexture:
	if not _texture_cache.has(ramp_name):
		_texture_cache[ramp_name] = ImageTexture.create_from_image(draw_atlas(ramp_name))
	return _texture_cache[ramp_name]


## Draws every variant side by side into one image.
static func draw_atlas(ramp_name: StringName) -> Image:
	var region := region_size()
	var atlas := Image.create_empty(region.x * VARIANT_COUNT, region.y, false, Image.FORMAT_RGBA8)
	for i in VARIANT_COUNT:
		var tile := draw_tile(ramp_name, i)
		atlas.blit_rect(tile, Rect2i(Vector2i.ZERO, region), Vector2i(region.x * i, 0))
	return atlas


## Draws one tile variant. Pixels outside the block are transparent.
static func draw_tile(ramp_name: StringName, variant: int) -> Image:
	var region := region_size()
	var image := Image.create_empty(region.x, region.y, false, Image.FORMAT_RGBA8)
	var shapes := _tile_shapes(variant)
	var ramp := Palette.ramp(ramp_name)
	var step := 1.0 / SUPERSAMPLE
	var samples := float(SUPERSAMPLE * SUPERSAMPLE)
	for y in region.y:
		for x in region.x:
			var sum := Color.BLACK  # rgb 0; alpha is set below
			var a := 0.0
			for sy in SUPERSAMPLE:
				for sx in SUPERSAMPLE:
					var p := Vector2(x + (sx + 0.5) * step, y + (sy + 0.5) * step)
					var c := _sample(p, shapes, ramp)
					# Premultiplied sum so transparent samples do not darken edges.
					sum += c * c.a
					a += c.a
			if a > 0.0:
				var pixel := sum / a
				pixel.a = a / samples
				image.set_pixel(x, y, pixel)
	return image


## Corner points of the top face: top, right, bottom, left.
static func top_face() -> PackedVector2Array:
	var w := float(TILE_SIZE.x)
	var h := float(TILE_SIZE.y)
	return PackedVector2Array([
		Vector2(w / 2.0, INSET),
		Vector2(w - INSET, h / 2.0),
		Vector2(w / 2.0, h - INSET),
		Vector2(INSET, h / 2.0),
	])


## Outline of the whole block (top face plus sides).
static func silhouette() -> PackedVector2Array:
	var top := top_face()
	var down := Vector2(0.0, TILE_DEPTH)
	return PackedVector2Array([top[0], top[1], top[1] + down, top[2] + down, top[3] + down, top[3]])


## Decoration circles for a variant, as [center, radius, ramp index] triples, in tile pixels.
static func decorations(variant: int) -> Array[Array]:
	var cx := TILE_SIZE.x / 2.0
	var cy := TILE_SIZE.y / 2.0
	var list: Array[Array] = []
	match variant:
		Variant.TUFT:
			list.append([Vector2(cx - 9.0, cy + 1.0), 3.5, SHADE_LIGHT])
			list.append([Vector2(cx - 4.0, cy - 2.0), 4.5, SHADE_LIGHT])
			list.append([Vector2(cx + 1.0, cy + 1.0), 3.5, SHADE_LIGHT])
		Variant.PEBBLES:
			list.append([Vector2(cx + 6.0, cy - 1.0), 4.0, SHADE_SHADOW])
			list.append([Vector2(cx - 5.0, cy + 3.0), 2.5, SHADE_SHADOW])
		Variant.FLOWER:
			list.append([Vector2(cx - 2.0, cy), 3.5, SHADE_HIGHLIGHT])
			list.append([Vector2(cx + 9.0, cy - 3.0), 2.5, SHADE_HIGHLIGHT])
	return list


static func _tile_shapes(variant: int) -> Dictionary:
	var top := top_face()
	return {
		"top": top,
		"silhouette": silhouette(),
		# Edges lit by the top-left light: left -> top and top -> right.
		"lit_edges": [[top[3], top[0]], [top[0], top[1]]],
		# Inner edges between the top face and the sides.
		"rim_edges": [[top[3], top[2]], [top[2], top[1]]],
		"decorations": decorations(variant),
	}


## Colour (with alpha) of one sample point. Layers are checked from front to back.
static func _sample(p: Vector2, shapes: Dictionary, ramp: Array) -> Color:
	var half_outline := Palette.OUTLINE_WIDTH / 2.0
	for deco: Array in shapes.decorations:
		var dist: float = p.distance_to(deco[0])
		var radius: float = deco[1]
		if dist <= radius + half_outline:
			if dist >= radius - half_outline:
				return Palette.OUTLINE
			# One highlight dot toward the light.
			var light_spot: Vector2 = deco[0] + Palette.LIGHT_DIR * radius * 0.45
			if p.distance_to(light_spot) < radius * 0.35:
				return ramp[SHADE_HIGHLIGHT]
			return ramp[deco[2]]
	var outline_poly: PackedVector2Array = shapes.silhouette
	if not Geometry2D.is_point_in_polygon(p, outline_poly):
		return Color.TRANSPARENT
	if _distance_to_ring(p, outline_poly) < Palette.OUTLINE_WIDTH:
		return Palette.OUTLINE
	for edge: Array in shapes.rim_edges:
		if _distance_to_segment(p, edge[0], edge[1]) < half_outline:
			return Palette.OUTLINE
	if Geometry2D.is_point_in_polygon(p, shapes.top):
		for edge: Array in shapes.lit_edges:
			if _distance_to_segment(p, edge[0], edge[1]) < Palette.OUTLINE_WIDTH + HIGHLIGHT_WIDTH:
				return ramp[SHADE_LIGHT]
		return ramp[SHADE_BASE]
	return ramp[SHADE_SHADOW]


static func _distance_to_ring(p: Vector2, poly: PackedVector2Array) -> float:
	var best := INF
	for i in poly.size():
		best = minf(best, _distance_to_segment(p, poly[i], poly[(i + 1) % poly.size()]))
	return best


static func _distance_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
