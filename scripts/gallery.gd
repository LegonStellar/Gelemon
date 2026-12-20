class_name Gallery
extends Control
## TEMPORARY debug screen: every creature and every material icon, grouped by area, drawn with
## CreatureView and MaterialView. Not linked from the game; open it with
## `"$GODOT_BIN" --path . res://scenes/gallery/gallery.tscn`. Delete when no longer needed.

const MARGIN := 24
const GAP := 12
const TITLE_FONT_SIZE := 24
const SECTION_FONT_SIZE := 18
const NAME_FONT_SIZE := 12
const CREATURE_CELL := Vector2(130.0, 140.0)
const MATERIAL_CELL := Vector2(100.0, 90.0)
const MATERIAL_SCALE := 3.0
## Label height at the bottom of every cell.
const NAME_HEIGHT := 20.0
const CORNER_RADIUS := 6

var _creature_views: Array[CreatureView] = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Palette.UI_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, MARGIN)
	add_child(margin)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", GAP)
	margin.add_child(outer)

	var header := HBoxContainer.new()
	outer.add_child(header)
	var title := _label("Gallery (%d creatures, %d materials)" % [Content.creatures.size(),
			Content.materials.size()], TITLE_FONT_SIZE, Palette.UI_ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var rainbow := CheckButton.new()
	rainbow.text = "Rainbow"
	rainbow.toggled.connect(_set_rainbow)
	header.add_child(rainbow)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", GAP)
	scroll.add_child(list)

	var shown_creatures: Dictionary[StringName, bool] = {}
	var shown_materials: Dictionary[StringName, bool] = {}
	for area in Content.areas_in_order():
		var creatures: Array[CreatureDef] = []
		for cid in area.creature_ids:
			var def := Content.creature(cid)
			if def != null:
				creatures.append(def)
				shown_creatures[cid] = true
		var materials: Array[MaterialDef] = []
		for mid in area.material_ids:
			var mat := Content.material(mid)
			if mat != null:
				materials.append(mat)
				shown_materials[mid] = true
		_add_section(list, area.display_name, creatures, materials)

	# Anything no area lists, so nothing is missed.
	var other_creatures: Array[CreatureDef] = []
	for def: CreatureDef in Content.creatures.values():
		if not shown_creatures.has(def.id):
			other_creatures.append(def)
	var other_materials: Array[MaterialDef] = []
	for mat: MaterialDef in Content.materials.values():
		if not shown_materials.has(mat.id):
			other_materials.append(mat)
	_add_section(list, "Not in any area", other_creatures, other_materials)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_tree().quit()


func _add_section(parent: Control, heading: String, creatures: Array[CreatureDef],
		materials: Array[MaterialDef]) -> void:
	if creatures.is_empty() and materials.is_empty():
		return
	parent.add_child(_label(heading, SECTION_FONT_SIZE, Palette.UI_TEXT))
	var creature_row := _flow(parent)
	for def in creatures:
		creature_row.add_child(_creature_cell(def))
	var material_row := _flow(parent)
	for mat in materials:
		material_row.add_child(_material_cell(mat))


func _flow(parent: Control) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", GAP)
	flow.add_theme_constant_override("v_separation", GAP)
	parent.add_child(flow)
	return flow


func _creature_cell(def: CreatureDef) -> Control:
	var cell := _cell(CREATURE_CELL, "%s\n%s" % [def.display_name, CreatureDef.Tier.keys()[def.tier]],
			Palette.rarity_color(def.tier))
	var view := CreatureView.new()
	view.creature = def
	# Centre the full drawing extent (body up, shadow down) above the name label.
	var r := CreatureView.body_radius(def)
	var drawn_height := r * (CreatureView.EXTENT_UP + CreatureView.EXTENT_DOWN)
	var free_height := CREATURE_CELL.y - NAME_HEIGHT * 2.0
	view.position = Vector2(CREATURE_CELL.x * 0.5,
			(free_height - drawn_height) * 0.5 + r * CreatureView.EXTENT_UP)
	cell.add_child(view)
	_creature_views.append(view)
	return cell


func _material_cell(mat: MaterialDef) -> Control:
	var cell := _cell(MATERIAL_CELL, mat.display_name, Palette.UI_TEXT_DIM)
	var view := MaterialView.new()
	view.material_def = mat
	view.scale = Vector2.ONE * MATERIAL_SCALE
	view.position = Vector2(MATERIAL_CELL.x * 0.5, (MATERIAL_CELL.y - NAME_HEIGHT) * 0.5)
	cell.add_child(view)
	return cell


func _cell(cell_size: Vector2, text: String, text_color: Color) -> Control:
	var cell := PanelContainer.new()
	cell.custom_minimum_size = cell_size
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.UI_PANEL
	style.set_corner_radius_all(CORNER_RADIUS)
	cell.add_theme_stylebox_override("panel", style)
	var name_label := _label(text, NAME_FONT_SIZE, text_color)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.size_flags_vertical = Control.SIZE_SHRINK_END
	cell.add_child(name_label)
	return cell


func _set_rainbow(on: bool) -> void:
	for view in _creature_views:
		view.rainbow = on


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label
