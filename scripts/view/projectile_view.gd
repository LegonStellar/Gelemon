class_name ProjectileView
extends Node2D
## Draws a projectile: a small outlined bolt in the shooter's ramp, pointing along +X.

const LENGTH := 9.0
const RADIUS := 4.0

## Palette ramp of the creature that fired it.
var ramp: StringName = &"forest":
	set(value):
		ramp = value
		queue_redraw()


func _draw() -> void:
	var pts := PackedVector2Array([
		Vector2(LENGTH, 0.0),
		Vector2(0.0, -RADIUS),
		Vector2(-LENGTH * 0.6, 0.0),
		Vector2(0.0, RADIUS),
	])
	draw_colored_polygon(pts, Palette.shade(ramp, 2))
	# Highlight toward the top-left light.
	draw_circle(Vector2(LENGTH * 0.1, -RADIUS * 0.35), RADIUS * 0.35, Palette.shade(ramp, 3))
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, Palette.OUTLINE, Palette.OUTLINE_WIDTH, true)
