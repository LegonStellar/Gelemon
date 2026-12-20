class_name ArenaHud
extends CanvasLayer
## Arena HUD (P2-6): material counters at the top right, damage numbers over enemies,
## toasts for new creatures and rainbow creatures, and (P3-5) the area bar at the top middle and
## the Skill tree and settings buttons at the bottom right. Child of the Arena; the Arena calls
## attach() once its own nodes exist. The buttons only emit signals; Main switches screens.
## Counters move when a drop reaches its counter (P2-12: drops fly to counter_world_position),
## and are set straight
## from GameState on attach, area change and game_loaded so they never drift.
## P4-6: the special area has no materials of its own, so there the counters list every
## material the player has collected, in area order, and a counter appears the moment a new
## one drops. The completion bar sits at the bottom middle, shown only in the special area.

## The player pressed the skill tree button. The screen flow (Main) opens the skill tree.
signal skill_tree_requested
## The player pressed the settings cog.
signal settings_requested
## The player travelled to another area with the area bar.
signal area_chosen(area_id: StringName)

const MARGIN := 16
const COUNTER_ICON_SIZE := 28.0
const COUNTER_FONT_SIZE := 22
const TOAST_FONT_SIZE := 24
## Gap between the area bar and the toasts below it.
const TOAST_TOP := 24
## Gap between the bottom-right buttons.
const BUTTON_GAP := 8
## Seconds a toast stays fully visible, then fades.
const TOAST_HOLD := 2.2
const TOAST_FADE := 0.5
const MAX_TOASTS := 4
const DAMAGE_FONT_SIZE := 18
const DAMAGE_RISE := 36.0
const DAMAGE_TIME := 0.7
## Pixels above the enemy's origin where a damage number starts.
const DAMAGE_START_HEIGHT := 40.0
const DAMAGE_JITTER := 14.0

var arena: Arena
## Number shown per material id.
var displayed: Dictionary = {}

var _counter_box: VBoxContainer
var _counter_labels: Dictionary = {}
var _counter_icons: Dictionary = {}
var _toast_box: VBoxContainer
var _number_layer: Node2D
var _skill_tree_button: Button
var _cog_button: CogButton
var _button_row: HBoxContainer
var _area_bar: AreaBar
var _completion_bar: CompletionBar
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_counter_box = VBoxContainer.new()
	_counter_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, MARGIN)
	_counter_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_counter_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_counter_box)
	_area_bar = AreaBar.new()
	_area_bar.area_chosen.connect(func(id: StringName) -> void: area_chosen.emit(id))
	add_child(_area_bar)
	_area_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, MARGIN)
	_area_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast_box = VBoxContainer.new()
	_toast_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE,
			MARGIN + int(AreaButton.SIZE) + TOAST_TOP)
	_toast_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast_box)
	_button_row = HBoxContainer.new()
	_button_row.add_theme_constant_override("separation", BUTTON_GAP)
	_skill_tree_button = Button.new()
	_skill_tree_button.text = "Skill tree"
	_skill_tree_button.tooltip_text = "Open the skill tree"
	_skill_tree_button.pressed.connect(func() -> void: skill_tree_requested.emit())
	_button_row.add_child(_skill_tree_button)
	_cog_button = CogButton.new()
	_cog_button.pressed.connect(func() -> void: settings_requested.emit())
	_button_row.add_child(_cog_button)
	add_child(_button_row)
	_button_row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, MARGIN)
	_button_row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_button_row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_completion_bar = CompletionBar.new()
	add_child(_completion_bar)
	_completion_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, MARGIN)
	_completion_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_completion_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_update_completion_visibility(GameState.current_area)
	EventBus.area_changed.connect(_on_area_changed)
	EventBus.material_gained.connect(_on_material_gained)
	EventBus.game_loaded.connect(_on_game_loaded)
	EventBus.creature_unlocked.connect(_on_creature_unlocked)
	EventBus.creature_became_rainbow.connect(_on_creature_rainbow)
	EventBus.material_collected.connect(_on_drop_collected)
	EventBus.enemy_damaged.connect(_on_enemy_damaged)


## Height in screen pixels of the strip the area bar covers at the top (its margin included).
func top_bar_height() -> float:
	return float(MARGIN) + maxf(_area_bar.get_combined_minimum_size().y, AreaButton.SIZE)


## Hooks the HUD to an arena (damage numbers are placed in it). Call once it is ready.
func attach(target: Arena) -> void:
	arena = target
	refresh_counters()


## Rebuilds the counters for an area (default: the current one) from GameState.
func refresh_counters(area_id: StringName = &"") -> void:
	if area_id == &"":
		area_id = GameState.current_area
	for child in _counter_box.get_children():
		_counter_box.remove_child(child)
		child.queue_free()
	_counter_labels.clear()
	_counter_icons.clear()
	displayed.clear()
	var area := Content.area(area_id)
	if area == null:
		return
	for material_id in counter_materials(area_id):
		_add_counter(material_id)
		_set_displayed(material_id, GameState.material_count(material_id))


## Materials that get a counter in an area: a main area's own 3; in the special area, every
## material the player has (or has had) collected, in area order (P4-6).
func counter_materials(area_id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	var area := Content.area(area_id)
	if area == null:
		return out
	if not area.is_special:
		out.assign(area.material_ids)
		return out
	for material_id in _all_materials_in_order():
		if GameState.materials.has(material_id):
			out.append(material_id)
	return out


## The completion bar (P4-6).
func completion_bar() -> CompletionBar:
	return _completion_bar


## Screen position (viewport pixels) of a material's counter icon. A material with no
## counter yet flies to the top right corner of the screen, where the counters start.
func counter_screen_position(material_id: StringName) -> Vector2:
	var icon: Control = _counter_icons.get(material_id)
	if icon != null and is_instance_valid(icon):
		return icon.get_global_rect().get_center()
	return Vector2(get_viewport().get_visible_rect().size.x - MARGIN, MARGIN)


## World position of a material's counter, for drops to fly to. Follows the camera, so
## ask again every frame.
func counter_world_position(material_id: StringName) -> Vector2:
	var screen := counter_screen_position(material_id)
	if arena == null:
		return screen
	return arena.get_canvas_transform().affine_inverse() * screen


## The number a material's counter shows.
func counter_value(material_id: StringName) -> int:
	return displayed.get(material_id, 0)


## Text of the live toasts, oldest first.
func toast_texts() -> Array[String]:
	var out: Array[String] = []
	for toast in _toast_box.get_children():
		if not toast.is_queued_for_deletion():
			out.append((toast.get_child(0) as Label).text)
	return out


## Damage numbers still floating.
func damage_numbers() -> Array[Label]:
	var out: Array[Label] = []
	if _number_layer != null:
		for child in _number_layer.get_children():
			if child is Label and not child.is_queued_for_deletion():
				out.append(child)
	return out


## Colour of the live toasts' text, oldest first.
func toast_colors() -> Array[Color]:
	var out: Array[Color] = []
	for toast in _toast_box.get_children():
		if not toast.is_queued_for_deletion():
			out.append((toast.get_child(0) as Label).get_theme_color("font_color"))
	return out


## Shows a message at the top of the screen for a moment.
func show_toast(text: String, color: Color = Palette.UI_TEXT) -> void:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.UI_PANEL_ALPHA
	style.set_corner_radius_all(8)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", TOAST_FONT_SIZE)
	label.add_theme_color_override("font_color", color)
	panel.add_child(label)
	_toast_box.add_child(panel)
	# Oldest toast goes first when too many pile up.
	while _toast_box.get_child_count() > MAX_TOASTS:
		var old := _toast_box.get_child(0)
		_toast_box.remove_child(old)
		old.queue_free()
	var tween := panel.create_tween()
	tween.tween_interval(TOAST_HOLD)
	tween.tween_property(panel, "modulate:a", 0.0, TOAST_FADE)
	tween.tween_callback(panel.queue_free)


## Floats a damage number up from an enemy.
func show_damage(world_position: Vector2, amount: float) -> void:
	if arena == null:
		return
	if _number_layer == null:
		_number_layer = Node2D.new()
		_number_layer.name = "DamageNumbers"
		_number_layer.z_index = 2
		arena.add_child(_number_layer)
	var label := Label.new()
	label.text = NumberFormat.short(amount)
	label.add_theme_font_size_override("font_size", DAMAGE_FONT_SIZE)
	label.add_theme_color_override("font_color", Palette.UI_TEXT)
	label.add_theme_color_override("font_outline_color", Palette.OUTLINE)
	label.add_theme_constant_override("outline_size", int(Palette.OUTLINE_WIDTH) * 2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size = label.get_minimum_size()
	var start := _number_layer.to_local(world_position) \
			+ Vector2(_rng.randf_range(-DAMAGE_JITTER, DAMAGE_JITTER) - label.size.x / 2.0, -DAMAGE_START_HEIGHT)
	label.position = start
	_number_layer.add_child(label)
	var tween := label.create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", start.y - DAMAGE_RISE, DAMAGE_TIME) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, DAMAGE_TIME * 0.6).set_delay(DAMAGE_TIME * 0.4)
	tween.chain().tween_callback(label.queue_free)


func _add_counter(material_id: StringName) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := Label.new()
	label.add_theme_font_size_override("font_size", COUNTER_FONT_SIZE)
	label.add_theme_color_override("font_color", Palette.UI_TEXT)
	label.add_theme_color_override("font_outline_color", Palette.OUTLINE)
	label.add_theme_constant_override("outline_size", int(Palette.OUTLINE_WIDTH) * 2)
	row.add_child(label)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2.ONE * COUNTER_ICON_SIZE
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := MaterialView.new()
	icon.material_def = Content.material(material_id)
	icon.position = holder.custom_minimum_size / 2.0
	holder.add_child(icon)
	row.add_child(holder)
	_counter_icons[material_id] = holder
	_counter_box.add_child(row)
	_counter_labels[material_id] = label


func _set_displayed(material_id: StringName, value: int) -> void:
	displayed[material_id] = value
	if _counter_labels.has(material_id):
		(_counter_labels[material_id] as Label).text = NumberFormat.short(value)


func _on_drop_collected(material_id: StringName, amount: int) -> void:
	if not _counter_labels.has(material_id):
		return
	# Never run ahead of the real amount.
	var value := mini(counter_value(material_id) + amount, GameState.material_count(material_id))
	_set_displayed(material_id, value)


func _on_enemy_damaged(_creature_id: StringName, amount: float, world_position: Vector2) -> void:
	show_damage(world_position, amount)


func _on_area_changed(area_id: StringName) -> void:
	refresh_counters(area_id)
	_update_completion_visibility(area_id)


## A load does not emit area_changed, so redo everything that depends on the current area.
func _on_game_loaded() -> void:
	refresh_counters()
	_update_completion_visibility(GameState.current_area)


func _update_completion_visibility(area_id: StringName) -> void:
	var area := Content.area(area_id)
	_completion_bar.visible = area != null and area.is_special
	if _completion_bar.visible:
		_completion_bar.refresh()


## In the special area, a material collected for the first time gets its counter now, before
## its drop flies, showing the amount without this drop (the drop adds it when it lands).
func _on_material_gained(material_id: StringName, amount: int) -> void:
	if _counter_labels.has(material_id):
		return
	var area := Content.area(GameState.current_area)
	if area == null or not area.is_special:
		return
	_add_counter(material_id)
	_set_displayed(material_id, maxi(GameState.material_count(material_id) - amount, 0))
	var order := _all_materials_in_order()
	var rows: Array[Node] = _counter_box.get_children()
	rows.sort_custom(func(a: Node, b: Node) -> bool:
		return order.find(_material_of_row(a)) < order.find(_material_of_row(b)))
	for i in rows.size():
		_counter_box.move_child(rows[i], i)


func _material_of_row(row: Node) -> StringName:
	for material_id: StringName in _counter_icons:
		if (_counter_icons[material_id] as Node).get_parent() == row:
			return material_id
	return &""


## Every main area's materials, in area order and tier order.
func _all_materials_in_order() -> Array[StringName]:
	var out: Array[StringName] = []
	for area in Content.areas_in_order():
		for material_id in area.material_ids:
			if not out.has(material_id):
				out.append(material_id)
	return out


func _on_creature_unlocked(creature_id: StringName) -> void:
	var def := Content.creature(creature_id)
	if def != null:
		show_toast("New creature: %s!" % def.display_name, Palette.rarity_color(def.tier))


func _on_creature_rainbow(creature_id: StringName) -> void:
	var def := Content.creature(creature_id)
	if def != null:
		show_toast("Rainbow %s!" % def.display_name, Palette.rarity_color(def.tier))
