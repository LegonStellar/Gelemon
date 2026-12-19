class_name AreaSelect
extends Control
## Area select screen: one card per area with its difficulty and lock state. Unlocked areas
## can be entered (GameState.travel_to); locked ones show which skill node unlocks them.
## The screen flow (opening it, returning to the arena) is P3-5; this screen only emits signals.

## The player pressed the X button or the ui_cancel action.
signal close_requested
## The player travelled to an area (GameState.current_area has already changed).
signal area_chosen(area_id: StringName)

const MARGIN := 24
const GAP := 8
const TITLE_FONT_SIZE := 24
const NAME_FONT_SIZE := 18
const CARD_MIN_SIZE := Vector2(0, 72)

var _rows: Dictionary[StringName, Dictionary] = {}
var _list: VBoxContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Palette.UI_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, MARGIN)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", GAP * 2)
	margin.add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)
	var title := _label("Areas", TITLE_FONT_SIZE, Palette.UI_ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var back := Button.new()
	back.text = "X"
	back.tooltip_text = "Close (Esc)"
	back.pressed.connect(func() -> void: close_requested.emit())
	header.add_child(back)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", GAP)
	scroll.add_child(_list)
	for area in Content.areas_in_order():
		_build_row(area)

	EventBus.area_unlocked.connect(func(_id: StringName) -> void: refresh())
	EventBus.area_changed.connect(func(_id: StringName) -> void: refresh())
	EventBus.game_loaded.connect(refresh)
	refresh()


## Short difficulty text, e.g. "Enemy HP x2.2".
static func difficulty_text(area: AreaDef) -> String:
	return "Enemy HP x%s" % NumberFormat.short(area.difficulty)


## Status text for an area: "Current", "Unlocked", or "Locked - unlocked by <skill>".
static func status_text(area: AreaDef) -> String:
	if GameState.current_area == area.id:
		return "Current"
	if GameState.unlocked_areas.has(area.id):
		return "Unlocked"
	var skill := Content.skill(area.unlock_skill_id)
	if skill == null:
		return "Locked"
	return "Locked - unlocked by skill: %s" % skill.display_name


## Tries to travel to an area. Returns false (and does nothing) if it is locked.
func choose_area(area_id: StringName) -> bool:
	if not GameState.travel_to(area_id):
		return false
	area_chosen.emit(area_id)
	return true


## Redraws every row from GameState.
func refresh() -> void:
	for id in _rows:
		var area := Content.area(id)
		var row := _rows[id]
		var unlocked := GameState.unlocked_areas.has(id)
		var is_current := GameState.current_area == id
		(row.status as Label).text = status_text(area)
		(row.status as Label).add_theme_color_override("font_color",
				Palette.UI_ACCENT if is_current else (Palette.UI_GOOD if unlocked else Palette.UI_BAD))
		(row.name as Label).add_theme_color_override("font_color",
				Palette.UI_TEXT if unlocked else Palette.UI_TEXT_DIM)
		var button := row.button as Button
		button.disabled = not unlocked or is_current
		button.text = "Here" if is_current else "Go"
		(row.panel as PanelContainer).modulate = Color.WHITE if unlocked else Color(1, 1, 1, 0.6)


func _build_row(area: AreaDef) -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = CARD_MIN_SIZE
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.UI_PANEL
	style.border_color = Palette.shade(area.tile_ramp, 1)
	style.set_border_width_all(int(Palette.OUTLINE_WIDTH))
	style.set_content_margin_all(GAP)
	panel.add_theme_stylebox_override("panel", style)
	_list.add_child(panel)
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", GAP * 2)
	panel.add_child(box)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(info)
	var name_label := _label(area.display_name, NAME_FONT_SIZE, Palette.UI_TEXT)
	info.add_child(name_label)
	info.add_child(_label("%s   |   %s" % [difficulty_text(area), _creature_text(area)], 0, Palette.UI_TEXT_DIM))
	var status := _label("", 0, Palette.UI_TEXT)
	info.add_child(status)
	var button := Button.new()
	button.pressed.connect(func() -> void: choose_area(area.id))
	box.add_child(button)
	_rows[area.id] = {"panel": panel, "name": name_label, "status": status, "button": button}


func _creature_text(area: AreaDef) -> String:
	if area.is_special:
		return "Every creature"
	return "%d creatures" % area.creature_ids.size()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		close_requested.emit()
		get_viewport().set_input_as_handled()


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", color)
	if font_size > 0:
		label.add_theme_font_size_override("font_size", font_size)
	return label
