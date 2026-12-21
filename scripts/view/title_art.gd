class_name TitleArt
extends Control
## The "Gelemon" title (P3-5), drawn in code in the creature style (ART.md): every letter is a
## thick rounded stroke with the standard outline, a shadow shade, a base shade shifted toward
## the light and a highlight line, all from one Palette ramp. No font is used.
## The strokes are many draw calls, so they are drawn once into a texture (DrawingBake, P5-6)
## and the control shows that texture; it is drawn again when the size or the window changes.
##
## Letters are strokes in glyph units: x from 0 to the glyph width, y from 0 (cap top) to 1
## (baseline); lowercase letters sit between X_HEIGHT and 1.

## Height of a capital letter, in pixels.
@export var letter_height: float = 96.0:
	set(value):
		letter_height = value
		_update_size()
## Palette ramp of the letters.
@export var ramp: StringName = &"forest":
	set(value):
		ramp = value
		_update_size()

const TEXT := "Gelemon"
## Stroke thickness as a share of the letter height.
const STROKE := 0.2
## Space between letters as a share of the letter height.
const SPACING := 0.1
## Top of lowercase letters, in glyph units.
const X_HEIGHT := 0.4
## Outline thickness as a multiple of Palette.OUTLINE_WIDTH (the title is drawn big).
const OUTLINE_SCALE := 2.0
## Points per full turn of a curve.
const ARC_POINTS := 40
## How far the base shade shifts toward the light, and the highlight's shift and width,
## as shares of the stroke thickness.
const BASE_SHIFT := 0.12
const BASE_WIDTH := 0.78
const HIGHLIGHT_SHIFT := 0.26
const HIGHLIGHT_WIDTH := 0.22
## Ramp shades (see Palette): shadow, base, highlight.
const SHADE_SHADOW := 0
const SHADE_BASE := 1
const SHADE_HIGHLIGHT := 3


var _bake: DrawingBake
var _painter: Node2D


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Shown 1:1 with screen pixels: keep the baked pixels as they are.
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	material = DrawingBake.premultiplied_material()
	_bake = DrawingBake.new()
	add_child(_bake)
	_painter = Node2D.new()
	_painter.draw.connect(func() -> void: paint(_painter))
	_bake.add_drawing(_painter)
	_update_size()


func _ready() -> void:
	get_viewport().size_changed.connect(_update_size)
	_update_size()


## The texture the title is baked into.
func bake() -> DrawingBake:
	return _bake


## Width of a glyph in glyph units.
static func glyph_width(letter: String) -> float:
	match letter:
		"G":
			return 0.9
		"l":
			return 0.2
		"m":
			return 0.8
		"n":
			return 0.56
		_:
			return 0.62


## Strokes of a glyph (each a polyline), in glyph units. Unknown letters have none.
static func glyph_strokes(letter: String) -> Array[PackedVector2Array]:
	var strokes: Array[PackedVector2Array] = []
	var low := (1.0 + X_HEIGHT) / 2.0
	var low_r := (1.0 - X_HEIGHT) / 2.0
	match letter:
		"G":
			var g := _arc(Vector2(0.46, 0.5), Vector2(0.44, 0.5), -45.0, -340.0)
			g.append(Vector2(0.52, g[g.size() - 1].y))
			strokes.append(g)
		"e":
			var e := PackedVector2Array([Vector2(0.04, low), Vector2(0.6, low)])
			e.append_array(_arc(Vector2(0.31, low), Vector2(0.29, low_r), 0.0, -315.0))
			strokes.append(e)
		"l":
			strokes.append(PackedVector2Array([Vector2(0.1, 0.0), Vector2(0.1, 1.0)]))
		"o":
			strokes.append(_arc(Vector2(0.31, low), Vector2(0.29, low_r), 0.0, -360.0))
		"m":
			strokes.append(PackedVector2Array([Vector2(0.06, X_HEIGHT), Vector2(0.06, 1.0)]))
			for x0: float in [0.06, 0.4]:
				var arch := _arc(Vector2(x0 + 0.17, X_HEIGHT + 0.2), Vector2(0.17, 0.18), -180.0, 0.0)
				arch.append(Vector2(x0 + 0.34, 1.0))
				strokes.append(arch)
		"n":
			strokes.append(PackedVector2Array([Vector2(0.06, X_HEIGHT), Vector2(0.06, 1.0)]))
			var n := _arc(Vector2(0.28, X_HEIGHT + 0.22), Vector2(0.22, 0.2), -180.0, 0.0)
			n.append(Vector2(0.5, 1.0))
			strokes.append(n)
	return strokes


## Every stroke of the title in pixels, relative to this control.
func title_strokes() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var pad := _pad()
	var x := pad
	for letter in TEXT:
		for stroke in glyph_strokes(letter):
			var moved := PackedVector2Array()
			for p in stroke:
				moved.append(Vector2(x, pad) + p * letter_height)
			out.append(moved)
		x += (glyph_width(letter) + SPACING) * letter_height
	return out


## Size the title needs, outline included.
func title_size() -> Vector2:
	var width := 0.0
	for letter in TEXT:
		width += (glyph_width(letter) + SPACING) * letter_height
	width -= SPACING * letter_height
	return Vector2(width, letter_height) + Vector2.ONE * _pad() * 2.0


func _draw() -> void:
	draw_texture_rect(_bake.get_texture(), Rect2(Vector2.ZERO, _bake.texture_logical_size()), false)


## Draws the title strokes onto `canvas` (the baked painter), from its origin.
func paint(canvas: CanvasItem) -> void:
	var strokes := title_strokes()
	var w := letter_height * STROKE
	var light := Palette.LIGHT_DIR
	# Each pass covers every letter before the next, so outlines never cut into a neighbour.
	_pass(canvas, strokes, Vector2.ZERO, w + Palette.OUTLINE_WIDTH * OUTLINE_SCALE * 2.0, Palette.OUTLINE)
	_pass(canvas, strokes, Vector2.ZERO, w, Palette.shade(ramp, SHADE_SHADOW))
	_pass(canvas, strokes, light * w * BASE_SHIFT, w * BASE_WIDTH, Palette.shade(ramp, SHADE_BASE))
	_pass(canvas, strokes, light * w * HIGHLIGHT_SHIFT, w * HIGHLIGHT_WIDTH, Palette.shade(ramp, SHADE_HIGHLIGHT))


## Draws every stroke as a chain of round-capped segments.
func _pass(canvas: CanvasItem, strokes: Array[PackedVector2Array], shift: Vector2, width: float, color: Color) -> void:
	for stroke in strokes:
		for i in stroke.size():
			canvas.draw_circle(stroke[i] + shift, width / 2.0, color)
			if i > 0:
				canvas.draw_line(stroke[i - 1] + shift, stroke[i] + shift, color, width, true)


func _pad() -> float:
	return letter_height * STROKE / 2.0 + Palette.OUTLINE_WIDTH * OUTLINE_SCALE


func _update_size() -> void:
	if _bake == null:
		return  # Setters run before _init when the scene sets exported values.
	custom_minimum_size = title_size()
	_bake.setup(title_size(), DrawingBake.screen_density(self))
	_painter.queue_redraw()
	queue_redraw()


## Points on an ellipse from angle `from` to `to` (degrees, y down).
static func _arc(center: Vector2, radii: Vector2, from: float, to: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var steps := maxi(2, ceili(absf(to - from) / 360.0 * ARC_POINTS))
	for i in steps + 1:
		var a := deg_to_rad(lerpf(from, to, float(i) / float(steps)))
		points.append(center + Vector2(cos(a), sin(a)) * radii)
	return points
