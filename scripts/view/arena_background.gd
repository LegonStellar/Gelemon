class_name ArenaBackground
extends CanvasLayer
## Drawn backdrop behind the arena board (P2-11, P4-9): flat horizontal bands in the area's
## colours plus a style of its own, chosen by AreaDef.background: diamonds (a sparse pattern
## that drifts against the camera), waves, dunes with heat haze, rising embers and smoke,
## snowfall under an aurora, or a starfield with prism light. Everything drifts gently
## against the camera. Colours come from Palette. It replaces the flat default clear colour.

## Style names usable in AreaDef.background.
const STYLES: Array[StringName] = [&"diamonds", &"waves", &"dunes", &"embers", &"snow", &"stars"]
## Rows of waves are this many pixels apart, with this height and length.
const WAVE_SPACING := 56.0
const WAVE_AMPLITUDE := 5.0
const WAVE_LENGTH := 130.0
const WAVE_SPEED := 22.0
## Hill layers of the dunes, and the haze lines over them.
const DUNE_LAYERS := 4
const HAZE_LINES := 3
## Particle counts of the embers, snow and stars styles.
const EMBER_COUNT := 44
const SMOKE_COUNT := 5
const SNOW_COUNT := 70
const STAR_COUNT := 90
const AURORA_RIBBONS := 3
const BEAM_COUNT := 3
## Step in pixels when sampling a wavy line.
const LINE_STEP := 18.0

## Fraction of the camera movement the pattern follows (less than 1 = it lags, like distance).
const PARALLAX := 0.15
## Spacing of the diamond marks, in pixels.
const MARK_SPACING := Vector2(160.0, 96.0)
## Half-width of a diamond mark (height is half of this).
const MARK_SIZE := 9.0

var ramp_name: StringName = &"forest"
var style: StringName = &"diamonds"

var _canvas: Control
var _offset: Vector2 = Vector2.ZERO
var _time: float = 0.0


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


## Switches to an area's colours and background style.
func set_area(def: AreaDef) -> void:
	style = def.background if STYLES.has(def.background) else &"diamonds"
	set_ramp(def.tile_ramp)


func _process(delta: float) -> void:
	_time += delta
	if style != &"diamonds":
		_canvas.queue_redraw()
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
	match style:
		&"waves":
			_draw_waves(size)
		&"dunes":
			_draw_dunes(size)
		&"embers":
			_draw_embers(size)
		&"snow":
			_draw_snow(size)
		&"stars":
			_draw_stars(size)
		_:
			_draw_diamonds(size)


## Pseudo random number in 0..1 for particle `i` (the same every frame and every run).
static func _hash(i: int, salt: int) -> float:
	return fposmod(sin(float(i) * 12.9898 + float(salt) * 78.233) * 43758.5453, 1.0)


## Wavy horizontal line across the canvas at `y`, as a polyline with the given phase.
func _wave_points(size: Vector2, y: float, amplitude: float, length: float, phase: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var x := -LINE_STEP
	while x < size.x + LINE_STEP:
		points.append(Vector2(x, y + sin((x + phase) * TAU / length) * amplitude))
		x += LINE_STEP
	return points


func _draw_diamonds(size: Vector2) -> void:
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


## Sea waves: rows of rolling lines in two shades, each row scrolling at its own speed.
func _draw_waves(size: Vector2) -> void:
	var rows := int(size.y / WAVE_SPACING) + 2
	for r in rows:
		var depth := 0.4 + float(r) / float(rows)
		var y := float(r) * WAVE_SPACING - fposmod(_offset.y * depth, WAVE_SPACING)
		var phase := _time * WAVE_SPEED * depth * (1.0 if r % 2 == 0 else -1.0) + _offset.x * depth + float(r) * 37.0
		var colour := Color(Palette.shade(ramp_name, 1 + r % 2), 0.55)
		_canvas.draw_polyline(_wave_points(size, y, WAVE_AMPLITUDE * depth, WAVE_LENGTH, phase), colour, 2.0, true)
		_canvas.draw_polyline(_wave_points(size, y + 6.0, WAVE_AMPLITUDE * depth, WAVE_LENGTH, phase + 20.0),
				Color(Palette.shade(ramp_name, 3), 0.2), 1.0, true)


## Layered dune ridges, lighter toward the front, and shimmering heat haze lines.
func _draw_dunes(size: Vector2) -> void:
	for layer in DUNE_LAYERS:
		var depth := 0.3 + 0.25 * float(layer)
		var base_y := size.y * (0.3 + 0.17 * float(layer))
		var points := PackedVector2Array()
		var x := -LINE_STEP
		while x < size.x + LINE_STEP:
			var wx := x + _offset.x * depth + float(layer) * 211.0
			points.append(Vector2(x, base_y + sin(wx * 0.006) * 30.0 + sin(wx * 0.017 + 1.3) * 9.0))
			x += LINE_STEP
		points.append(Vector2(size.x + LINE_STEP, size.y))
		points.append(Vector2(-LINE_STEP, size.y))
		_canvas.draw_colored_polygon(points, Palette.background_band(ramp_name, 2 + layer))
		points.resize(points.size() - 2)
		_canvas.draw_polyline(points, Color(Palette.shade(ramp_name, 2), 0.35), 2.0, true)
	for i in HAZE_LINES:
		var y := size.y * (0.25 + 0.2 * float(i)) + sin(_time * 0.8 + float(i)) * 6.0
		_canvas.draw_polyline(_wave_points(size, y, 4.0, 90.0, _time * 40.0 + float(i) * 50.0),
				Color(Palette.shade(ramp_name, 2), 0.12), 8.0, true)


## Smoke drifting up and glowing embers rising with a sway.
func _draw_embers(size: Vector2) -> void:
	for i in SMOKE_COUNT:
		var rise := fposmod(_time * (8.0 + 3.0 * float(i)) + _hash(i, 1) * size.y, size.y + 160.0)
		var c := Vector2(fposmod(_hash(i, 2) * size.x - _offset.x * 0.3, size.x), size.y + 80.0 - rise)
		_canvas.draw_circle(c, 60.0 + 25.0 * _hash(i, 3), Color(Palette.shade(&"stone", 0), 0.18))
	for i in EMBER_COUNT:
		var speed := 18.0 + 30.0 * _hash(i, 4)
		var y := size.y - fposmod(_time * speed + _hash(i, 5) * size.y, size.y)
		var x := fposmod(_hash(i, 6) * size.x + sin(_time * 1.3 + float(i)) * 10.0 - _offset.x * 0.5, size.x)
		var glow := 0.5 + 0.5 * sin(_time * 3.0 + float(i) * 1.9)
		var radius := 1.2 + 1.8 * _hash(i, 7)
		_canvas.draw_circle(Vector2(x, y), radius, Color(Palette.shade(ramp_name, 2 + i % 2), 0.4 + 0.5 * glow))


## Aurora ribbons across the top and falling snow.
func _draw_snow(size: Vector2) -> void:
	var aurora: Array[StringName] = [&"forest", &"lagoon", &"rift"]
	for k in AURORA_RIBBONS:
		var y := size.y * 0.14 + float(k) * 34.0
		var points := PackedVector2Array()
		var x := -LINE_STEP
		while x < size.x + LINE_STEP:
			points.append(Vector2(x, y + sin((x + _offset.x * 0.4) * 0.006 + _time * 0.4 + float(k) * 2.0) * 38.0))
			x += LINE_STEP
		for pass_index in 3:
			_canvas.draw_polyline(points, Color(Palette.shade(aurora[k], 2), 0.05 + 0.05 * float(pass_index)),
					54.0 - 20.0 * float(pass_index), true)
	for i in SNOW_COUNT:
		var depth := 0.4 + 0.6 * _hash(i, 8)
		var y := fposmod(_time * 22.0 * depth + _hash(i, 9) * size.y, size.y)
		var x := fposmod(_hash(i, 10) * size.x + sin(_time * 0.7 + float(i)) * 14.0 - _offset.x * depth, size.x)
		_canvas.draw_circle(Vector2(x, y), 1.0 + 1.6 * depth, Color(Palette.shade(&"frost", 3), 0.55 + 0.35 * depth))


## Twinkling stars and slow rainbow light beams.
func _draw_stars(size: Vector2) -> void:
	for k in BEAM_COUNT:
		var x0 := size.x * (0.15 + 0.3 * float(k)) + sin(_time * 0.2 + float(k) * 2.0) * 60.0 - _offset.x * 0.1
		var width := 70.0 + 30.0 * float(k)
		var slant := size.y * 0.5
		_canvas.draw_colored_polygon(PackedVector2Array([Vector2(x0, 0.0), Vector2(x0 + width, 0.0),
				Vector2(x0 + width - slant, size.y), Vector2(x0 - slant, size.y)]),
				Color(Palette.RAINBOW_BADGE[k % Palette.RAINBOW_BADGE.size()], 0.07))
	for i in STAR_COUNT:
		var depth := 0.1 + 0.5 * _hash(i, 11)
		var p := Vector2(fposmod(_hash(i, 12) * size.x - _offset.x * depth, size.x),
				fposmod(_hash(i, 13) * size.y - _offset.y * depth, size.y))
		var twinkle := 0.35 + 0.65 * pow(sin(_time * 1.5 + float(i) * 1.7), 2.0)
		var colour := Color(Palette.shade(ramp_name, 3) if i % 3 == 0 else Palette.EYE_WHITE, twinkle)
		var r := 1.0 + 1.6 * depth
		_canvas.draw_circle(p, r, colour)
		if i % 7 == 0:
			_canvas.draw_line(p - Vector2(r * 3.0, 0.0), p + Vector2(r * 3.0, 0.0), colour, 1.0)
			_canvas.draw_line(p - Vector2(0.0, r * 3.0), p + Vector2(0.0, r * 3.0), colour, 1.0)
