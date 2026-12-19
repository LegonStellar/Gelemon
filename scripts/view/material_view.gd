@tool
class_name MaterialView
extends Node2D
## Draws a MaterialDef's icon in code: its IconShape in its Palette ramp, outlined, with
## one shadow and one highlight (light from the top left, ART.md). Centred on the origin.

## Half the icon's height in pixels at scale 1.
const RADIUS := 9.0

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
	return PackedVector2Array()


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
	var closed := body.duplicate()
	closed.append(body[0])
	draw_polyline(closed, Palette.OUTLINE, Palette.OUTLINE_WIDTH, true)
