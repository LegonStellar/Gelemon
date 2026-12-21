class_name SkillTree
extends Control
## Skill tree screen: the pan/zoom canvas, a hover tooltip, and click-to-buy.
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
const TOOLTIP_WIDTH := 280.0
const GRID_COLUMNS := 3
const GRID_SEPARATION := 14
const ICON_BOX := 24.0
## Padding and corner radius of the panel behind the material grid.
const GRID_PADDING := 8.0
const GRID_CORNER := 8

var _canvas: SkillTreeCanvas
var _tooltip: PanelContainer
var _tooltip_label: Label
var _tooltip_cost_row: HBoxContainer
var _tooltip_cost_label: Label
var _tooltip_cost_icon: Control
var _tooltip_extra_label: Label
## Corner grid of material squares, one row per area with collected materials.
var _grid: GridContainer
## Panel behind the grid.
var _grid_panel: PanelContainer
var _close_button: Button
## Bottom-right row with the Team button and the settings cog.
var _nav_row: HBoxContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas = SkillTreeCanvas.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_canvas)
	_canvas.node_clicked.connect(_on_node_clicked)
	_canvas.node_hovered.connect(_on_hovered)

	# P5-5: the grid sits on a see-through panel, so its numbers stay readable over the nodes
	# and their names (they used to be drawn straight over them). Hidden while it is empty.
	_grid_panel = PanelContainer.new()
	var grid_style := StyleBoxFlat.new()
	grid_style.bg_color = Palette.UI_PANEL_ALPHA
	grid_style.set_corner_radius_all(GRID_CORNER)
	grid_style.set_content_margin_all(GRID_PADDING)
	_grid_panel.add_theme_stylebox_override("panel", grid_style)
	_grid_panel.position = Vector2(PANEL_MARGIN, PANEL_MARGIN)
	_grid_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_grid_panel)
	_grid = GridContainer.new()
	_grid.columns = GRID_COLUMNS
	_grid.add_theme_constant_override("h_separation", GRID_SEPARATION)
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid_panel.add_child(_grid)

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
	_tooltip_cost_row = HBoxContainer.new()
	_tooltip_cost_label = _plain_label()
	_tooltip_cost_row.add_child(_tooltip_cost_label)
	_tooltip_cost_icon = _icon_holder(null)
	_tooltip_cost_row.add_child(_tooltip_cost_icon)
	_tooltip.get_child(0).add_child(_tooltip_cost_row)
	_tooltip_extra_label = _plain_label()
	_tooltip_extra_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tooltip_extra_label.custom_minimum_size.x = TOOLTIP_WIDTH
	_tooltip.get_child(0).add_child(_tooltip_extra_label)
	_tooltip.visible = false
	# P5-9: the tooltip can land on the screen buttons. Keep it (and everything in it) out of
	# mouse picking, and put it before the X button and the nav row in the tree, so the buttons
	# draw above it and take the click.
	_ignore_mouse(_tooltip)
	move_child(_tooltip, _close_button.get_index())

	for sig in [EventBus.skill_bought, EventBus.material_gained]:
		sig.connect(func(_a: Variant, _b: Variant) -> void: _refresh())
	EventBus.game_loaded.connect(_refresh)
	_refresh()


## Text of the hover tooltip for one node. The cost shows no material name: the tooltip
## draws the material's icon after it.
func describe(def: SkillNodeDef) -> String:
	var parts := _tooltip_parts(def)
	var lines: Array[String] = [parts.head]
	if parts.cost != "":
		lines.append(parts.cost)
	if parts.extra != "":
		lines.append(parts.extra)
	return "\n".join(lines)


func _tooltip_parts(def: SkillNodeDef) -> Dictionary:
	var rank := GameState.skill_rank(def.id)
	var head := "%s\nRank %d / %d" % [def.description, rank, def.max_rank]
	var cost := ""
	var extra: Array[String] = []
	if rank < def.max_rank:
		cost = "Cost: %s" % NumberFormat.short(def.cost_at(rank))
	else:
		head += "\nMax rank"
	var mix := rarity_mix_text(def)
	if mix != "":
		extra.append(mix)
	for pre in def.prerequisites:
		if GameState.skill_rank(pre) < 1:
			var pre_def := Content.skill(pre)
			extra.append("Requires: %s" % (pre_def.display_name if pre_def else String(pre)))
	return {"head": head, "cost": cost, "extra": "\n".join(extra)}


## Tooltip line for a node with a RARITY_SHIFT effect (P4-14): the spawn mix (common /
## uncommon / rare, in %) right now. Empty for any other node.
func rarity_mix_text(def: SkillNodeDef) -> String:
	for effect in def.effects:
		if effect.kind == SkillEffect.Kind.RARITY_SHIFT:
			var weights := Stats.spawn_tier_weights()
			var total := 0.0
			for w in weights:
				total += w
			var parts: PackedStringArray = []
			for w in weights:
				parts.append(str(roundi(100.0 * w / total)) if total > 0.0 else "0")
			return "Spawn mix now: %s (common/uncommon/rare)" % "/".join(parts)
	return ""


func _plain_label() -> Label:
	var label := Label.new()
	label.add_theme_color_override("font_color", Palette.UI_TEXT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## A fixed-size box with a MaterialView centred in it.
func _icon_holder(def: MaterialDef) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2.ONE * ICON_BOX
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := MaterialView.new()
	icon.material_def = def
	icon.position = holder.custom_minimum_size / 2.0
	holder.add_child(icon)
	return holder


func _set_icon(holder: Control, def: MaterialDef) -> void:
	(holder.get_child(0) as MaterialView).material_def = def


## Material ids shown in the grid, row by row: every material of an area (in tier order)
## once any of that area's materials has been collected (a key in GameState.materials).
func grid_material_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for area in Content.areas_in_order():
		var collected := false
		for id in area.material_ids:
			collected = collected or GameState.materials.has(id)
		if collected:
			ids.append_array(area.material_ids)
	return ids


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


## Sets `control` and every control under it to MOUSE_FILTER_IGNORE.
func _ignore_mouse(control: Control) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in control.get_children():
		if child is Control:
			_ignore_mouse(child)


## True while the cursor is over the X button or the nav row (the screen buttons).
func is_mouse_over_buttons() -> bool:
	return buttons_contain(get_global_mouse_position())


## True if `global_point` lies on the X button or the nav row.
func buttons_contain(global_point: Vector2) -> bool:
	for control: Control in [_close_button, _nav_row]:
		if control.visible and control.get_global_rect().has_point(global_point):
			return true
	return false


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
	if def == null or is_mouse_over_buttons():
		_tooltip.visible = false
		return
	var parts := _tooltip_parts(def)
	_tooltip_label.text = "%s\n%s" % [def.display_name, parts.head]
	_tooltip_cost_row.visible = parts.cost != ""
	_tooltip_cost_label.text = parts.cost
	_set_icon(_tooltip_cost_icon, Content.material(def.cost_material))
	_tooltip_extra_label.visible = parts.extra != ""
	_tooltip_extra_label.text = parts.extra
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
	if _canvas.hovered == &"":
		return
	# P5-9: no stale node tooltip over a screen button; it comes back when the cursor leaves
	# the button while the node is still hovered.
	if is_mouse_over_buttons():
		_tooltip.visible = false
	elif not _tooltip.visible:
		_on_hovered(_canvas.hovered)
	else:
		_place_tooltip()


## A click on a node buys one rank, or blinks the node red when it cannot be bought.
func _on_node_clicked(id: StringName) -> void:
	if not GameState.buy_skill(id):
		_canvas.blink(id)


func _refresh() -> void:
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	for id in grid_material_ids():
		var square := HBoxContainer.new()
		square.mouse_filter = Control.MOUSE_FILTER_IGNORE
		square.add_child(_icon_holder(Content.material(id)))
		var label := _plain_label()
		label.text = ": %s" % NumberFormat.short(GameState.material_count(id))
		square.add_child(label)
		_grid.add_child(square)
	_grid_panel.visible = _grid.get_child_count() > 0
	# Shrink the panel to the grid (it never shrinks by itself when rows go away).
	_grid_panel.reset_size()
	if _tooltip.visible:
		_on_hovered(_canvas.hovered)
