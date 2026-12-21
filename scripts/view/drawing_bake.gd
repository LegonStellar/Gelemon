class_name DrawingBake
extends SubViewport
## Draws code-drawn art once into a texture (P5-6). Every outlined shape is many draw calls, so
## drawing a screenful of creatures or the title every frame made the start screen lag. Art that
## does not change is drawn here once and shown as a texture: copies that share it batch into a
## few draw calls.
##
## Add the drawing nodes with add_drawing(). They draw in logical units (the units of the screen
## that shows the texture); the texture has `density` pixels per unit, so it stays sharp when the
## window stretches the canvas (screen_density()).
##
## The texture holds premultiplied alpha: drawing over a transparent black background adds up
## colour times coverage. Show it with premultiplied blending (premultiplied_material(), or a
## shader with render_mode blend_premul_alpha) and it looks exactly like drawing the shapes
## straight on the screen, translucent shapes and anti-aliased edges included.

## Pixel density limits: the top bounds the texture size on huge windows.
const MIN_DENSITY := 0.25
const MAX_DENSITY := 4.0

static var _premultiplied: CanvasItemMaterial

## Pixels per logical unit.
var density: float = 1.0
## Size of the drawing area in logical units.
var logical_size: Vector2 = Vector2.ZERO

var _drawings: Array[CanvasItem] = []


func _init() -> void:
	transparent_bg = true
	disable_3d = true
	gui_disable_input = true
	render_target_update_mode = SubViewport.UPDATE_ONCE


func _enter_tree() -> void:
	_apply_scale()


## Sets the drawing area (logical units) and the pixel density, and draws again.
func setup(area: Vector2, pixels_per_unit: float) -> void:
	density = clamp_density(pixels_per_unit)
	logical_size = area
	size = Vector2i(maxi(1, ceili(area.x * density)), maxi(1, ceili(area.y * density)))
	_apply_scale()
	redraw()


## Adds a node that draws into the texture.
func add_drawing(item: CanvasItem) -> void:
	_drawings.append(item)
	add_child(item)
	redraw()


## Removes and frees every drawing node.
func clear_drawings() -> void:
	for item in _drawings:
		remove_child(item)
		item.queue_free()
	_drawings.clear()
	redraw()


## The drawing nodes.
func drawings() -> Array[CanvasItem]:
	return _drawings


## Renders the texture again on the next frame (after a drawing changed).
func redraw() -> void:
	render_target_update_mode = SubViewport.UPDATE_ONCE


## Size of the texture in logical units (whole pixels, so at least logical_size).
func texture_logical_size() -> Vector2:
	return Vector2(size) / density


## The shared material that shows a baked texture with premultiplied blending.
static func premultiplied_material() -> CanvasItemMaterial:
	if _premultiplied == null:
		_premultiplied = CanvasItemMaterial.new()
		_premultiplied.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	return _premultiplied


## The density setup() uses for `pixels_per_unit`.
static func clamp_density(pixels_per_unit: float) -> float:
	return clampf(pixels_per_unit, MIN_DENSITY, MAX_DENSITY)


## Screen pixels per logical unit where `item` is shown: above 1 when the window stretches the
## canvas (project stretch mode canvas_items) to a bigger window.
static func screen_density(item: CanvasItem) -> float:
	if item == null or not item.is_inside_tree():
		return 1.0
	var s := item.get_viewport().get_final_transform().get_scale()
	var d := maxf(absf(s.x), absf(s.y))
	return d if d > 0.0 else 1.0


func _apply_scale() -> void:
	# The canvas transform belongs to the viewport's canvas, which exists only in the tree.
	if is_inside_tree():
		canvas_transform = Transform2D.IDENTITY.scaled(Vector2.ONE * density)
