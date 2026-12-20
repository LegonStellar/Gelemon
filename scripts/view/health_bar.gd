class_name HealthBar
extends Node2D
## A small HP bar drawn over an enemy. Hidden at full HP; shown once damaged.
## Width follows the creature's body radius. Position is set by the owner (Enemy).

## Above this fraction of HP the bar is green; from LOW_FRACTION up to it, yellow; below, red.
const HIGH_FRACTION := 0.5
const LOW_FRACTION := 0.1
const WIDTH_PER_RADIUS := 1.8
const MIN_WIDTH := 24.0
const HEIGHT := 6.0
## Distance of the bar's centre above the body centre, in body radii.
const RISE_PER_RADIUS := 1.45
const TROUGH_ALPHA := 0.85
## The fill stays this far inside the outer rect on every side, so the outline never covers it.
const FILL_INSET := Palette.OUTLINE_WIDTH
## Narrowest fill shown while HP is above 0, so a living enemy never looks empty.
const MIN_FILL_WIDTH := 2.0

var fraction: float = 1.0
var bar_width: float = MIN_WIDTH


## Colour for an HP fraction (0 to 1).
static func colour_for(hp_fraction: float) -> Color:
	if hp_fraction > HIGH_FRACTION:
		return Palette.HEALTH_HIGH
	if hp_fraction >= LOW_FRACTION:
		return Palette.HEALTH_MID
	return Palette.HEALTH_LOW


## Sizes the bar for a creature and places it above the body.
func fit_to(def: CreatureDef) -> void:
	var r := CreatureView.body_radius(def)
	bar_width = maxf(r * WIDTH_PER_RADIUS, MIN_WIDTH)
	position = Vector2(0.0, -r * RISE_PER_RADIUS)
	z_index = 1
	visible = false


## Updates the fill. Shows the bar when below full HP, hides it at full or empty.
func set_fraction(value: float) -> void:
	fraction = clampf(value, 0.0, 1.0)
	visible = fraction < 1.0 and fraction > 0.0
	queue_redraw()


## The outer rect of the bar (the outline is drawn on its edge).
func outer_rect() -> Rect2:
	return Rect2(-bar_width * 0.5, -HEIGHT * 0.5, bar_width, HEIGHT)


## The fill rect: inside the outline, at least MIN_FILL_WIDTH wide while HP is above 0.
func fill_rect() -> Rect2:
	var inner := outer_rect().grow(-FILL_INSET)
	if fraction <= 0.0:
		return Rect2(inner.position, Vector2(0.0, inner.size.y))
	var width := clampf(inner.size.x * fraction, minf(MIN_FILL_WIDTH, inner.size.x), inner.size.x)
	return Rect2(inner.position, Vector2(width, inner.size.y))


func _draw() -> void:
	var rect := outer_rect()
	draw_rect(rect, Color(Palette.UI_XP_TROUGH, TROUGH_ALPHA))
	draw_rect(fill_rect(), colour_for(fraction))
	draw_rect(rect, Palette.OUTLINE, false, Palette.OUTLINE_WIDTH)
