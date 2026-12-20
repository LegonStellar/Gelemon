class_name EndingScreen
extends Control
## Ending screen (P4-6), shown over the game when the player reaches 100 % (EventBus
## game_completed). It dims the screen, celebrates with every creature drawn rainbow, one row
## per area, and has a "Keep playing" button: the game goes on after it (DESIGN.md, Ending and
## 100 %). The screen only emits `closed`; Main shows and removes it.

## The player pressed "Keep playing" or the ui_cancel action.
signal closed

const PADDING := 28.0
const GAP := 12
const CORNER := 12
const TITLE_FONT_SIZE := 44
const TEXT_FONT_SIZE := 18
const TEXT_WIDTH := 520.0
## Side of the square cell each creature is drawn in.
const CELL := 60.0
const CREATURE_SCALE := 0.8
const TITLE_TEXT := "100 %"
const BODY_TEXT := "Every creature found, every creature rainbow, every skill at its last rank. The Prism Rift is yours. Thank you for playing!"
const BUTTON_TEXT := "Keep playing"

var _button: Button
var _views: Array[CreatureView] = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Palette.UI_PANEL_ALPHA
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.UI_PANEL
	style.border_color = Palette.UI_ACCENT
	style.set_border_width_all(int(Palette.OUTLINE_WIDTH) * 2)
	style.set_corner_radius_all(CORNER)
	style.set_content_margin_all(PADDING)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", GAP)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(box)

	var title := _label(TITLE_TEXT, Palette.UI_ACCENT, TITLE_FONT_SIZE)
	box.add_child(title)
	var body := _label(BODY_TEXT, Palette.UI_TEXT, TEXT_FONT_SIZE)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size.x = TEXT_WIDTH
	box.add_child(body)
	box.add_child(_creature_grid())

	_button = Button.new()
	_button.text = BUTTON_TEXT
	_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_button.pressed.connect(func() -> void: closed.emit())
	box.add_child(_button)


## The "Keep playing" button.
func keep_playing_button() -> Button:
	return _button


## The creatures drawn on the screen, one per creature, all rainbow.
func creature_views() -> Array[CreatureView]:
	return _views


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		closed.emit()
		get_viewport().set_input_as_handled()


## One row per main area (area order), each creature of it drawn rainbow.
func _creature_grid() -> Control:
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 0)
	rows.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for area in Content.areas_in_order():
		if area.creature_ids.is_empty():
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		for creature_id in area.creature_ids:
			var def := Content.creature(creature_id)
			if def == null:
				continue
			var cell := Control.new()
			cell.custom_minimum_size = Vector2.ONE * CELL
			cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cell.tooltip_text = def.display_name
			var view := CreatureView.new()
			view.creature = def
			view.rainbow = true
			view.scale = Vector2.ONE * CREATURE_SCALE
			view.position = Vector2.ONE * CELL / 2.0
			cell.add_child(view)
			row.add_child(cell)
			_views.append(view)
		rows.add_child(row)
	return rows


func _label(text: String, color: Color, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	return label
