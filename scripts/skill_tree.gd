class_name SkillTree
extends Control
## Skill tree screen: the pan/zoom canvas, a hover tooltip, and a buy panel for the selected node.
## P3-5 adds the screen buttons: X (top right, or Esc) closes it, and the bottom-right row opens
## the team screen and the settings. The screen flow (Main) acts on the signals below.

## The player pressed the X button or the ui_cancel action.
signal close_requested
## The player pressed the Team button.
signal team_requested
## The player pressed the settings cog.
signal settings_requested

const TOOLTIP_OFFSET := Vector2(18, 18)
const PANEL_MARGIN := 16.0
const PANEL_WIDTH := 320.0
const TOOLTIP_WIDTH := 280.0

var _canvas: SkillTreeCanvas
var _tooltip: PanelContainer
var _tooltip_label: Label
var _buy_panel: PanelContainer
var _buy_title: Label
var _buy_info: Label
var _buy_button: Button
var _materials_label: Label
var _close_button: Button
## Bottom-right row with the Team button and the settings cog; the buy panel sits above it.
var _nav_row: HBoxContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas = SkillTreeCanvas.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_canvas)
	_canvas.node_selected.connect(func(_id: StringName) -> void: _refresh())
	_canvas.node_hovered.connect(_on_hovered)

	_materials_label = Label.new()
	_materials_label.position = Vector2(PANEL_MARGIN, PANEL_MARGIN)
	_materials_label.add_theme_color_override("font_color", Palette.UI_TEXT)
	_materials_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_materials_label)

	_close_button = Button.new()
	_close_button.text = "X"
	_close_button.tooltip_text = "Back to the arena (Esc)"
	_close_button.pressed.connect(func() -> void: close_requested.emit())
	add_child(_close_button)
	_close_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, int(PANEL_MARGIN))
	_close_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN

	_nav_row = HBoxContainer.new()
	_nav_row.add_theme_constant_override("separation", int(PANEL_MARGIN / 2.0))
	_nav_row.add_child(_nav_button("Team", "Manage your team", team_requested))
	var cog := CogButton.new()
	cog.pressed.connect(func() -> void: settings_requested.emit())
	_nav_row.add_child(cog)
	add_child(_nav_row)
	_nav_row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, int(PANEL_MARGIN))
	_nav_row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_nav_row.grow_vertical = Control.GROW_DIRECTION_BEGIN

	_tooltip = _make_panel(TOOLTIP_WIDTH)
	_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_label = Label.new()
	_tooltip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tooltip_label.custom_minimum_size.x = TOOLTIP_WIDTH
	_tooltip_label.add_theme_color_override("font_color", Palette.UI_TEXT)
	_tooltip.get_child(0).add_child(_tooltip_label)
	_tooltip.visible = false

	_buy_panel = _make_panel(PANEL_WIDTH)
	var box: VBoxContainer = _buy_panel.get_child(0)
	_buy_title = Label.new()
	_buy_title.add_theme_color_override("font_color", Palette.UI_ACCENT)
	_buy_info = Label.new()
	_buy_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_buy_info.custom_minimum_size.x = PANEL_WIDTH
	_buy_info.add_theme_color_override("font_color", Palette.UI_TEXT)
	_buy_button = Button.new()
	_buy_button.pressed.connect(_on_buy_pressed)
	box.add_child(_buy_title)
	box.add_child(_buy_info)
	box.add_child(_buy_button)
	_buy_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_buy_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_place_buy_panel()
	# The tooltip must draw above the buy panel.
	_tooltip.move_to_front()

	for sig in [EventBus.skill_bought, EventBus.material_gained]:
		sig.connect(func(_a: Variant, _b: Variant) -> void: _refresh())
	EventBus.game_loaded.connect(_refresh)
	EventBus.area_changed.connect(func(_area: StringName) -> void: reset_view_state())
	_refresh()


## Clears the selection and refreshes; used when progress is replaced (new game).
func reset_view_state() -> void:
	_canvas.selected = &""
	_refresh()


## Text of the hover tooltip and buy panel for one node.
func describe(def: SkillNodeDef) -> String:
	var rank := GameState.skill_rank(def.id)
	var lines: Array[String] = [def.description, "Rank %d / %d" % [rank, def.max_rank]]
	if rank < def.max_rank:
		var mat := Content.material(def.cost_material)
		var mat_name := mat.display_name if mat else String(def.cost_material)
		lines.append("Cost: %s %s" % [NumberFormat.short(def.cost_at(rank)), mat_name])
	else:
		lines.append("Max rank")
	for pre in def.prerequisites:
		if GameState.skill_rank(pre) < 1:
			var pre_def := Content.skill(pre)
			lines.append("Requires: %s" % (pre_def.display_name if pre_def else String(pre)))
	return "\n".join(lines)


func _make_panel(min_width: float) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.UI_PANEL
	style.border_color = Palette.OUTLINE
	style.set_border_width_all(int(Palette.OUTLINE_WIDTH))
	style.set_content_margin_all(10.0)
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size.x = min_width
	panel.add_child(VBoxContainer.new())
	add_child(panel)
	return panel


## Pins the buy panel to the bottom-right corner at its minimum size, just above the
## Team / settings button row.
func _place_buy_panel() -> void:
	_buy_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, int(PANEL_MARGIN))
	var lift := _nav_row.get_combined_minimum_size().y + PANEL_MARGIN
	_buy_panel.offset_top -= lift
	_buy_panel.offset_bottom -= lift


func _nav_button(text: String, tooltip: String, sig: Signal) -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tooltip
	button.pressed.connect(func() -> void: sig.emit())
	return button


func _unhandled_input(event: InputEvent) -> void:
	# Hidden while the team or area screen is open on top: Esc belongs to that screen then.
	if is_visible_in_tree() and event.is_action_pressed(&"ui_cancel"):
		close_requested.emit()
		get_viewport().set_input_as_handled()


func _on_hovered(id: StringName) -> void:
	var def := Content.skill(id)
	if def == null:
		_tooltip.visible = false
		return
	_tooltip_label.text = "%s\n%s" % [def.display_name, describe(def)]
	_tooltip_label.custom_minimum_size.x = TOOLTIP_WIDTH
	_tooltip_label.size.x = TOOLTIP_WIDTH
	_tooltip.visible = true
	_fit_tooltip()
	_fit_tooltip.call_deferred()


func _fit_tooltip() -> void:
	_tooltip.reset_size()
	_place_tooltip()


func _place_tooltip() -> void:
	var pos := get_local_mouse_position() + TOOLTIP_OFFSET
	pos.x = minf(pos.x, size.x - _tooltip.size.x)
	pos.y = minf(pos.y, size.y - _tooltip.size.y)
	_tooltip.position = pos


func _process(_delta: float) -> void:
	if _tooltip.visible:
		_place_tooltip()


func _on_buy_pressed() -> void:
	GameState.buy_skill(_canvas.selected)


func _refresh() -> void:
	var parts: Array[String] = []
	for id in Content.materials:
		var def: MaterialDef = Content.materials[id]
		var count := GameState.material_count(id)
		if count > 0:
			parts.append("%s: %s" % [def.display_name, NumberFormat.short(count)])
	_materials_label.text = "  ".join(parts) if not parts.is_empty() else "No materials yet"
	var def := Content.skill(_canvas.selected)
	_buy_panel.visible = def != null
	if def == null:
		return
	_buy_title.text = def.display_name
	_buy_info.text = describe(def)
	var maxed := GameState.skill_rank(def.id) >= def.max_rank
	_buy_button.text = "Maxed" if maxed else "Buy"
	_buy_button.disabled = not GameState.can_buy_skill(def.id)
	_place_buy_panel()
	if _tooltip.visible:
		_on_hovered(_canvas.hovered)
