@tool
class_name CreatureView
extends Node2D
## Draws a CreatureDef from its recipe, in code. Starting point for task P2-2:
## extend it, but keep every colour in Palette and every rule in ART.md.

const BASE_RADIUS := 22.0
const POINTS := 48

@export var creature: CreatureDef:
	set(value):
		creature = value
		queue_redraw()
@export var rainbow: bool = false
## Squash-and-stretch wobble speed; 0 turns it off.
@export var wobble_speed: float = 3.0

var _time := randf() * 10.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if creature == null or creature.recipe == null:
		return
	var recipe := creature.recipe
	var r := BASE_RADIUS * recipe.size
	var squash := 1.0 + 0.06 * sin(_time * wobble_speed)
	var scale_v := Vector2(1.0 / squash, squash)
	var ramp := recipe.ramp
	var base := Palette.shade(ramp, 1)
	if rainbow:
		base = Color.from_hsv(fmod(_time * 0.25, 1.0), 0.55, 0.95)

	# Ground shadow.
	draw_set_transform(Vector2(0, r * 0.95), 0.0, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, r * 0.9, Color(Palette.OUTLINE, 0.25))
	draw_set_transform(Vector2.ZERO, 0.0, scale_v)

	var body := _body_points(recipe.body_shape, r)
	_draw_accessories_back(recipe, r)
	draw_colored_polygon(body, base)
	# One shadow and one highlight per shape, light from the top left.
	var shadow := PackedVector2Array()
	for p in body:
		shadow.append(p * 0.92 + Vector2(r * 0.1, r * 0.12))
	draw_colored_polygon(_clip_lower(shadow, r * 0.15), Palette.shade(ramp, 0).lerp(base, 0.35))
	draw_circle(Vector2(-r * 0.35, -r * 0.4), r * 0.22, Palette.shade(ramp, 3))
	var outline := body.duplicate()
	outline.append(body[0])
	draw_polyline(outline, Palette.OUTLINE, Palette.OUTLINE_WIDTH, true)
	_draw_eyes(recipe.eye_count, r)
	_draw_accessories_front(recipe, r)
	draw_set_transform(Vector2.ZERO)


func _body_points(shape: CreatureRecipe.BodyShape, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in POINTS:
		var a := TAU * i / POINTS
		var d := r
		match shape:
			CreatureRecipe.BodyShape.BLOB:
				d = r * (1.0 + 0.05 * sin(a * 3.0 + _time))
			CreatureRecipe.BodyShape.DROP:
				d = r * (1.0 + 0.45 * maxf(0.0, -sin(a)) ** 3)
			CreatureRecipe.BodyShape.ORB:
				d = r
			CreatureRecipe.BodyShape.SPIKY:
				d = r * (1.0 + 0.18 * maxf(0.0, cos(a * 7.0)))
			CreatureRecipe.BodyShape.LONG:
				d = r
		var p := Vector2(cos(a), sin(a)) * d
		if shape == CreatureRecipe.BodyShape.LONG:
			p.x *= 1.45
			p.y *= 0.75
		if shape != CreatureRecipe.BodyShape.ORB:
			p.y = minf(p.y, r * 0.8)  # flat bottom, sits on the tile
		pts.append(p)
	return pts


func _clip_lower(pts: PackedVector2Array, min_y: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(Vector2(p.x, maxf(p.y, min_y)))
	return out


func _draw_eyes(count: int, r: float) -> void:
	var spacing := r * 0.42
	var start := -spacing * (count - 1) / 2.0
	var blink := fmod(_time, 4.0) < 0.12
	for i in count:
		var c := Vector2(start + spacing * i, -r * 0.15)
		if blink:
			draw_line(c - Vector2(r * 0.12, 0), c + Vector2(r * 0.12, 0), Palette.OUTLINE, 2.0)
		else:
			draw_circle(c, r * 0.19, Palette.EYE_WHITE)
			draw_circle(c + Vector2(r * 0.03, r * 0.03), r * 0.1, Palette.EYE_PUPIL)
			draw_circle(c, r * 0.19, Palette.OUTLINE, false, 1.5)


func _draw_accessories_back(recipe: CreatureRecipe, r: float) -> void:
	if &"wings" in recipe.accessories:
		var wing := Palette.shade(recipe.ramp, 3)
		for side in [-1.0, 1.0]:
			var pts := PackedVector2Array([
				Vector2(side * r * 0.6, -r * 0.2),
				Vector2(side * r * 1.5, -r * 0.9),
				Vector2(side * r * 1.3, -r * 0.1),
			])
			draw_colored_polygon(pts, wing)
			pts.append(pts[0])
			draw_polyline(pts, Palette.OUTLINE, Palette.OUTLINE_WIDTH, true)


func _draw_accessories_front(recipe: CreatureRecipe, r: float) -> void:
	var top := Vector2(0, -r * 0.95)
	for acc in recipe.accessories:
		match acc:
			&"leaf":
				_shape(PackedVector2Array([top + Vector2(-r * 0.1, r * 0.1), top + Vector2(r * 0.7, -r * 0.6), top + Vector2(r * 0.35, r * 0.05)]), Palette.shade(&"forest", 3))
			&"horns":
				for side in [-1.0, 1.0]:
					var b := Vector2(side * r * 0.45, -r * 0.8)
					_shape(PackedVector2Array([b, b + Vector2(side * r * 0.25, -r * 0.5), b + Vector2(side * r * 0.25, 0)]), Palette.shade(&"stone", 3))
			&"flame":
				_shape(PackedVector2Array([top + Vector2(-r * 0.3, 0), top + Vector2(0, -r * 0.7), top + Vector2(r * 0.3, 0)]), Palette.shade(&"volcano", 3))
			&"crystal":
				_shape(PackedVector2Array([top + Vector2(-r * 0.18, 0), top + Vector2(0, -r * 0.6), top + Vector2(r * 0.18, 0), top + Vector2(0, r * 0.1)]), Palette.shade(&"lagoon", 3))
			&"mushroom_cap":
				var cap := PackedVector2Array()
				for i in 13:
					var a := PI + PI * i / 12.0
					cap.append(top + Vector2(cos(a) * r * 0.8, sin(a) * r * 0.55 + r * 0.25))
				_shape(cap, Palette.shade(&"bloom", 1))
				draw_circle(top + Vector2(-r * 0.25, -r * 0.05), r * 0.08, Palette.EYE_WHITE)
				draw_circle(top + Vector2(r * 0.2, -r * 0.15), r * 0.06, Palette.EYE_WHITE)


func _shape(pts: PackedVector2Array, color: Color) -> void:
	draw_colored_polygon(pts, color)
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, Palette.OUTLINE, Palette.OUTLINE_WIDTH, true)
