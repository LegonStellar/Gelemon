@tool
class_name CreatureView
extends Node2D
## Draws a CreatureDef from its recipe, in code. Every colour comes from Palette (ART.md).
## Rainbow and the hit flash are one shared shader. Call play_hit() and play_defeat().
##
## Baked drawing (P5-8): drawing the shapes every frame is slow, so by default the view shows
## frames of its creature drawn once into shared textures (CreatureBakeCache): the ground shadow,
## then the body (eyes open or blinking, and the ripple step of a BLOB body) squashed by the
## wobble and hit squash. Rainbow and the hit flash then use the premultiplied shader, shared by
## every view that is not flashing. While the frames are not ready yet, when the view is shown
## bigger than DrawingBake.MAX_DENSITY, while faded (the defeat pop), or with `live` on, it draws
## its shapes itself as before.

## Parts of the drawing, for the frames the cache draws.
enum Part { ALL, SHADOW, BODY }

## Emitted when the defeat pop has finished; the view is then invisible.
signal defeat_finished

const RAINBOW_SHADER := preload("res://scripts/view/rainbow.gdshader")
const BAKED_SHADER := preload("res://scripts/view/rainbow_premul.gdshader")
## Time between two blinks, and how long the eyes stay shut, in seconds.
const BLINK_PERIOD := 4.0
const BLINK_TIME := 0.12
## Baked frames are drawn at up to this many times the density they are shown at, so the
## wobble's squash shrinks them instead of blowing them up and stays as sharp as live drawing.
const BAKE_SUPERSAMPLE := 2.0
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
## (BASE_RADIUS * recipe.size): wings, the RAY body and the LONG body reach 1.5 sideways (x 1 / 0.94
## wobble squash = 1.6), the tallest parts (flame, antennae, ears, the DROP tip) reach 1.65 up
## (x 1.24 wobble and hit squash = 2.05), and the ground shadow reaches 1.22 down. New parts
## must stay inside this box: measure() reports what a recipe really draws, and a test checks it.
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
## Animation time used by measure() and hold_pose() (not blinking).
const PROBE_TIME := 1.0
## Squash-and-stretch wobble: height change as a share of the body, and default speed.
const WOBBLE_AMOUNT := 0.06
const WOBBLE_SPEED := 3.0

## Fixed outlines in body radii (x, y; y grows downward, the flat bottom is at 0.8).
## QUAD: the legs, left side up to the top; the arched back is added in _body_points().
const QUAD_POINTS: Array[Vector2] = [
	Vector2(1.2, -0.05), Vector2(1.15, 0.8), Vector2(0.75, 0.8), Vector2(0.7, 0.4), Vector2(0.5, 0.4),
	Vector2(0.45, 0.8), Vector2(0.15, 0.8), Vector2(0.1, 0.4), Vector2(-0.1, 0.4), Vector2(-0.15, 0.8),
	Vector2(-0.5, 0.8), Vector2(-0.55, 0.4), Vector2(-0.75, 0.4), Vector2(-0.8, 0.8), Vector2(-1.15, 0.8),
	Vector2(-1.2, -0.05),
]
const RAY_POINTS: Array[Vector2] = [
	Vector2(-1.5, 0.05), Vector2(-0.8, -0.4), Vector2(0.0, -0.6), Vector2(0.8, -0.4), Vector2(1.5, 0.05),
	Vector2(0.9, 0.3), Vector2(0.2, 0.45), Vector2(0.06, 0.8), Vector2(-0.06, 0.8), Vector2(-0.2, 0.45),
	Vector2(-0.9, 0.3),
]
const TOWER_POINTS: Array[Vector2] = [
	Vector2(0.0, -0.95), Vector2(0.2, -0.9), Vector2(0.35, -0.65), Vector2(0.5, -0.3), Vector2(0.65, 0.1),
	Vector2(0.78, 0.5), Vector2(0.85, 0.8), Vector2(-0.85, 0.8), Vector2(-0.78, 0.5), Vector2(-0.65, 0.1),
	Vector2(-0.5, -0.3), Vector2(-0.35, -0.65), Vector2(-0.2, -0.9),
]
const TAIL_POINTS: Array[Vector2] = [
	Vector2(0.1, 0.2), Vector2(-0.2, 0.15), Vector2(-0.38, -0.2), Vector2(-0.35, -0.5), Vector2(-0.18, -0.2),
	Vector2(0.05, -0.1),
]
const SERPENT_STEPS := 14
## Direction (radians) of the BIRD tail point.
const BIRD_TAIL_ANGLE := 2.7
## Marking layout, as fractions of the body's bounding box: spots are x, y, radius (in body radii).
const SPOTS := [
	Vector3(0.2, 0.35, 0.13), Vector3(0.78, 0.3, 0.13), Vector3(0.5, 0.12, 0.1),
	Vector3(0.3, 0.75, 0.12), Vector3(0.7, 0.72, 0.12), Vector3(0.1, 0.6, 0.09),
]
const STRIPE_XS := [0.15, 0.33, 0.67, 0.85]
const SPINE_XS := [0.2, 0.35, 0.5, 0.65, 0.8]

@export var creature: CreatureDef:
	set(value):
		creature = value
		queue_redraw()
@export var rainbow: bool = false:
	set(value):
		rainbow = value
		_apply_material()
## Squash-and-stretch wobble speed; 0 turns it off.
@export var wobble_speed: float = WOBBLE_SPEED
## Always draw the shapes every frame instead of the shared baked frames (the cache's own
## drawings, and single big views such as the start screen's hero).
@export var live: bool = false

static var _baked_plain: ShaderMaterial
static var _baked_rainbow: ShaderMaterial

var _time := randf() * 10.0
var _material: ShaderMaterial
var _flash_tween: Tween
var _pop_tween: Tween
var _hit_squash: float = 0.0
var _last_flash_msec: int = -100000
var _defeated: bool = false
var _rest_scale: Vector2 = Vector2.ONE
## hold_pose(): no animation, the view is drawn once in its rest pose.
var _held: bool = false
## Which part _paint() draws (Part), and a forced blink: -1 follows the time, 0 open, 1 shut.
var _part: Part = Part.ALL
var _blink_override: int = -1
## The baked frames drawn last frame (null while drawing live), and the flash amount.
var _baked: CreatureBakeCache.Frames
var _flash: float = 0.0
## Own premultiplied material, used only while flashing in baked mode.
var _baked_flash_material: ShaderMaterial
## measure() mode: the draw helpers only grow _bounds_min/_bounds_max instead of drawing.
var _probing: bool = false
var _bounds_min: Vector2 = Vector2(INF, INF)
var _bounds_max: Vector2 = Vector2(-INF, -INF)


func _ready() -> void:
	_ensure_material()
	if _held:
		set_process(false)


## Holds one part of the drawing still, for a frame of the bake cache: no wobble, ripple time
## `time`, eyes shut if `blink`.
func hold_part(part: Part, time: float, blink: bool) -> void:
	hold_pose()
	_part = part
	_time = time
	_blink_override = 1 if blink else 0


## True while the view shows baked frames (not drawing its shapes itself).
func is_baked() -> bool:
	return _baked != null


## True while the eyes are shut.
func is_blinking() -> bool:
	if _blink_override >= 0:
		return _blink_override == 1
	return fmod(_time, BLINK_PERIOD) < BLINK_TIME


## True when neither the view nor any parent is faded (modulate alpha below 1).
func is_opaque() -> bool:
	var item: CanvasItem = self
	while item != null:
		if item.modulate.a < 1.0 or (item == self and self_modulate.a < 1.0):
			return false
		item = item.get_parent() as CanvasItem
	return true


## Screen pixels per body unit of this view at rest (the defeat pop's scale left out): the
## density its baked frames need.
func pixel_density() -> float:
	if not is_inside_tree():
		return 1.0
	var s := get_global_transform_with_canvas().get_scale()
	var own := absf(scale.x)
	var rest := absf(_rest_scale.x) if _defeated else own
	var d := maxf(absf(s.x), absf(s.y)) * (rest / own if own > 0.0 else 1.0)
	return d * DrawingBake.screen_density(self)


## Stops the animation and holds the rest pose (no wobble, eyes open), so the view is only drawn
## when it changes. For drawings that are drawn once into a texture (DrawingBake).
func hold_pose() -> void:
	_held = true
	_time = PROBE_TIME
	wobble_speed = 0.0
	set_process(false)
	queue_redraw()


## Body radius in pixels (BASE_RADIUS * recipe.size; 1 when the recipe is missing).
static func body_radius(def: CreatureDef) -> float:
	return BASE_RADIUS * (def.recipe.size if def != null and def.recipe != null else 1.0)


## Bounding box of everything the recipe draws (no ground shadow), in units of the body radius,
## relative to the body centre, at rest (no wobble or hit squash). Tests check it against EXTENT_*.
static func measure(def: CreatureDef) -> Rect2:
	var view := CreatureView.new()
	view.creature = def
	view._probing = true
	view._time = PROBE_TIME
	view._paint()
	var r := body_radius(def)
	var box := Rect2(view._bounds_min / r, (view._bounds_max - view._bounds_min) / r)
	view.free()
	return box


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
	_flash = amount
	_material.set_shader_parameter("flash", amount)
	_update_material()


func _apply_material() -> void:
	_ensure_material()
	_material.set_shader_parameter("rainbow_on", rainbow)
	_update_material()


## Live drawing uses the view's own material; baked frames use a shared premultiplied one, or
## the view's own premultiplied copy while it flashes.
func _update_material() -> void:
	if _material == null:
		return
	if _baked == null:
		material = _material
	elif _flash > 0.0:
		if _baked_flash_material == null:
			_baked_flash_material = ShaderMaterial.new()
			_baked_flash_material.shader = BAKED_SHADER
		_baked_flash_material.set_shader_parameter("rainbow_on", rainbow)
		_baked_flash_material.set_shader_parameter("flash", _flash)
		material = _baked_flash_material
	else:
		material = baked_material(rainbow)


## The premultiplied material every baked view that is not flashing shares (one for rainbow).
static func baked_material(rainbow_look: bool) -> ShaderMaterial:
	if _baked_plain == null:
		_baked_plain = ShaderMaterial.new()
		_baked_plain.shader = BAKED_SHADER
		_baked_plain.set_shader_parameter("rainbow_on", false)
		_baked_rainbow = ShaderMaterial.new()
		_baked_rainbow.shader = BAKED_SHADER
		_baked_rainbow.set_shader_parameter("rainbow_on", true)
	return _baked_rainbow if rainbow_look else _baked_plain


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
	var frames: CreatureBakeCache.Frames = null
	# A faded view (the defeat pop, a drag preview) shows every shape see-through on its own,
	# which a baked frame cannot do, so it draws live while faded.
	if not live and not _probing and not _defeated and creature != null and is_opaque():
		var need := pixel_density()
		var cache := CreatureBakeCache.shared()
		if cache != null and need <= DrawingBake.MAX_DENSITY:
			frames = cache.frames(creature, minf(need * BAKE_SUPERSAMPLE, DrawingBake.MAX_DENSITY))
	_show_frames(frames)
	if frames != null:
		_draw_baked(frames)
	else:
		_paint()


## Switches to `frames` (null: live drawing), holding them in the cache so their page stays
## while this view shows them, even when it is paused and no longer drawn.
func _show_frames(frames: CreatureBakeCache.Frames) -> void:
	if frames == _baked:
		return
	var was_baked := _baked != null
	CreatureBakeCache.release(_baked)
	CreatureBakeCache.hold(frames)
	_baked = frames
	if was_baked != (frames != null):
		_update_material()


func _notification(what: int) -> void:
	# Out of the tree the view is not drawn: let the cache free its frames' page if it must.
	if what == NOTIFICATION_EXIT_TREE or what == NOTIFICATION_PREDELETE:
		_show_frames(null)


## Draws the baked frames: the shadow as it is, the body squashed by the wobble and hit squash.
func _draw_baked(frames: CreatureBakeCache.Frames) -> void:
	var squash := 1.0 + WOBBLE_AMOUNT * sin(_time * wobble_speed) + _hit_squash
	draw_texture_rect_region(frames.textures[0], frames.rect, frames.sources[0])
	var phase := 0
	if frames.phases > 1:
		phase = roundi(fposmod(_time, TAU) / TAU * frames.phases) % frames.phases
	var i := frames.body_index(phase, is_blinking())
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0 / squash, squash))
	draw_texture_rect_region(frames.textures[i], frames.rect, frames.sources[i])
	draw_set_transform(Vector2.ZERO)


## Draws the whole creature (or, when _probing, only collects its bounds).
func _paint() -> void:
	if creature == null or creature.recipe == null:
		return
	var recipe := creature.recipe
	var r := BASE_RADIUS * recipe.size
	var squash := 1.0 + WOBBLE_AMOUNT * sin(_time * wobble_speed) + _hit_squash
	var scale_v := Vector2(1.0 / squash, squash)
	var ramp := recipe.ramp
	var base := Palette.shade(ramp, 1)

	# Ground shadow.
	if not _probing and _part != Part.BODY:
		draw_set_transform(Vector2(0, r * SHADOW_OFFSET), 0.0, Vector2(1.0, SHADOW_SQUASH))
		draw_circle(Vector2.ZERO, r * SHADOW_RADIUS, Color(Palette.OUTLINE, 0.25))
	if _part == Part.SHADOW:
		draw_set_transform(Vector2.ZERO)
		return
	if not _probing:
		draw_set_transform(Vector2.ZERO, 0.0, scale_v)

	var body := _body_points(recipe.body_shape, r)
	_draw_accessories_back(recipe, r, body)
	# One shadow and one highlight per shape, light from the top left.
	# Whole body in the shadow colour, then the lit part on top. Intersection does not
	# depend on polygon winding, unlike drawing a clipped crescent.
	_fill(body, Palette.shade(ramp, 0).lerp(base, 0.35))
	for piece in lit_pieces(body, r):
		_fill(piece, base)
	_disc(Palette.LIGHT_DIR * r * 0.5, r * 0.2, Palette.shade(ramp, 3))
	_disc(Palette.LIGHT_DIR * r * 0.5 + Vector2(r * 0.22, r * 0.14), r * 0.08, Palette.shade(ramp, 3))
	_draw_marking(recipe, body, r)
	var outline := body.duplicate()
	outline.append(body[0])
	_lines(outline, Palette.OUTLINE, Palette.OUTLINE_WIDTH)
	_draw_face(recipe, r)
	_draw_accessories_front(recipe, r, body)
	if not _probing:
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


# --- Draw helpers: every drawing call goes through these so measure() can probe them. ---

func _grow(p: Vector2) -> void:
	_bounds_min = _bounds_min.min(p)
	_bounds_max = _bounds_max.max(p)


func _grow_all(pts: PackedVector2Array) -> void:
	for p in pts:
		_grow(p)


func _fill(pts: PackedVector2Array, color: Color) -> void:
	if _probing:
		_grow_all(pts)
	else:
		draw_colored_polygon(pts, color)


func _lines(pts: PackedVector2Array, color: Color, width: float) -> void:
	if _probing:
		_grow_all(pts)
	else:
		draw_polyline(pts, color, width, true)


func _line(a: Vector2, b: Vector2, color: Color, width: float) -> void:
	_lines(PackedVector2Array([a, b]), color, width)


func _disc(c: Vector2, radius: float, color: Color) -> void:
	if _probing:
		_grow(c - Vector2(radius, radius))
		_grow(c + Vector2(radius, radius))
	else:
		draw_circle(c, radius, color)


func _ring(c: Vector2, radius: float, color: Color, width: float) -> void:
	if not _probing:
		draw_circle(c, radius, color, false, width)


## Filled polygon with the outline round it.
func _shape(pts: PackedVector2Array, color: Color, width: float = Palette.OUTLINE_WIDTH) -> void:
	_fill(pts, color)
	var closed := pts.duplicate()
	closed.append(pts[0])
	_lines(closed, Palette.OUTLINE, width)


## Points of an ellipse (or an arc of it, angles in radians) around `c`.
static func _arc(c: Vector2, rx: float, ry: float, from: float, to: float, steps: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in steps + 1:
		var a := lerpf(from, to, float(i) / steps)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


# --- Bodies ---

func _body_points(shape: CreatureRecipe.BodyShape, r: float) -> PackedVector2Array:
	match shape:
		CreatureRecipe.BodyShape.SERPENT:
			return _serpent_points(r)
		CreatureRecipe.BodyShape.QUAD:
			var arch := _arc(Vector2(0.0, -0.05), 1.2, 0.75, PI, TAU, 12)
			return _scaled(PackedVector2Array(QUAD_POINTS) + arch.slice(1, arch.size() - 1), r)
		CreatureRecipe.BodyShape.RAY:
			return _scaled(PackedVector2Array(RAY_POINTS), r)
		CreatureRecipe.BodyShape.TOWER:
			return _scaled(PackedVector2Array(TOWER_POINTS), r)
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
			CreatureRecipe.BodyShape.BIRD:
				# Round, with a pointed tail low on the left.
				d = r * (0.95 + 0.4 * maxf(0.0, cos(a - BIRD_TAIL_ANGLE)) ** 8)
		var p := Vector2(cos(a), sin(a)) * d
		if shape == CreatureRecipe.BodyShape.LONG:
			p.x *= 1.45
			p.y *= 0.75
		if shape != CreatureRecipe.BodyShape.ORB:
			p.y = minf(p.y, r * 0.8)  # flat bottom, sits on the tile
		pts.append(p)
	return pts


## A fixed outline given in body radii.
static func _scaled(unit_points: PackedVector2Array, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for p in unit_points:
		pts.append(p * r)
	return pts


## A worm that rises into a head on the right: a ribbon along an S curve, thicker toward the head.
func _serpent_points(r: float) -> PackedVector2Array:
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	for i in SERPENT_STEPS + 1:
		var t := float(i) / SERPENT_STEPS
		var c := Vector2(-1.3 + 2.0 * t, 0.3 - 0.3 * sin(TAU * 1.25 * t)) * r
		var half := (0.17 + 0.28 * t ** 1.5) * r
		top.append(c + Vector2(0.0, -half))
		bottom.append(c + Vector2(0.0, half))
	var head := Vector2(0.7, 0.0) * r
	var pts := top
	pts.append_array(_arc(head, 0.45 * r, 0.45 * r, -PI / 2.0, PI / 2.0, 6))
	bottom.reverse()
	pts.append_array(bottom)
	pts.append(Vector2(-1.4, 0.3) * r)
	for i in pts.size():
		pts[i].y = minf(pts[i].y, r * 0.8)
	return pts


## Where hats, horns, ears and antennae sit: the top of the head, in body radii.
static func _top(shape: CreatureRecipe.BodyShape) -> Vector2:
	match shape:
		CreatureRecipe.BodyShape.LONG:
			return Vector2(0.0, -0.7)
		CreatureRecipe.BodyShape.SERPENT:
			return Vector2(0.7, -0.45)
		CreatureRecipe.BodyShape.QUAD:
			return Vector2(0.55, -0.78)
		CreatureRecipe.BodyShape.RAY:
			return Vector2(0.0, -0.5)
		CreatureRecipe.BodyShape.TOWER:
			return Vector2(0.0, -0.9)
	return Vector2(0.0, -0.95)


## Where the face sits: x and y in body radii, z = face scale.
static func _face(shape: CreatureRecipe.BodyShape) -> Vector3:
	match shape:
		CreatureRecipe.BodyShape.SERPENT:
			return Vector3(0.7, 0.0, 0.8)
		CreatureRecipe.BodyShape.QUAD:
			return Vector3(0.55, -0.3, 0.75)
		CreatureRecipe.BodyShape.RAY:
			return Vector3(0.0, -0.2, 0.9)
		CreatureRecipe.BodyShape.TOWER:
			return Vector3(0.0, -0.25, 0.9)
		CreatureRecipe.BodyShape.BIRD:
			return Vector3(0.0, -0.2, 1.0)
	return Vector3(0.0, -0.15, 1.0)


## Colour for markings and the new accessories: the accent ramp when the recipe has one,
## else the body ramp. `light` picks the ramp shade used with an accent; without one the
## body ramp's `plain` shade.
func _accent_color(recipe: CreatureRecipe, light: int, plain: int) -> Color:
	if recipe.accent_ramp != &"":
		return Palette.shade(recipe.accent_ramp, light)
	return Palette.shade(recipe.ramp, plain)


# --- Face ---

func _draw_face(recipe: CreatureRecipe, r: float) -> void:
	var f := _face(recipe.body_shape)
	var centre := Vector2(f.x, f.y) * r
	var er := r * f.z
	var style := recipe.eye_style
	var count := recipe.eye_count
	var spacing := er * (0.62 if style == CreatureRecipe.EyeStyle.CYCLOPS else 0.42)
	var start := -spacing * (count - 1) / 2.0
	var blink := is_blinking()
	for i in count:
		var side := signf(i - (count - 1) / 2.0)
		_draw_eye(centre + Vector2(start + spacing * i, 0.0), er * 0.19, style, side, blink, recipe)
	_draw_mouth(recipe.mouth, centre + Vector2(0.0, er * 0.5), er)


func _draw_eye(c: Vector2, rad: float, style: CreatureRecipe.EyeStyle, side: float, blink: bool, recipe: CreatureRecipe) -> void:
	if style == CreatureRecipe.EyeStyle.HAPPY:
		_lines(_arc(c + Vector2(0.0, rad * 0.5), rad * 1.1, rad * 0.9, PI, TAU, 8), Palette.OUTLINE, 2.5)
		return
	if style == CreatureRecipe.EyeStyle.CYCLOPS:
		rad *= 1.6
	if blink:
		_line(c - Vector2(rad * 0.6, 0), c + Vector2(rad * 0.6, 0), Palette.OUTLINE, 2.0)
		return
	match style:
		CreatureRecipe.EyeStyle.BEADY:
			_disc(c, rad * 0.65, Palette.EYE_PUPIL)
			_disc(c + Vector2(-rad * 0.2, -rad * 0.2), rad * 0.2, Palette.EYE_WHITE)
		CreatureRecipe.EyeStyle.SPARKLE:
			_disc(c, rad * 1.2, Palette.EYE_PUPIL)
			_disc(c + Vector2(-rad * 0.4, -rad * 0.45), rad * 0.45, Palette.EYE_WHITE)
			_disc(c + Vector2(rad * 0.4, rad * 0.35), rad * 0.22, Palette.EYE_WHITE)
		_:
			_disc(c, rad, Palette.EYE_WHITE)
			_disc(c + Vector2(rad * 0.15, rad * 0.15), rad * (0.7 if style == CreatureRecipe.EyeStyle.CYCLOPS else 0.55), Palette.EYE_PUPIL)
			_ring(c, rad, Palette.OUTLINE, 1.5)
			if style == CreatureRecipe.EyeStyle.SLEEPY:
				_fill(_arc(c, rad, rad, PI, TAU, 8), Palette.shade(recipe.ramp, 1))
				_line(c - Vector2(rad * 1.05, 0), c + Vector2(rad * 1.05, 0), Palette.OUTLINE, 2.0)
			elif style == CreatureRecipe.EyeStyle.ANGRY:
				var s := side if side != 0.0 else 1.0
				_line(c + Vector2(s * rad * 1.3, -rad * 1.5), c + Vector2(-s * rad * 1.0, -rad * 0.6), Palette.OUTLINE, 3.0)


func _draw_mouth(mouth: CreatureRecipe.Mouth, m: Vector2, er: float) -> void:
	var white := Palette.EYE_WHITE
	match mouth:
		CreatureRecipe.Mouth.SMILE:
			_lines(_arc(m, er * 0.3, er * 0.2, PI * 0.12, PI * 0.88, 8), Palette.OUTLINE, 2.0)
		CreatureRecipe.Mouth.FANGS:
			_line(m + Vector2(-er * 0.32, 0), m + Vector2(er * 0.32, 0), Palette.OUTLINE, 2.0)
			for x in [-0.2, 0.2]:
				_shape(PackedVector2Array([m + Vector2(x - 0.08, 0.0) * er, m + Vector2(x + 0.08, 0.0) * er, m + Vector2(x, 0.24) * er]), white, 1.5)
		CreatureRecipe.Mouth.BEAK:
			_shape(PackedVector2Array([m + Vector2(-0.22, -0.12) * er, m + Vector2(0.22, -0.12) * er, m + Vector2(0.0, 0.25) * er]), Palette.shade(&"volcano", 3), 2.0)
		CreatureRecipe.Mouth.OPEN:
			_disc(m + Vector2(0.0, er * 0.05), er * 0.15, Palette.OUTLINE)
			_disc(m + Vector2(0.0, er * 0.1), er * 0.08, Palette.shade(&"bloom", 2))
		CreatureRecipe.Mouth.TUSKS:
			_line(m + Vector2(-er * 0.3, 0), m + Vector2(er * 0.3, 0), Palette.OUTLINE, 2.0)
			for x in [-0.3, 0.3]:
				_shape(PackedVector2Array([m + Vector2(x - 0.08, 0.04) * er, m + Vector2(x + 0.08, 0.04) * er, m + Vector2(x * 1.2, -0.3) * er]), white, 1.5)


# --- Markings ---

func _draw_marking(recipe: CreatureRecipe, body: PackedVector2Array, r: float) -> void:
	if recipe.marking == CreatureRecipe.Marking.NONE:
		return
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in body:
		lo = lo.min(p)
		hi = hi.max(p)
	var box := Rect2(lo, hi - lo)
	var at := func(fx: float, fy: float) -> Vector2:
		return box.position + Vector2(box.size.x * fx, box.size.y * fy)
	var polys: Array[PackedVector2Array] = []
	var color: Color
	match recipe.marking:
		CreatureRecipe.Marking.SPOTS:
			color = _accent_color(recipe, 2, 3)
			for spot: Vector3 in SPOTS:
				polys.append(_arc(at.call(spot.x, spot.y), r * spot.z, r * spot.z, 0.0, TAU, 12))
		CreatureRecipe.Marking.STRIPES:
			color = _accent_color(recipe, 0, 0)
			for fx in STRIPE_XS:
				var w := box.size.x * 0.045
				var slant := box.size.x * 0.06
				var a: Vector2 = at.call(fx, -0.05)
				var b: Vector2 = at.call(fx, 1.05)
				polys.append(PackedVector2Array([a + Vector2(-w, 0), a + Vector2(w, 0), b + Vector2(w + slant, 0), b + Vector2(-w + slant, 0)]))
		CreatureRecipe.Marking.BELLY:
			color = _accent_color(recipe, 3, 3)
			polys.append(_arc(at.call(0.5, 0.8), box.size.x * 0.3, box.size.y * 0.22, 0.0, TAU, 16))
		CreatureRecipe.Marking.MASK:
			color = _accent_color(recipe, 0, 0)
			var f := _face(recipe.body_shape)
			polys.append(_arc(Vector2(f.x, f.y) * r, r * f.z * 0.95, r * f.z * 0.36, 0.0, TAU, 16))
	for poly in polys:
		for piece in Geometry2D.intersect_polygons(poly, body):
			_fill(piece, color)


# --- Accessories ---

func _draw_accessories_back(recipe: CreatureRecipe, r: float, body: PackedVector2Array) -> void:
	var accent := _accent_color(recipe, 2, 0)
	var top := _top(recipe.body_shape) * r
	for acc in recipe.accessories:
		match acc:
			&"wings":
				var wing := Palette.shade(recipe.ramp, 3)
				for side in [-1.0, 1.0]:
					_shape(PackedVector2Array([
						Vector2(side * r * 0.6, -r * 0.2),
						Vector2(side * r * 1.5, -r * 0.9),
						Vector2(side * r * 1.3, -r * 0.1),
					]), wing)
			&"tail":
				var b := Vector2(-1.1, 0.0) * r if recipe.body_shape == CreatureRecipe.BodyShape.QUAD else Vector2(-0.85, 0.35) * r
				_shape(_placed(PackedVector2Array(TAIL_POINTS), b, r), accent)
			&"fins":
				for side in [-1.0, 1.0]:
					_shape(PackedVector2Array([
						Vector2(side * r * 0.8, 0.0),
						Vector2(side * r * 1.35, -r * 0.15),
						Vector2(side * r * 1.2, r * 0.5),
					]), accent)
				_shape(PackedVector2Array([top + Vector2(-0.25, 0.1) * r, top + Vector2(0.1, -0.5) * r, top + Vector2(0.35, 0.1) * r]), accent)
			&"spines":
				for fx in SPINE_XS:
					var x := lerpf(_min_x(body), _max_x(body), fx)
					var y := _upper_y(body, x)
					if is_nan(y):
						continue
					_shape(PackedVector2Array([Vector2(x - r * 0.12, y + r * 0.12), Vector2(x + r * 0.12, y + r * 0.12), Vector2(x, y - r * 0.35)]), accent, 2.0)


func _draw_accessories_front(recipe: CreatureRecipe, r: float, _body: PackedVector2Array) -> void:
	var top := _top(recipe.body_shape) * r
	var accent := _accent_color(recipe, 2, 0)
	for acc in recipe.accessories:
		match acc:
			&"leaf":
				_shape(PackedVector2Array([top + Vector2(-r * 0.1, r * 0.1), top + Vector2(r * 0.7, -r * 0.6), top + Vector2(r * 0.35, r * 0.05)]), Palette.shade(&"forest", 3))
			&"horns":
				for side in [-1.0, 1.0]:
					var b := top + Vector2(side * r * 0.45, r * 0.15)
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
				_disc(top + Vector2(-r * 0.25, -r * 0.05), r * 0.08, Palette.EYE_WHITE)
				_disc(top + Vector2(r * 0.2, -r * 0.15), r * 0.06, Palette.EYE_WHITE)
			&"ears":
				for side in [-1.0, 1.0]:
					_shape(PackedVector2Array([top + Vector2(side * 0.15, 0.1) * r, top + Vector2(side * 0.75, 0.2) * r, top + Vector2(side * 0.5, -0.6) * r]), accent)
			&"antennae":
				for side in [-1.0, 1.0]:
					var tip := top + Vector2(side * 0.55, -0.55) * r
					var stalk := PackedVector2Array([top + Vector2(side * 0.25, 0.1) * r, top + Vector2(side * 0.3, -0.3) * r, tip])
					_lines(stalk, Palette.OUTLINE, 4.0)
					_lines(stalk, accent, 2.0)
					_disc(tip, r * 0.1, accent)
			&"antlers":
				var bone := Palette.shade(&"desert", 3)
				for side in [-1.0, 1.0]:
					var trunk := PackedVector2Array([top + Vector2(side * 0.3, 0.05) * r, top + Vector2(side * 0.38, -0.3) * r, top + Vector2(side * 0.45, -0.55) * r])
					var branch := PackedVector2Array([top + Vector2(side * 0.38, -0.3) * r, top + Vector2(side * 0.75, -0.45) * r])
					for line in [trunk, branch]:
						_lines(line, Palette.OUTLINE, 5.0)
					for line in [trunk, branch]:
						_lines(line, bone, 2.5)
			&"feet":
				for side in [-1.0, 1.0]:
					_shape(_arc(Vector2(side * 0.45, 0.8) * r, r * 0.26, r * 0.14, 0.0, TAU, 12), accent, 2.0)


## A fixed outline in body radii, moved to `origin` (pixels).
static func _placed(unit_points: PackedVector2Array, origin: Vector2, r: float) -> PackedVector2Array:
	var pts := _scaled(unit_points, r)
	for i in pts.size():
		pts[i] += origin
	return pts


static func _min_x(pts: PackedVector2Array) -> float:
	var v := INF
	for p in pts:
		v = minf(v, p.x)
	return v


static func _max_x(pts: PackedVector2Array) -> float:
	var v := -INF
	for p in pts:
		v = maxf(v, p.x)
	return v


## Highest outline point of a polygon at a given x (NAN when the polygon is not there).
static func _upper_y(pts: PackedVector2Array, x: float) -> float:
	var best := NAN
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		if (a.x - x) * (b.x - x) > 0.0 or a.x == b.x:
			continue
		var y := lerpf(a.y, b.y, (x - a.x) / (b.x - a.x))
		if is_nan(best) or y < best:
			best = y
	return best
