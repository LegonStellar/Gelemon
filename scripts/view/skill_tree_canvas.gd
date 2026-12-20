class_name SkillTreeCanvas
extends Control
## Pan and zoom canvas that draws the skill tree from Content.skills.
## Read-only: buying goes through GameState.buy_skill (see SkillTree screen).
## Drag to pan, wheel to zoom (around the cursor), click a node to ask to buy it.

## A left click (not a pan) landed on a node that is not maxed.
signal node_clicked(skill_id: StringName)
signal node_hovered(skill_id: StringName)

enum State { LOCKED, UNAFFORDABLE, AFFORDABLE, MAXED }

const NODE_SPACING := 120.0
const NODE_RADIUS := 34.0
const ZOOM_MIN := 0.4
const ZOOM_MAX := 2.5
const ZOOM_STEP := 1.12
const DRAG_THRESHOLD := 6.0
const LINK_WIDTH := 4.0
## Length of the red blink on a failed buy, in seconds.
const BLINK_SECONDS := 0.35
const RING_ARC_POINTS := 48
const FONT_SIZE := 14

var zoom: float = 1.0
## Screen position of tree unit (0, 0).
var origin: Vector2 = Vector2.ZERO
var hovered: StringName = &""

var _drag_button: int = 0 ## mouse button that started the current press/drag, 0 = none
var _press_pos: Vector2 = Vector2.ZERO
var _moved: bool = false
## Node id -> blink strength 1..0, while a red blink is running.
var _blinks: Dictionary = {}
## Node id -> its running blink tween, so a repeat click restarts the blink.
var _blink_tweens: Dictionary = {}
## True once the user has panned or zoomed; until then the tree stays centred on resize.
var _view_moved: bool = false


func _ready() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_NONE
	_centre_if_untouched()
	EventBus.skill_bought.connect(func(_id: StringName, _rank: int) -> void: queue_redraw())
	EventBus.material_gained.connect(func(_id: StringName, _amount: int) -> void: queue_redraw())
	EventBus.game_loaded.connect(queue_redraw)
	resized.connect(_on_resized)


func _on_resized() -> void:
	_centre_if_untouched()
	queue_redraw()


## Puts tree unit (0, 0) in the middle, unless the canvas has no size yet or the user moved the view.
func _centre_if_untouched() -> void:
	if _view_moved or size == Vector2.ZERO:
		return
	origin = size / 2.0


## Starts the short red blink on a node (a failed buy).
func blink(id: StringName) -> void:
	if _blink_tweens.has(id):
		_blink_tweens[id].kill()
	var tween := create_tween()
	_blink_tweens[id] = tween
	tween.tween_method(_set_blink.bind(id), 1.0, 0.0, BLINK_SECONDS)
	tween.finished.connect(_set_blink.bind(0.0, id))
	_set_blink(1.0, id)


## True while the node's red blink is running.
func is_blinking(id: StringName) -> bool:
	return _blinks.has(id)


func _set_blink(strength: float, id: StringName) -> void:
	if strength <= 0.0:
		_blinks.erase(id)
	else:
		_blinks[id] = strength
	queue_redraw()


## Screen position of the centre of a node.
func node_screen_pos(def: SkillNodeDef) -> Vector2:
	return origin + Vector2(def.tree_position) * NODE_SPACING * zoom


## Id of the node under `point` (control coordinates), or &"" if none.
func node_at(point: Vector2) -> StringName:
	for id in Content.skills:
		var def: SkillNodeDef = Content.skills[id]
		if node_screen_pos(def).distance_to(point) <= NODE_RADIUS * zoom:
			return id
	return &""


## Zooms by `factor`, keeping the tree point under `anchor` fixed.
func zoom_at(anchor: Vector2, factor: float) -> void:
	var new_zoom := clampf(zoom * factor, ZOOM_MIN, ZOOM_MAX)
	origin = anchor + (origin - anchor) * (new_zoom / zoom)
	zoom = new_zoom
	queue_redraw()


## State of a node for drawing.
func state_of(def: SkillNodeDef) -> State:
	var rank := GameState.skill_rank(def.id)
	if rank >= def.max_rank:
		return State.MAXED
	for pre in def.prerequisites:
		if GameState.skill_rank(pre) < 1:
			return State.LOCKED
	return State.AFFORDABLE if GameState.can_buy_skill(def.id) else State.UNAFFORDABLE


## Outline colour of a node by state: grey (cannot afford, or locked), green, golden at max.
func outline_colour(def: SkillNodeDef) -> Color:
	match state_of(def):
		State.AFFORDABLE:
			return Palette.SKILL_OUTLINE_AFFORDABLE
		State.MAXED:
			return Palette.SKILL_OUTLINE_MAXED
	return Palette.SKILL_OUTLINE_UNAFFORDABLE


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		match button.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if button.pressed:
					_view_moved = true
					zoom_at(button.position, ZOOM_STEP)
					_update_hover(button.position)
			MOUSE_BUTTON_WHEEL_DOWN:
				if button.pressed:
					_view_moved = true
					zoom_at(button.position, 1.0 / ZOOM_STEP)
					_update_hover(button.position)
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE:
				if button.pressed:
					if _drag_button == 0:
						_drag_button = button.button_index
						_moved = false
						_press_pos = button.position
				elif button.button_index == _drag_button:
					if not _moved and _drag_button == MOUSE_BUTTON_LEFT:
						var id := node_at(button.position)
						if id != &"" and state_of(Content.skills[id]) != State.MAXED:
							node_clicked.emit(id)
					_drag_button = 0
	elif event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if _drag_button != 0:
			if not _moved and motion.position.distance_to(_press_pos) > DRAG_THRESHOLD:
				_moved = true
				_view_moved = true
			if _moved:
				origin += motion.relative
		_update_hover(motion.position)


## Recomputes the node under `point` and emits node_hovered if it changed.
func _update_hover(point: Vector2) -> void:
	var under := node_at(point)
	if under != hovered:
		hovered = under
		node_hovered.emit(hovered)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and hovered != &"":
		hovered = &""
		node_hovered.emit(hovered)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Palette.UI_BG)
	# Links first so nodes sit on top.
	for id in Content.skills:
		var def: SkillNodeDef = Content.skills[id]
		for pre_id in def.prerequisites:
			var pre := Content.skill(pre_id)
			if pre == null:
				continue
			var open := GameState.skill_rank(pre_id) >= 1
			var colour := Palette.UI_ACCENT if open else Color(Palette.UI_TEXT_DIM, 0.35)
			draw_line(node_screen_pos(pre), node_screen_pos(def), colour, LINK_WIDTH * zoom, true)
	var font := ThemeDB.fallback_font
	for id in Content.skills:
		_draw_node(Content.skills[id], font)


func _draw_node(def: SkillNodeDef, font: Font) -> void:
	var centre := node_screen_pos(def)
	var radius := NODE_RADIUS * zoom
	if centre.x < -radius or centre.y < -radius or centre.x > size.x + radius or centre.y > size.y + radius:
		return
	var state := state_of(def)
	var mat := Content.material(def.cost_material)
	var ramp: StringName = mat.ramp if mat else &"stone"
	var fill := Palette.shade(ramp, 2)
	var alpha := 1.0
	var ring_colour := outline_colour(def)
	match state:
		State.LOCKED:
			fill = Palette.UI_PANEL
			alpha = 0.55
		State.UNAFFORDABLE:
			fill = fill.darkened(0.45)
	draw_circle(centre, radius, Color(Palette.OUTLINE, alpha))
	draw_circle(centre, radius - Palette.OUTLINE_WIDTH * zoom, Color(fill, alpha))
	ring_colour = Color(ring_colour, alpha)
	if _blinks.has(def.id):
		ring_colour = ring_colour.lerp(Palette.SKILL_OUTLINE_BLINK, _blinks[def.id])
	var ring_width := (3.0 if def.id == hovered else 2.0) * zoom
	draw_arc(centre, radius, 0.0, TAU, RING_ARC_POINTS, ring_colour, ring_width, true)
	var text_colour := Color(Palette.UI_TEXT, alpha)
	var name_size := maxi(int(FONT_SIZE * zoom), 8)
	var name_text := def.display_name
	var text_width := font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_CENTER, -1, name_size).x
	draw_string(font, centre + Vector2(-text_width / 2.0, radius + name_size + 2.0 * zoom),
		name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size, text_colour)
	var rank_text := "%d/%d" % [GameState.skill_rank(def.id), def.max_rank]
	var rank_width := font.get_string_size(rank_text, HORIZONTAL_ALIGNMENT_CENTER, -1, name_size).x
	draw_string(font, centre + Vector2(-rank_width / 2.0, name_size * 0.35),
		rank_text, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size, text_colour)
