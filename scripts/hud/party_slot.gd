class_name PartySlot
extends Control
## One square of the party HUD: a small CreatureView, the attack style icon at the top right
## and an XP bar with the level at the bottom. Reads level and XP from GameState.

const SLOT_SIZE := 80.0
const MARGIN := 4.0
const BAR_HEIGHT := 16.0
const CORNER := 6.0
const ICON_SIZE := 14.0
## Gap kept between the portrait and the icon, the bar and the square's edge.
const PORTRAIT_GAP := 2.0
const FONT_SIZE := 13

var creature_id: StringName = &""
var _view: CreatureView
## Draws the icon, bar and frame. Added after the portrait, so it is drawn in front of it.
var _overlay: Control


func _init() -> void:
	custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_view = CreatureView.new()
	add_child(_view)
	_overlay = Control.new()
	_overlay.size = custom_minimum_size
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)


## Shows a creature; reads its level, XP and rainbow state from GameState.
func show_creature(id: StringName) -> void:
	creature_id = id
	var def := Content.creature(id)
	_view.creature = def
	_view.rainbow = GameState.is_rainbow(id)
	if def != null and def.recipe != null:
		var fit := portrait_fit(def.recipe.size)
		_view.position = fit.position
		_view.scale = Vector2(fit.scale, fit.scale)
	queue_redraw()
	_overlay.queue_redraw()


## Free area for the portrait: left of the icon and above the bar, inside the square.
static func portrait_region() -> Rect2:
	var left := MARGIN
	var top := MARGIN
	var right := SLOT_SIZE - MARGIN - ICON_SIZE - PORTRAIT_GAP
	var bottom := SLOT_SIZE - MARGIN - BAR_HEIGHT - PORTRAIT_GAP
	return Rect2(left, top, right - left, bottom - top)


## Where to put and how much to scale a CreatureView of a recipe size so that its worst-case
## drawn extent (CreatureView.EXTENT_* plus the outline stroke) fills portrait_region() without leaving it.
## Returns the view position, its scale, and the extent rectangle in square coordinates.
static func portrait_fit(recipe_size: float) -> Dictionary:
	return fit_in(portrait_region(), recipe_size)


## portrait_fit() for any `region` (P5-9: the team screen's big hover portrait).
static func fit_in(region: Rect2, recipe_size: float) -> Dictionary:
	var r := CreatureView.BASE_RADIUS * recipe_size
	# The outline stroke is drawn in the view's scaled space and sticks out half its width
	# beyond the geometry on every side, so it is part of the extent.
	var stroke := Palette.OUTLINE_WIDTH / 2.0
	var half_width := CreatureView.EXTENT_HALF_WIDTH * r + stroke
	var up := CreatureView.EXTENT_UP * r + stroke
	var down := CreatureView.EXTENT_DOWN * r + stroke
	var width := 2.0 * half_width
	var height := up + down
	var fit_scale := minf(region.size.x / width, region.size.y / height)
	var extent_size := Vector2(width, height) * fit_scale
	var extent := Rect2(region.position + (region.size - extent_size) / 2.0, extent_size)
	var origin := Vector2(extent.get_center().x, extent.position.y + up * fit_scale)
	return {"position": origin, "scale": fit_scale, "extent": extent}


## Fraction of the XP bar that is filled: 1.0 at the level cap.
func xp_fraction() -> float:
	var level := GameState.level_of(creature_id)
	if level >= StatMath.MAX_LEVEL:
		return 1.0
	var entry: Dictionary = GameState.creatures.get(creature_id, {})
	return clampf(float(entry.get("xp", 0.0)) / StatMath.xp_to_next(level), 0.0, 1.0)


func _draw() -> void:
	_draw_rounded(Rect2(Vector2.ZERO, Vector2(SLOT_SIZE, SLOT_SIZE)), Palette.UI_PANEL)


func _draw_overlay() -> void:
	var rect := Rect2(Vector2.ZERO, Vector2(SLOT_SIZE, SLOT_SIZE))
	var def := Content.creature(creature_id)
	if def != null:
		_draw_style_icon(def.attack_style, Vector2(SLOT_SIZE - MARGIN - ICON_SIZE / 2.0, MARGIN + ICON_SIZE / 2.0))
	_draw_bar()
	_overlay.draw_rect(rect, Palette.OUTLINE, false, Palette.OUTLINE_WIDTH)


func _draw_rounded(rect: Rect2, color: Color) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(int(CORNER))
	draw_style_box(style, rect)


func _draw_bar() -> void:
	var level := GameState.level_of(creature_id)
	var bar := Rect2(MARGIN, SLOT_SIZE - MARGIN - BAR_HEIGHT, SLOT_SIZE - MARGIN * 2.0, BAR_HEIGHT)
	var maxed := level >= StatMath.MAX_LEVEL
	_overlay.draw_rect(bar, Palette.UI_XP_TROUGH)
	var fill := bar
	fill.size.x = bar.size.x * xp_fraction()
	_overlay.draw_rect(fill, Palette.UI_XP_MAX if maxed else Palette.UI_XP_FILL)
	_overlay.draw_rect(bar, Palette.OUTLINE, false, Palette.OUTLINE_WIDTH)
	var font := ThemeDB.fallback_font
	var text := str(level)
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
	var pos := Vector2(bar.position.x + (bar.size.x - text_size.x) / 2.0,
			bar.position.y + (bar.size.y + font.get_ascent(FONT_SIZE) - font.get_descent(FONT_SIZE)) / 2.0)
	# Outlined text stays readable over both the green fill and the dark trough.
	_overlay.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 4, Palette.OUTLINE)
	_overlay.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Palette.UI_TEXT)


## One small icon per attack style, centred on `c`: SINGLE a dot, SPREAD a fan of three dots,
## PULSE a ring, BUFF an up arrow.
func _draw_style_icon(style: CreatureDef.AttackStyle, c: Vector2) -> void:
	var h := ICON_SIZE / 2.0
	var ink := Palette.UI_ACCENT
	match style:
		CreatureDef.AttackStyle.SINGLE:
			_overlay.draw_circle(c, h * 0.55, Palette.OUTLINE)
			_overlay.draw_circle(c, h * 0.4, ink)
		CreatureDef.AttackStyle.SPREAD:
			for offset in [Vector2(0.0, -h * 0.5), Vector2(-h * 0.7, h * 0.5), Vector2(h * 0.7, h * 0.5)]:
				_overlay.draw_circle(c + offset, h * 0.4, Palette.OUTLINE)
				_overlay.draw_circle(c + offset, h * 0.28, ink)
		CreatureDef.AttackStyle.PULSE:
			_overlay.draw_arc(c, h * 0.75, 0.0, TAU, 24, Palette.OUTLINE, 4.0, true)
			_overlay.draw_arc(c, h * 0.75, 0.0, TAU, 24, ink, 2.0, true)
		CreatureDef.AttackStyle.BUFF:
			var arrow := PackedVector2Array([c + Vector2(0.0, -h), c + Vector2(h, 0.0),
					c + Vector2(h * 0.4, 0.0), c + Vector2(h * 0.4, h), c + Vector2(-h * 0.4, h),
					c + Vector2(-h * 0.4, 0.0), c + Vector2(-h, 0.0)])
			_overlay.draw_colored_polygon(arrow, ink)
			_overlay.draw_polyline(arrow + PackedVector2Array([arrow[0]]), Palette.OUTLINE, 1.5, true)
