class_name CogButton
extends Button
## Square settings button (P3-5) with a code-drawn cog: the usual button frame, then a toothed
## wheel in UI colours with the standard outline. Used in the arena and the skill tree.

const SIZE := 32.0
## Cog radius (to the tips of the teeth) as a share of half the button size.
const COG_SCALE := 0.62
const TEETH := 8
## Tooth depth as a share of the cog radius.
const TOOTH_DEPTH := 0.24
## Share of each tooth period taken by the tooth top.
const TOOTH_WIDTH := 0.45
## Hole radius as a share of the cog radius.
const HOLE := 0.32
const POINTS_PER_TOOTH := 8


func _init() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	tooltip_text = "Settings"
	focus_mode = Control.FOCUS_NONE


## Outline of the cog around `center` with tip radius `radius`.
static func cog_points(center: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var inner := radius * (1.0 - TOOTH_DEPTH)
	var steps := TEETH * POINTS_PER_TOOTH
	for i in steps:
		var t := float(i) / float(POINTS_PER_TOOTH)
		var phase := t - floorf(t)
		var r := radius if phase < TOOTH_WIDTH else inner
		var a := TAU * float(i) / float(steps)
		points.append(center + Vector2(cos(a), sin(a)) * r)
	return points


func _draw() -> void:
	var c := size / 2.0
	var radius := minf(size.x, size.y) / 2.0 * COG_SCALE
	var body := cog_points(c, radius)
	var color := Palette.UI_TEXT_DIM if disabled else (Palette.UI_ACCENT if is_hovered() else Palette.UI_TEXT)
	draw_colored_polygon(body, color)
	var ring := body.duplicate()
	ring.append(body[0])
	draw_polyline(ring, Palette.OUTLINE, Palette.OUTLINE_WIDTH, true)
	draw_circle(c, radius * HOLE, Palette.UI_PANEL)
	draw_arc(c, radius * HOLE, 0.0, TAU, 16, Palette.OUTLINE, Palette.OUTLINE_WIDTH, true)
