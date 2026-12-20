class_name CompletionBar
extends Control
## Completion bar (P4-6): how close the player is to 100 % (GameState.completion(): every
## creature unlocked and rainbow, every skill node at max rank). A drawn bar with the
## percentage on it. The arena HUD shows it in the special area. It reads GameState again
## whenever a creature is unlocked or turns rainbow, a skill is bought or a game is loaded.

const BAR_SIZE := Vector2(360.0, 22.0)
const FONT_SIZE := 15
const CORNER := 6

## The fraction shown (0 to 1).
var value: float = 0.0


func _ready() -> void:
	custom_minimum_size = BAR_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	EventBus.creature_unlocked.connect(_on_changed)
	EventBus.creature_became_rainbow.connect(_on_changed)
	EventBus.skill_bought.connect(_on_skill_bought)
	EventBus.game_loaded.connect(refresh)
	refresh()


## Reads the completion from GameState and redraws.
func refresh() -> void:
	value = clampf(GameState.completion(), 0.0, 1.0)
	queue_redraw()


## The text on the bar, e.g. "Completion 42.3 %". Rounds down, so it says 100 % only at 100 %.
func label_text() -> String:
	return "Completion %.1f %%" % (floorf(value * 1000.0) / 10.0)


## True when the bar shows 100 %.
func is_done() -> bool:
	return value >= 1.0


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	_draw_box(rect, Palette.UI_XP_TROUGH)
	if value > 0.0:
		var fill := rect
		fill.size.x = rect.size.x * value
		_draw_box(fill, Palette.COMPLETION_DONE if is_done() else Palette.COMPLETION_FILL)
	var outline := StyleBoxFlat.new()
	outline.draw_center = false
	outline.border_color = Palette.OUTLINE
	outline.set_border_width_all(int(Palette.OUTLINE_WIDTH))
	outline.set_corner_radius_all(CORNER)
	draw_style_box(outline, rect)
	var font := ThemeDB.fallback_font
	var text := label_text()
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
	var baseline := Vector2((size.x - text_size.x) / 2.0,
			(size.y + font.get_ascent(FONT_SIZE) - font.get_descent(FONT_SIZE)) / 2.0)
	draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE,
			int(Palette.OUTLINE_WIDTH) * 2, Palette.OUTLINE)
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Palette.UI_TEXT)


func _draw_box(rect: Rect2, color: Color) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(CORNER)
	draw_style_box(style, rect)


func _on_changed(_creature_id: StringName) -> void:
	refresh()


func _on_skill_bought(_skill_id: StringName, _rank: int) -> void:
	refresh()
