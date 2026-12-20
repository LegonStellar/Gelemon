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


func _draw() -> void:
	var rect := Rect2(-bar_width * 0.5, -HEIGHT * 0.5, bar_width, HEIGHT)
	draw_rect(rect, Color(Palette.UI_XP_TROUGH, TROUGH_ALPHA))
	var fill := Rect2(rect.position, Vector2(bar_width * fraction, HEIGHT))
	draw_rect(fill, colour_for(fraction))
	draw_rect(rect, Palette.OUTLINE, false, Palette.OUTLINE_WIDTH)
