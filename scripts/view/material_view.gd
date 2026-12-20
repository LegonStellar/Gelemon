@tool
class_name MaterialView
extends Node2D
## Draws a MaterialDef's icon in code: its IconShape in its Palette ramp, outlined, with
## one shadow and one highlight (light from the top left, ART.md). Centred on the origin.

## Half the icon's height in pixels at scale 1.
const RADIUS := 9.0
## Outlines in icon radii (y grows downward).
const CORAL_POINTS: Array[Vector2] = [
	Vector2(-0.3, 1.0), Vector2(-0.25, 0.3), Vector2(-0.75, -0.1), Vector2(-0.8, -0.85), Vector2(-0.5, -0.85),
	Vector2(-0.45, -0.35), Vector2(-0.15, -0.1), Vector2(-0.12, -0.95), Vector2(0.12, -0.95), Vector2(0.15, -0.1),
	Vector2(0.45, -0.35), Vector2(0.5, -0.85), Vector2(0.8, -0.85), Vector2(0.75, -0.1), Vector2(0.25, 0.3),
	Vector2(0.3, 1.0),
]
const FLAKE_POINTS: Array[Vector2] = [
	Vector2(-0.85, -0.2), Vector2(-0.3, -0.8), Vector2(0.35, -0.6), Vector2(0.9, -0.05), Vector2(0.45, 0.7),
	Vector2(-0.05, 0.4), Vector2(-0.5, 0.8),
]
const FANG_POINTS: Array[Vector2] = [
	Vector2(-0.6, -0.95), Vector2(0.6, -0.95), Vector2(0.5, -0.3), Vector2(0.25, 0.35), Vector2(-0.05, 1.0),
	Vector2(-0.2, 0.4), Vector2(-0.45, -0.3),
]
## The rift drop (P4-11): a tall six-sided crystal, pointed at both ends.
const PRISM_POINTS: Array[Vector2] = [
	Vector2(0.0, -1.0), Vector2(0.55, -0.55), Vector2(0.55, 0.55), Vector2(0.0, 1.0),
	Vector2(-0.55, 0.55), Vector2(-0.55, -0.55),
]
## Rainbow bands across a PRISM, as a share of the icon radius from the centre line.
const PRISM_BAND_WIDTH := 0.22

@export var material_def: MaterialDef:
	set(value):
		material_def = value
		queue_redraw()


## Outline of an icon shape, centred on the origin, `r` = half its height.
static func shape_points(shape: MaterialDef.IconShape, r: float) -> PackedVector2Array:
	match shape:
		MaterialDef.IconShape.LEAF:
			var leaf := PackedVector2Array()
			for i in 16:
				var t := TAU * i / 16.0
				leaf.append(Vector2(sin(t) * r * 0.55, -cos(t) * r).rotated(PI / 6.0))
			# Pointed tips at top and bottom.
			leaf[0] = Vector2(0.0, -r * 1.1).rotated(PI / 6.0)
			leaf[8] = Vector2(0.0, r * 1.1).rotated(PI / 6.0)
			return leaf
		MaterialDef.IconShape.DROP:
			var drop := PackedVector2Array([Vector2(0.0, -r)])
			for i in 13:
				var a := -PI * 0.15 + PI * 1.3 * i / 12.0
				drop.append(Vector2(cos(a), sin(a)) * r * 0.65 + Vector2(0.0, r * 0.3))
			return drop
		MaterialDef.IconShape.GEM:
			return PackedVector2Array([Vector2(-r * 0.8, -r * 0.35), Vector2(-r * 0.4, -r * 0.8),
					Vector2(r * 0.4, -r * 0.8), Vector2(r * 0.8, -r * 0.35), Vector2(0.0, r)])
		MaterialDef.IconShape.SHARD:
			return PackedVector2Array([Vector2(r * 0.15, -r), Vector2(r * 0.55, -r * 0.1),
					Vector2(0.0, r), Vector2(-r * 0.55, r * 0.2)])
		MaterialDef.IconShape.ORE:
			return PackedVector2Array([Vector2(-r * 0.9, r * 0.2), Vector2(-r * 0.5, -r * 0.6),
					Vector2(r * 0.2, -r * 0.8), Vector2(r * 0.9, -r * 0.2), Vector2(r * 0.7, r * 0.6),
					Vector2(-r * 0.3, r * 0.75)])
		MaterialDef.IconShape.FEATHER:
			var feather := PackedVector2Array()
			for i in 16:
				var t := TAU * i / 16.0
				feather.append(Vector2(sin(t) * r * 0.4, -cos(t) * r).rotated(-PI / 5.0))
			feather[0] = Vector2(0.0, -r * 1.05).rotated(-PI / 5.0)
			return feather
		MaterialDef.IconShape.HEART:
			var heart := PackedVector2Array()
			for i in 24:
				var t := TAU * i / 24.0
				heart.append(Vector2(16.0 * sin(t) ** 3,
						-(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))) * r / 16.5 + Vector2(0.0, -r * 0.05))
			return heart
		MaterialDef.IconShape.PEARL:
			return _ellipse(r * 0.88, r * 0.88, 20)
		MaterialDef.IconShape.PEBBLE:
			var pebble := PackedVector2Array()
			for i in 20:
				var t := TAU * i / 20.0
				var d := r * (0.95 + 0.07 * sin(t * 3.0))
				pebble.append(Vector2(cos(t) * d, sin(t) * d * 0.78).rotated(-0.3))
			return pebble
		MaterialDef.IconShape.CORAL:
			return _units(CORAL_POINTS, r)
		MaterialDef.IconShape.SHELL:
			return _ellipse(r * 0.75, r * 0.98, 20)
		MaterialDef.IconShape.CORE:
			var core := PackedVector2Array()
			for i in 16:
				var t := TAU * i / 16.0
				core.append(Vector2(cos(t), sin(t)) * r * (1.0 if i % 2 == 0 else 0.78))
			return core
		MaterialDef.IconShape.FLAKE:
			return _units(FLAKE_POINTS, r)
		MaterialDef.IconShape.FANG:
			return _units(FANG_POINTS, r)
		MaterialDef.IconShape.SNOWFLAKE:
			var flake := PackedVector2Array()
			for i in 12:
				var t := TAU * i / 12.0 - PI / 2.0
				flake.append(Vector2(cos(t), sin(t)) * r * (0.95 if i % 2 == 0 else 0.38))
			return flake
		MaterialDef.IconShape.RIBBON:
			var top := PackedVector2Array()
			var bottom := PackedVector2Array()
			for i in 9:
				var t := i / 8.0
				var c := Vector2(lerpf(-0.95, 0.95, t), 0.4 * sin(t * TAU)) * r
				top.append(c + Vector2(0.0, -r * 0.32))
				bottom.append(c + Vector2(0.0, r * 0.32))
			bottom.reverse()
			top.append_array(bottom)
			return top
		MaterialDef.IconShape.PRISM:
			return _units(PRISM_POINTS, r)
	return PackedVector2Array()


static func _ellipse(rx: float, ry: float, steps: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in steps:
		var t := TAU * i / steps
		pts.append(Vector2(cos(t) * rx, sin(t) * ry))
	return pts


## A fixed outline given in icon radii.
static func _units(unit_points: Array[Vector2], r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for p in unit_points:
		pts.append(p * r)
	return pts


func _draw() -> void:
	if material_def == null:
		return
	var ramp := material_def.ramp
	var body := shape_points(material_def.icon_shape, RADIUS)
	if body.size() < 3:
		return
	draw_colored_polygon(body, Palette.shade(ramp, 0).lerp(Palette.shade(ramp, 1), 0.35))
	# Lit part: the body cut by a copy shifted toward the light (as CreatureView does).
	var inner := PackedVector2Array()
	for p in body:
		inner.append(p * 0.85 + Palette.LIGHT_DIR * RADIUS * 0.2)
	for piece in Geometry2D.intersect_polygons(body, inner):
		draw_colored_polygon(piece, Palette.shade(ramp, 2))
	draw_circle(Palette.LIGHT_DIR * RADIUS * 0.4, RADIUS * 0.16, Palette.shade(ramp, 3))
	_draw_details(material_def.icon_shape, ramp)
	var closed := body.duplicate()
	closed.append(body[0])
	draw_polyline(closed, Palette.OUTLINE, Palette.OUTLINE_WIDTH, true)


## Extra marks that make a shape read: a seam on a shell, the glow in a core, a vein on a leaf.
func _draw_details(shape: MaterialDef.IconShape, ramp: StringName) -> void:
	var dark := Palette.shade(ramp, 0)
	var r := RADIUS
	match shape:
		MaterialDef.IconShape.LEAF, MaterialDef.IconShape.FEATHER:
			var axis := Vector2(0.0, 1.0).rotated(PI / 6.0 if shape == MaterialDef.IconShape.LEAF else -PI / 5.0)
			draw_line(-axis * r * 0.8, axis * r * 0.8, dark, 1.0)
		MaterialDef.IconShape.SHELL:
			draw_line(Vector2(0.0, -r * 0.9), Vector2(0.0, r * 0.9), dark, 1.5)
			draw_arc(Vector2.ZERO, r * 0.5, -PI * 0.35, PI * 0.35, 6, dark, 1.0)
			draw_arc(Vector2.ZERO, r * 0.5, PI * 0.65, PI * 1.35, 6, dark, 1.0)
		MaterialDef.IconShape.CORE:
			draw_circle(Vector2.ZERO, r * 0.42, Palette.shade(ramp, 3))
			draw_circle(Vector2.ZERO, r * 0.42, dark, false, 1.0)
		MaterialDef.IconShape.GEM, MaterialDef.IconShape.SHARD:
			draw_line(Vector2(0.0, -r * 0.2), Vector2(0.0, r * 0.7), dark, 1.0)
		MaterialDef.IconShape.PEARL:
			draw_circle(Vector2(-r * 0.3, -r * 0.3), r * 0.2, Palette.EYE_WHITE)
		MaterialDef.IconShape.PRISM:
			# Rainbow bands slanting across the crystal, clipped to its outline, then the edges.
			var body := shape_points(shape, r)
			var bands: Array = Palette.PRISM_BANDS
			for i in bands.size():
				var y0 := (i - bands.size() / 2.0) * PRISM_BAND_WIDTH * r
				var y1 := y0 + PRISM_BAND_WIDTH * r
				var band := PackedVector2Array([Vector2(-r, y0 + r * 0.3), Vector2(r, y0 - r * 0.3),
						Vector2(r, y1 - r * 0.3), Vector2(-r, y1 + r * 0.3)])
				for piece in Geometry2D.intersect_polygons(body, band):
					draw_colored_polygon(piece, (bands[i] as Color).lerp(Palette.shade(ramp, 3), 0.25))
			draw_line(Vector2(0.0, -r), Vector2(0.0, r), dark, 1.0)
			draw_line(Vector2(-r * 0.55, -r * 0.55), Vector2(r * 0.55, -r * 0.55), dark, 1.0)
