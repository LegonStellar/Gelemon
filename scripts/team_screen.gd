class_name TeamScreen
extends Control
## Team screen: the collection grid (every creature, locked ones as "?"), the team slots, and
## drag and drop between them. Team changes go through GameState.set_team_slot. The screen flow
## (opening from the skill tree, reloading the arena on close) is P3-5; this screen only emits
## close_requested.

## The player pressed the X button or the ui_cancel action.
signal close_requested

const MARGIN := 24
const GAP := 8
const TITLE_FONT_SIZE := 24

var _slots: Array[TeamCard] = []
var _cards: Dictionary[StringName, TeamCard] = {}
var _slot_row: HBoxContainer
var _grid: HFlowContainer
var _collection_panel: PanelContainer
var _count_label: Label
var _hint_label: Label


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
	var title := _label("Team", TITLE_FONT_SIZE, Palette.UI_ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var back := Button.new()
	back.text = "X"
	back.tooltip_text = "Close (Esc)"
	back.pressed.connect(func() -> void: close_requested.emit())
	header.add_child(back)

	_hint_label = _label("Drag a creature onto a slot. Drag a member back to the collection to remove it.", 0, Palette.UI_TEXT_DIM)
	root.add_child(_hint_label)

	_slot_row = HBoxContainer.new()
	_slot_row.add_theme_constant_override("separation", GAP)
	root.add_child(_slot_row)
	for i in GameState.MAX_TEAM_SLOTS:
		var card := TeamCard.new()
		card.kind = TeamCard.Kind.SLOT
		card.slot_index = i
		card.creature_dropped.connect(_on_dropped.bind(i))
		_slot_row.add_child(card)
		_slots.append(card)

	_count_label = _label("", 0, Palette.UI_TEXT)
	root.add_child(_count_label)

	_collection_panel = PanelContainer.new()
	_collection_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.UI_PANEL
	style.border_color = Palette.OUTLINE
	style.set_border_width_all(int(Palette.OUTLINE_WIDTH))
	style.set_content_margin_all(GAP)
	_collection_panel.add_theme_stylebox_override("panel", style)
	_collection_panel.set_drag_forwarding(Callable(), _can_remove, _remove_dropped)
	root.add_child(_collection_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_collection_panel.add_child(scroll)
	_grid = HFlowContainer.new()
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", GAP)
	_grid.add_theme_constant_override("v_separation", GAP)
	_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(_grid)
	_build_collection()

	for sig in [EventBus.team_changed, EventBus.game_loaded]:
		sig.connect(refresh)
	for sig in [EventBus.creature_unlocked, EventBus.creature_became_rainbow]:
		sig.connect(func(_id: StringName) -> void: refresh())
	EventBus.creature_leveled.connect(func(_id: StringName, _lv: int) -> void: refresh())
	refresh()


## Creature ids in collection order: by area, then tier, then name.
func collection_order() -> Array[StringName]:
	var defs: Array[CreatureDef] = []
	defs.assign(Content.creatures.values())
	defs.sort_custom(func(a: CreatureDef, b: CreatureDef) -> bool:
		if a.area_id != b.area_id:
			var area_a := Content.area(a.area_id)
			var area_b := Content.area(b.area_id)
			if area_a != null and area_b != null and area_a.order != area_b.order:
				return area_a.order < area_b.order
			return String(a.area_id) < String(b.area_id)
		if a.tier != b.tier:
			return a.tier < b.tier
		return a.display_name < b.display_name)
	var ids: Array[StringName] = []
	for def in defs:
		ids.append(def.id)
	return ids


## Redraws every card from GameState.
func refresh() -> void:
	for i in _slots.size():
		var card := _slots[i]
		card.locked_slot = i >= GameState.team_slots
		var id: StringName = &"" if card.locked_slot else GameState.team[i]
		card.show_creature(id)
		card.tooltip_text = card.tooltip_for()
	var unlocked := 0
	for id in _cards:
		var card := _cards[id]
		card.show_creature(id)
		card.tooltip_text = card.tooltip_for()
		if GameState.is_unlocked(id):
			unlocked += 1
	_count_label.text = "Collection  %d / %d" % [unlocked, _cards.size()]


## Handles a creature dropped on slot `target`. A member dragged from another slot swaps
## places with whatever the target held. Returns true if the team changed.
func place_in_slot(creature_id: StringName, from_slot: int, target: int) -> bool:
	if target < 0 or target >= GameState.team_slots or not GameState.is_unlocked(creature_id):
		return false
	if from_slot < 0:
		# Already on the team: treat it as a drag from its current slot, so the occupant swaps in.
		from_slot = GameState.team.find(creature_id)
	var displaced: StringName = GameState.team[target]
	if displaced == creature_id:
		return false
	if not GameState.set_team_slot(target, creature_id):
		return false
	if from_slot >= 0 and from_slot < GameState.team_slots and displaced != &"":
		GameState.set_team_slot(from_slot, displaced)
	return true


## Empties a slot. The last team member cannot be removed. Returns true if it was removed.
func remove_from_slot(slot: int) -> bool:
	if slot < 0 or slot >= GameState.team_slots or GameState.team[slot] == &"":
		return false
	if GameState.team_members().size() <= 1:
		return false
	return GameState.set_team_slot(slot, &"")


func _on_dropped(creature_id: StringName, from_slot: int, target: int) -> void:
	place_in_slot(creature_id, from_slot, target)


func _on_collection_dropped(_creature_id: StringName, from_slot: int) -> void:
	remove_from_slot(from_slot)


func _can_remove(_at: Vector2, data: Variant) -> bool:
	return TeamCard.is_valid_drag(data) and data.from_slot >= 0


func _remove_dropped(_at: Vector2, data: Variant) -> void:
	remove_from_slot(data.from_slot)


func _build_collection() -> void:
	for id in collection_order():
		var card := TeamCard.new()
		card.kind = TeamCard.Kind.COLLECTION
		card.creature_dropped.connect(_on_collection_dropped)
		_grid.add_child(card)
		_cards[id] = card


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
