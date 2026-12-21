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
## P5-9: the hover stats pane is as wide as this many collection cards (with their gaps).
const STATS_PANE_CARDS := 6
## Height of the pane's contents, sized for the fullest case (a BUFF creature: name, three
## info lines, a heading and its boosts; or a rainbow attacker on the team). Contents beyond
## it are clipped, so the pane never grows.
const STATS_CONTENT_HEIGHT := 210.0
## Inner padding of the pane.
const STATS_PADDING := 10.0
const STATS_NAME_FONT_SIZE := 18
## Row labels of the stats pane, one per Stats.TEAM_STATS entry.
const STAT_LABELS: Dictionary[StringName, String] = {
	&"damage": "Damage",
	&"fire_rate": "Fire rate",
	&"attack_range": "Range",
	&"move_speed": "Speed",
}

var _slots: Array[TeamCard] = []
var _cards: Dictionary[StringName, TeamCard] = {}
var _slot_row: HBoxContainer
var _grid: HFlowContainer
var _collection_panel: PanelContainer
var _count_label: Label
var _hint_label: Label
## P5-9: top-right pane with the stats of the hovered creature, empty when none is hovered.
var _stats_pane: PanelContainer
var _stats_name: Label
var _stats_info: Label
var _stats_values: Label
## Square on the pane's left with the big view of the hovered creature.
var _stats_portrait: Control
var _stats_view: CreatureView
## True while the portrait shows the "?" face of an undiscovered creature.
var _stats_unknown: bool = false
var _scroll: ScrollContainer
## Card under the mouse, or null.
var _hovered_card: TeamCard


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

	# P5-9: the hint, slots and count on the left; the hover stats pane on the right, under the X.
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", GAP * 2)
	root.add_child(top)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", GAP * 2)
	top.add_child(left)
	_build_stats_pane()
	top.add_child(_stats_pane)

	_hint_label = _label("Drag a creature onto a slot. Drag a member back to the collection to remove it.", 0, Palette.UI_TEXT_DIM)
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_hint_label)

	_slot_row = HBoxContainer.new()
	_slot_row.add_theme_constant_override("separation", GAP)
	left.add_child(_slot_row)
	for i in GameState.MAX_TEAM_SLOTS:
		var card := TeamCard.new()
		card.kind = TeamCard.Kind.SLOT
		card.slot_index = i
		card.creature_dropped.connect(_on_dropped.bind(i))
		_watch_hover(card)
		_slot_row.add_child(card)
		_slots.append(card)

	_count_label = _label("", 0, Palette.UI_TEXT)
	left.add_child(_count_label)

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
	_scroll = scroll
	# P5-9: the wheel scrolls cards under a still cursor without any enter/exit event.
	scroll.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: recheck_hover())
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
	show_stats(_hovered_card)


## Size of the hover stats pane: STATS_PANE_CARDS cards wide, fixed height.
static func stats_pane_size() -> Vector2:
	var width := STATS_PANE_CARDS * TeamCard.SIZE + (STATS_PANE_CARDS - 1) * GAP
	return Vector2(width, STATS_CONTENT_HEIGHT + 2.0 * STATS_PADDING)


## Fills the stats pane for `card`'s creature, or empties it for null, an empty slot or a
## locked slot. An undiscovered creature shows the card's tooltip ("Not discovered yet") and a
## "?" portrait. Every number comes from Stats.
func show_stats(card: TeamCard) -> void:
	_stats_name.text = ""
	_stats_info.text = ""
	_stats_values.text = ""
	_stats_view.creature = null
	_stats_view.visible = false
	_stats_unknown = false
	_stats_portrait.queue_redraw()
	if card == null or card.locked_slot:
		return
	var id := card.creature_id
	var def := Content.creature(id)
	if def == null:
		return
	if not GameState.is_unlocked(id):
		_stats_info.text = card.tooltip_for()
		_stats_unknown = true
		return
	_show_portrait(def)
	_stats_name.text = def.display_name
	var level := "Lv %d / %d" % [GameState.level_of(id), StatMath.MAX_LEVEL]
	if GameState.is_rainbow(id):
		level += "  (Rainbow)"
	var info: Array[String] = [
		level,
		"%s  %s" % [_enum_name(CreatureDef.Tier.keys(), def.tier), _enum_name(CreatureDef.AttackStyle.keys(), def.attack_style)],
	]
	if GameState.is_on_team(id):
		info.append("On the team")
	_stats_info.text = "\n".join(info)
	_stats_values.text = "\n".join(stat_lines(id))


## Stat rows of the pane for creature `id`: an attacker's final team stats (Stats.team_stat),
## a BUFF creature's boost per stat (Stats.buff_multiplier_of for it alone). Fire rate and
## multipliers keep two decimals (NumberFormat.precise / multiplier).
func stat_lines(id: StringName) -> Array[String]:
	var def := Content.creature(id)
	var lines: Array[String] = []
	if def == null:
		return lines
	if def.is_buff():
		lines.append("Boosts the attackers:")
		for stat in Stats.TEAM_STATS:
			if def.buffs.has(stat):
				var members: Array[StringName] = [id]
				lines.append("%s  %s" % [STAT_LABELS[stat], NumberFormat.multiplier(Stats.buff_multiplier_of(members, stat))])
		return lines
	for stat in Stats.TEAM_STATS:
		lines.append("%s  %s" % [STAT_LABELS[stat], stat_text(stat, Stats.team_stat(id, stat))])
	return lines


## One stat value as the pane shows it: fire rate with two decimals, the rest short.
static func stat_text(stat: StringName, value: float) -> String:
	return NumberFormat.precise(value) if stat == &"fire_rate" else NumberFormat.short(value)


## Re-finds the card under the cursor (after the collection scrolls under a still cursor).
func recheck_hover() -> void:
	recheck_hover_at(get_global_mouse_position())


## Makes the card under global `point` the hovered one (null if none) and refreshes the pane.
func recheck_hover_at(point: Vector2) -> void:
	var found: TeamCard = null
	for card in _slots:
		if card.is_visible_in_tree() and card.get_global_rect().has_point(point):
			found = card
	if found == null and _scroll.get_global_rect().has_point(point):
		for id in _cards:
			var card := _cards[id]
			if card.is_visible_in_tree() and card.get_global_rect().has_point(point):
				found = card
	if found != _hovered_card:
		_hovered_card = found
		show_stats(found)


func _show_portrait(def: CreatureDef) -> void:
	_stats_view.creature = def
	_stats_view.rainbow = GameState.is_rainbow(def.id)
	_stats_view.visible = true
	if def.recipe != null:
		var fit := PartySlot.fit_in(Rect2(Vector2.ZERO, _stats_portrait.custom_minimum_size), def.recipe.size)
		_stats_view.position = fit.position
		_stats_view.scale = Vector2(fit.scale, fit.scale)


func _draw_portrait() -> void:
	if _stats_unknown:
		TeamCard.draw_card_face(_stats_portrait, Rect2(Vector2.ZERO, _stats_portrait.custom_minimum_size), TeamCard.LOCKED_TEXT, true)


func _build_stats_pane() -> void:
	var pane_size := stats_pane_size()
	var content := pane_size - Vector2.ONE * 2.0 * STATS_PADDING
	_stats_pane = PanelContainer.new()
	_stats_pane.custom_minimum_size = pane_size
	_stats_pane.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_stats_pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_pane.clip_contents = true
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.UI_PANEL
	style.border_color = Palette.OUTLINE
	style.set_border_width_all(int(Palette.OUTLINE_WIDTH))
	style.set_content_margin_all(STATS_PADDING)
	_stats_pane.add_theme_stylebox_override("panel", style)
	# A plain Control holds the contents: it does not grow with them, and clips them.
	var holder := Control.new()
	holder.custom_minimum_size = content
	holder.clip_contents = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_pane.add_child(holder)
	_stats_portrait = Control.new()
	_stats_portrait.custom_minimum_size = Vector2.ONE * content.y
	_stats_portrait.size = _stats_portrait.custom_minimum_size
	_stats_portrait.clip_contents = true
	_stats_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_portrait.draw.connect(_draw_portrait)
	holder.add_child(_stats_portrait)
	_stats_view = CreatureView.new()
	# A single big view: drawn live, not from the small shared baked frames.
	_stats_view.live = true
	_stats_view.visible = false
	_stats_portrait.add_child(_stats_view)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.position = Vector2(content.y + GAP * 2, 0)
	box.size = Vector2(content.x - content.y - GAP * 2, content.y)
	holder.add_child(box)
	_stats_name = _label("", STATS_NAME_FONT_SIZE, Palette.UI_ACCENT)
	_stats_info = _label("", 0, Palette.UI_TEXT_DIM)
	_stats_values = _label("", 0, Palette.UI_TEXT)
	for label: Label in [_stats_name, _stats_info, _stats_values]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.clip_text = true
		box.add_child(label)


func _watch_hover(card: TeamCard) -> void:
	card.mouse_entered.connect(_on_card_hovered.bind(card))
	card.mouse_exited.connect(_on_card_unhovered.bind(card))


func _on_card_hovered(card: TeamCard) -> void:
	_hovered_card = card
	show_stats(card)


func _on_card_unhovered(card: TeamCard) -> void:
	if _hovered_card == card:
		_hovered_card = null
		show_stats(null)


static func _enum_name(keys: Array, value: int) -> String:
	return String(keys[value]).capitalize()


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
		_watch_hover(card)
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
