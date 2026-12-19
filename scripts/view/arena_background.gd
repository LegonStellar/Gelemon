class_name ArenaBackground
extends CanvasLayer
## Drawn backdrop behind the arena board (P2-11): flat horizontal bands in the area's
## colours with a sparse diamond pattern that drifts slowly against the camera.
## Colours come from Palette. It replaces the flat default clear colour.

## Fraction of the camera movement the pattern follows (less than 1 = it lags, like distance).
const PARALLAX := 0.15
## Spacing of the diamond marks, in pixels.
const MARK_SPACING := Vector2(160.0, 96.0)
## Half-width of a diamond mark (height is half of this).
const MARK_SIZE := 9.0

var ramp_name: StringName = &"forest"

var _canvas: Control
var _offset: Vector2 = Vector2.ZERO


func _ready() -> void:
	layer = -10
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_on_canvas_draw)
	add_child(_canvas)


## Switches to an area's colours.
func set_ramp(name: StringName) -> void:
	ramp_name = name
	if _canvas != null:
		_canvas.queue_redraw()


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return
	var target := camera.get_screen_center_position() * PARALLAX
	if not target.is_equal_approx(_offset):
		_offset = target
		_canvas.queue_redraw()


func _on_canvas_draw() -> void:
	var size := _canvas.size
	var band_h := size.y / float(Palette.BACKGROUND_BANDS)
	for i in Palette.BACKGROUND_BANDS:
		_canvas.draw_rect(Rect2(0.0, band_h * i, size.x, band_h + 1.0), Palette.background_band(ramp_name, i))
	var mark := Palette.background_mark(ramp_name)
	var start := Vector2(fposmod(-_offset.x, MARK_SPACING.x), fposmod(-_offset.y, MARK_SPACING.y))
	var row := 0
	var y := start.y - MARK_SPACING.y
	while y < size.y + MARK_SPACING.y:
		var x := start.x - MARK_SPACING.x + (MARK_SPACING.x / 2.0 if row % 2 == 1 else 0.0)
		while x < size.x + MARK_SPACING.x:
			_canvas.draw_colored_polygon(PackedVector2Array([Vector2(x, y - MARK_SIZE / 2.0),
					Vector2(x + MARK_SIZE, y), Vector2(x, y + MARK_SIZE / 2.0), Vector2(x - MARK_SIZE, y)]), mark)
			x += MARK_SPACING.x
		y += MARK_SPACING.y
		row += 1
