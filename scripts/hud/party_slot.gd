class_name PartySlot
extends Control
## One square of the party HUD: a small CreatureView, the attack style icon at the top right
## and an XP bar with the level at the bottom. Reads level and XP from GameState.

const SLOT_SIZE := 72.0
const MARGIN := 4.0
const BAR_HEIGHT := 16.0
const CORNER := 6.0
const VIEW_CENTER := Vector2(36.0, 28.0)
## A creature is scaled so its drawn radius fits this many pixels.
const VIEW_FIT_RADIUS := 24.0
const ICON_SIZE := 14.0
const FONT_SIZE := 13

var creature_id: StringName = &""
var _view: CreatureView


func _init() -> void:
	custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view = CreatureView.new()
	_view.position = VIEW_CENTER
	add_child(_view)


## Shows a creature; reads its level, XP and rainbow state from GameState.
func show_creature(id: StringName) -> void:
	creature_id = id
	var def := Content.creature(id)
	_view.creature = def
	_view.rainbow = GameState.is_rainbow(id)
	var fit := 1.0
	if def != null and def.recipe != null:
		fit = minf(1.0, VIEW_FIT_RADIUS / (CreatureView.BASE_RADIUS * def.recipe.size))
	_view.scale = Vector2(fit, fit)
	queue_redraw()


## Fraction of the XP bar that is filled: 1.0 at the level cap.
func xp_fraction() -> float:
	var level := GameState.level_of(creature_id)
	if level >= StatMath.MAX_LEVEL:
		return 1.0
	var entry: Dictionary = GameState.creatures.get(creature_id, {})
	return clampf(float(entry.get("xp", 0.0)) / StatMath.xp_to_next(level), 0.0, 1.0)


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, Vector2(SLOT_SIZE, SLOT_SIZE))
	_draw_rounded(rect, Palette.UI_PANEL)
	var def := Content.creature(creature_id)
	if def != null:
		_draw_style_icon(def.attack_style, Vector2(SLOT_SIZE - MARGIN - ICON_SIZE / 2.0, MARGIN + ICON_SIZE / 2.0))
	_draw_bar()
	draw_rect(rect, Palette.OUTLINE, false, Palette.OUTLINE_WIDTH)


func _draw_rounded(rect: Rect2, color: Color) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(int(CORNER))
	draw_style_box(style, rect)


func _draw_bar() -> void:
	var level := GameState.level_of(creature_id)
	var bar := Rect2(MARGIN, SLOT_SIZE - MARGIN - BAR_HEIGHT, SLOT_SIZE - MARGIN * 2.0, BAR_HEIGHT)
	var maxed := level >= StatMath.MAX_LEVEL
	draw_rect(bar, Palette.UI_XP_TROUGH)
	var fill := bar
	fill.size.x = bar.size.x * xp_fraction()
	draw_rect(fill, Palette.UI_XP_MAX if maxed else Palette.UI_XP_FILL)
	draw_rect(bar, Palette.OUTLINE, false, Palette.OUTLINE_WIDTH)
	var font := ThemeDB.fallback_font
	var text := str(level)
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
	var pos := Vector2(bar.position.x + (bar.size.x - text_size.x) / 2.0,
			bar.position.y + (bar.size.y + font.get_ascent(FONT_SIZE) - font.get_descent(FONT_SIZE)) / 2.0)
	# Outlined text stays readable over both the green fill and the dark trough.
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 4, Palette.OUTLINE)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Palette.UI_TEXT)


## One small icon per attack style, centred on `c`: SINGLE a dot, SPREAD a fan of three dots,
## PULSE a ring, BUFF an up arrow.
func _draw_style_icon(style: CreatureDef.AttackStyle, c: Vector2) -> void:
	var h := ICON_SIZE / 2.0
	var ink := Palette.UI_ACCENT
	match style:
		CreatureDef.AttackStyle.SINGLE:
			draw_circle(c, h * 0.55, Palette.OUTLINE)
			draw_circle(c, h * 0.4, ink)
		CreatureDef.AttackStyle.SPREAD:
			for offset in [Vector2(0.0, -h * 0.5), Vector2(-h * 0.7, h * 0.5), Vector2(h * 0.7, h * 0.5)]:
				draw_circle(c + offset, h * 0.4, Palette.OUTLINE)
				draw_circle(c + offset, h * 0.28, ink)
		CreatureDef.AttackStyle.PULSE:
			draw_arc(c, h * 0.75, 0.0, TAU, 24, Palette.OUTLINE, 4.0, true)
			draw_arc(c, h * 0.75, 0.0, TAU, 24, ink, 2.0, true)
		CreatureDef.AttackStyle.BUFF:
			var arrow := PackedVector2Array([c + Vector2(0.0, -h), c + Vector2(h, 0.0),
					c + Vector2(h * 0.4, 0.0), c + Vector2(h * 0.4, h), c + Vector2(-h * 0.4, h),
					c + Vector2(-h * 0.4, 0.0), c + Vector2(-h, 0.0)])
			draw_colored_polygon(arrow, ink)
			draw_polyline(arrow + PackedVector2Array([arrow[0]]), Palette.OUTLINE, 1.5, true)
