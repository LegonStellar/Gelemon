@tool
class_name CreatureView
extends Node2D
## Draws a CreatureDef from its recipe, in code. Every colour comes from Palette (ART.md).
## Rainbow and the hit flash are one shared shader. Call play_hit() and play_defeat().

## Emitted when the defeat pop has finished; the view is then invisible.
signal defeat_finished

const RAINBOW_SHADER := preload("res://scripts/view/rainbow.gdshader")
const HIT_FLASH_TIME := 0.12
## ART.md: nothing flashes more than 3 times per second.
const HIT_FLASH_COOLDOWN := 0.34
const HIT_SQUASH := 0.18
const DEFEAT_GROW := 1.25
const DEFEAT_GROW_TIME := 0.1
const DEFEAT_SHRINK_TIME := 0.2

const BASE_RADIUS := 22.0
const POINTS := 48
## Worst-case extent of everything _draw() can put on screen, in units of the body radius
## (BASE_RADIUS * recipe.size): wings and the LONG body reach 1.5 sideways (x 1 / 0.94 wobble
## squash = 1.6), the tallest accessory (flame) and the DROP tip reach 1.65 up (x 1.24 wobble
## and hit squash = 2.05), and the ground shadow reaches 1.22 down.
const EXTENT_HALF_WIDTH := 1.6
const EXTENT_UP := 2.05
const EXTENT_DOWN := 1.25
## The ground shadow: an ellipse centred SHADOW_OFFSET body radii below the position, SHADOW_RADIUS
## radii wide, squashed vertically to SHADOW_SQUASH.
const SHADOW_OFFSET := 0.95
const SHADOW_RADIUS := 0.9
const SHADOW_SQUASH := 0.3
## Corners used to approximate the shadow ellipse in shadow_outline().
const SHADOW_POINTS := 24
## Name of the node anchor_on_ground() puts between a creature node and its view.
const FOOTING_NAME := &"Footing"

@export var creature: CreatureDef:
	set(value):
		creature = value
		queue_redraw()
@export var rainbow: bool = false:
	set(value):
		rainbow = value
		_apply_material()
## Squash-and-stretch wobble speed; 0 turns it off.
@export var wobble_speed: float = 3.0

var _time := randf() * 10.0
var _material: ShaderMaterial
var _flash_tween: Tween
var _pop_tween: Tween
var _hit_squash: float = 0.0
var _last_flash_msec: int = -100000
var _defeated: bool = false
var _rest_scale: Vector2 = Vector2.ONE


func _ready() -> void:
	_ensure_material()


## Body radius in pixels (BASE_RADIUS * recipe.size; 1 when the recipe is missing).
static func body_radius(def: CreatureDef) -> float:
	return BASE_RADIUS * (def.recipe.size if def != null and def.recipe != null else 1.0)


## Centre of the ground shadow, relative to the body centre (the creature node's position).
static func shadow_center(def: CreatureDef) -> Vector2:
	return Vector2(0.0, body_radius(def) * SHADOW_OFFSET)


## Lowest point of the ground shadow, relative to the body centre: where the creature touches
## the ground. Creatures and tall props y-sort by this point (anchor_on_ground).
static func ground_offset(def: CreatureDef) -> Vector2:
	var r := body_radius(def)
	return Vector2(0.0, r * (SHADOW_OFFSET + SHADOW_RADIUS * SHADOW_SQUASH))


## Outline of the ground shadow relative to the body centre (the ellipse _draw() fills, as a
## polygon). The board clamp and the spawner keep it on the tiles.
static func shadow_outline(def: CreatureDef) -> PackedVector2Array:
	var r := body_radius(def)
	var centre := shadow_center(def)
	var out := PackedVector2Array()
	for i in SHADOW_POINTS:
		var a: float = TAU * i / SHADOW_POINTS
		out.append(centre + Vector2(cos(a) * r * SHADOW_RADIUS, sin(a) * r * SHADOW_RADIUS * SHADOW_SQUASH))
	return out


## Makes `holder` (an arena creature node whose position is the body centre) y-sort by its
## ground point instead of its position: `view` goes under a "Footing" child placed at
## ground_offset(), and the view is moved back up by the same amount, so it still draws around
## the holder's position. `holder` becomes y-sorted, so the Footing sorts against the other
## y-sorted arena nodes (other creatures, tall props). Call again after changing view.creature.
## Returns the Footing (the node whose global y is the sort key).
static func anchor_on_ground(holder: Node2D, view: CreatureView) -> Node2D:
	holder.y_sort_enabled = true
	var footing := holder.get_node_or_null(NodePath(String(FOOTING_NAME))) as Node2D
	if footing == null:
		footing = Node2D.new()
		footing.name = FOOTING_NAME
		holder.add_child(footing)
	if view.get_parent() != footing:
		if view.get_parent() != null:
			view.get_parent().remove_child(view)
		footing.add_child(view)
	var ground := ground_offset(view.creature)
	footing.position = ground
	view.position = -ground
	return footing


## White flash and a quick squash. Ignored when called again within HIT_FLASH_COOLDOWN.
func play_hit() -> void:
	if _defeated or not is_inside_tree():
		return
	var now := Time.get_ticks_msec()
	if now - _last_flash_msec < int(HIT_FLASH_COOLDOWN * 1000.0):
		return
	_last_flash_msec = now
	if _flash_tween != null:
		_flash_tween.kill()
	_set_flash(1.0)
	_flash_tween = create_tween()
	_flash_tween.set_parallel(true)
	_flash_tween.tween_method(_set_flash, 1.0, 0.0, HIT_FLASH_TIME)
	_flash_tween.tween_property(self, "_hit_squash", 0.0, HIT_FLASH_TIME * 2.0).from(HIT_SQUASH)


## Pop and vanish. Emits defeat_finished at the end; the caller frees or reuses the view.
func play_defeat() -> void:
	if _defeated:
		return
	if not is_inside_tree():
		# No tree, no tweens: finish at once so callers are never left waiting.
		_defeated = true
		visible = false
		defeat_finished.emit()
		return
	_defeated = true
	_hit_squash = 0.0
	if _flash_tween != null:
		_flash_tween.kill()
	_set_flash(1.0)
	var rest := scale
	_rest_scale = rest
	_pop_tween = create_tween()
	_pop_tween.tween_property(self, "scale", rest * DEFEAT_GROW, DEFEAT_GROW_TIME)
	_pop_tween.set_parallel(true)
	_pop_tween.tween_property(self, "scale", Vector2.ZERO, DEFEAT_SHRINK_TIME).set_delay(DEFEAT_GROW_TIME)
	_pop_tween.tween_property(self, "modulate:a", 0.0, DEFEAT_SHRINK_TIME).set_delay(DEFEAT_GROW_TIME)
	_pop_tween.chain().tween_callback(_on_defeat_done.bind(rest))


## Bring a defeated view back (for pooling).
func reset() -> void:
	if _pop_tween != null:
		_pop_tween.kill()
	if _flash_tween != null:
		_flash_tween.kill()
	if _defeated:
		scale = _rest_scale
	_defeated = false
	_hit_squash = 0.0
	visible = true
	modulate = Color.WHITE
	_set_flash(0.0)
	queue_redraw()


func is_defeated() -> bool:
	return _defeated


func _on_defeat_done(rest: Vector2) -> void:
	visible = false
	scale = rest
	defeat_finished.emit()


func _set_flash(amount: float) -> void:
	_ensure_material()
	_material.set_shader_parameter("flash", amount)


func _apply_material() -> void:
	_ensure_material()
	_material.set_shader_parameter("rainbow_on", rainbow)


func _ensure_material() -> void:
	if _material != null:
		return
	_material = ShaderMaterial.new()
	_material.shader = RAINBOW_SHADER
	material = _material
	_material.set_shader_parameter("rainbow_on", rainbow)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if creature == null or creature.recipe == null:
		return
	var recipe := creature.recipe
	var r := BASE_RADIUS * recipe.size
	var squash := 1.0 + 0.06 * sin(_time * wobble_speed) + _hit_squash
	var scale_v := Vector2(1.0 / squash, squash)
	var ramp := recipe.ramp
	var base := Palette.shade(ramp, 1)

	# Ground shadow.
	draw_set_transform(Vector2(0, r * SHADOW_OFFSET), 0.0, Vector2(1.0, SHADOW_SQUASH))
	draw_circle(Vector2.ZERO, r * SHADOW_RADIUS, Color(Palette.OUTLINE, 0.25))
	draw_set_transform(Vector2.ZERO, 0.0, scale_v)

	var body := _body_points(recipe.body_shape, r)
	_draw_accessories_back(recipe, r)
	# One shadow and one highlight per shape, light from the top left.
	# Whole body in the shadow colour, then the lit part on top. Intersection does not
	# depend on polygon winding, unlike drawing a clipped crescent.
	draw_colored_polygon(body, Palette.shade(ramp, 0).lerp(base, 0.35))
	for piece in lit_pieces(body, r):
		draw_colored_polygon(piece, base)
	draw_circle(Palette.LIGHT_DIR * r * 0.5, r * 0.2, Palette.shade(ramp, 3))
	draw_circle(Palette.LIGHT_DIR * r * 0.5 + Vector2(r * 0.22, r * 0.14), r * 0.08, Palette.shade(ramp, 3))
	var outline := body.duplicate()
	outline.append(body[0])
	draw_polyline(outline, Palette.OUTLINE, Palette.OUTLINE_WIDTH, true)
	_draw_eyes(recipe.eye_count, r)
	_draw_accessories_front(recipe, r)
	draw_set_transform(Vector2.ZERO)


## The part of the body that faces the light: the body cut by a copy shifted toward the light.
## Everything else is shadow. Public so tests can check each shape has both.
func lit_pieces(body: PackedVector2Array, r: float) -> Array[PackedVector2Array]:
	var inner := PackedVector2Array()
	for p in body:
		inner.append(p * 0.9 + Palette.LIGHT_DIR * r * 0.2)
	var out: Array[PackedVector2Array] = []
	for piece in Geometry2D.intersect_polygons(body, inner):
		out.append(piece)
	return out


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
