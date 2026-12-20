class_name TeamCard
extends Control
## One square of the team screen. In the collection grid it shows a creature (or a locked "?")
## and can be dragged onto a slot; as a slot it shows the member, a locked or empty frame, can be
## dragged out to another slot, and accepts drops. The card only reports drops with signals; the
## TeamScreen changes the team through GameState.

enum Kind { COLLECTION, SLOT }

## A creature was dropped on this card. `from_slot` is the slot it came from, -1 for the collection.
signal creature_dropped(creature_id: StringName, from_slot: int)

const SIZE := PartySlot.SLOT_SIZE
const DRAG_PREVIEW_ALPHA := 0.85
const BADGE_RADIUS := 5.0
const BADGE_STEP := 2.0
const BADGE_ARC_WIDTH := 2.0
const BADGE_MARGIN := 7.0
const LOCK_FONT_SIZE := 28
## Text on a card whose creature (or area) is not discovered or unlocked yet.
const LOCKED_TEXT := "?"

var kind: Kind = Kind.COLLECTION
## Slot index for SLOT cards.
var slot_index: int = -1
var creature_id: StringName = &""
## SLOT cards beyond GameState.team_slots.
var locked_slot: bool = false

var _slot_view: PartySlot
var _hover_drop: bool = false
## Draws the rainbow badge and the frame in front of the portrait.
var _top: Control


func _init() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	size = custom_minimum_size
	set_process(false)
	_slot_view = PartySlot.new()
	add_child(_slot_view)
	_top = Control.new()
	_top.size = custom_minimum_size
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.draw.connect(_draw_top)
	add_child(_top)


## Shows a creature (or &"" for none). A locked creature is hidden behind a "?".
func show_creature(id: StringName) -> void:
	creature_id = id
	if id != &"" and GameState.is_unlocked(id):
		_slot_view.visible = true
		_slot_view.show_creature(id)
	else:
		_slot_view.visible = false
	queue_redraw()
	_top.queue_redraw()


## True if a creature can be dragged from this card.
func is_draggable() -> bool:
	return not locked_slot and creature_id != &"" and GameState.is_unlocked(creature_id)


func tooltip_for() -> String:
	var def := Content.creature(creature_id)
	if def == null or not GameState.is_unlocked(creature_id):
		return "Not discovered yet" if kind == Kind.COLLECTION else ""
	var text := "%s  Lv %d" % [def.display_name, GameState.level_of(creature_id)]
	if GameState.is_rainbow(creature_id):
		text += "  (Rainbow)"
	return text


## What a drag from this card carries, or null if it cannot be dragged.
func drag_data() -> Variant:
	if not is_draggable():
		return null
	return {"creature_id": creature_id, "from_slot": slot_index if kind == Kind.SLOT else -1}


func _get_drag_data(_at: Vector2) -> Variant:
	var data: Variant = drag_data()
	if data == null:
		return null
	var preview := PartySlot.new()
	preview.show_creature(creature_id)
	preview.modulate.a = DRAG_PREVIEW_ALPHA
	var holder := Control.new()
	holder.add_child(preview)
	preview.position = -preview.size / 2.0
	set_drag_preview(holder)
	return data


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	if not is_valid_drag(data):
		return false
	# Collection cards accept only drags from a slot (they remove the member from the team).
	if kind == Kind.COLLECTION:
		return data.from_slot >= 0
	var ok := not locked_slot
	_hover_drop = ok
	set_process(ok)
	_top.queue_redraw()
	return ok


func _drop_data(_at: Vector2, data: Variant) -> void:
	_clear_hover()
	creature_dropped.emit(data.creature_id, data.from_slot)


## True if `data` is what _get_drag_data returns.
static func is_valid_drag(data: Variant) -> bool:
	return data is Dictionary and data.has("creature_id") and data.has("from_slot")


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END or what == NOTIFICATION_MOUSE_EXIT:
		_clear_hover()


## The highlight can outlive the cursor (no exit event during a held drag), so while it
## shows, check every frame that the cursor is still over this card.
func _process(_delta: float) -> void:
	if _hover_drop and not get_global_rect().has_point(get_global_mouse_position()):
		_clear_hover()


func _clear_hover() -> void:
	set_process(false)
	if _hover_drop:
		_hover_drop = false
		_top.queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, Vector2(SIZE, SIZE))
	var shown := creature_id != &"" and GameState.is_unlocked(creature_id)
	if not shown:
		var text := "" if kind == Kind.SLOT and not locked_slot else LOCKED_TEXT
		if locked_slot:
			text = "x"
		draw_card_face(self, rect, text, locked_slot)


func _draw_top() -> void:
	var rect := Rect2(Vector2.ZERO, Vector2(SIZE, SIZE))
	if creature_id != &"" and GameState.is_unlocked(creature_id) and GameState.is_rainbow(creature_id):
		_draw_badge(Vector2(BADGE_MARGIN + BADGE_RADIUS, BADGE_MARGIN + BADGE_RADIUS))
	draw_card_frame(_top, rect, _hover_drop)


## Card background with centred text, e.g. LOCKED_TEXT for something not discovered yet.
## `dark` is the locked-slot background. Shared with AreaButton (P3-5).
static func draw_card_face(ci: CanvasItem, rect: Rect2, text: String, dark: bool = false) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.UI_LOCKED if dark else Palette.UI_PANEL
	style.set_corner_radius_all(int(PartySlot.CORNER))
	ci.draw_style_box(style, rect)
	if text == "":
		return
	var font := ThemeDB.fallback_font
	var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, LOCK_FONT_SIZE)
	var pos := rect.position + Vector2((rect.size.x - ts.x) / 2.0,
			(rect.size.y + font.get_ascent(LOCK_FONT_SIZE) - font.get_descent(LOCK_FONT_SIZE)) / 2.0)
	ci.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, LOCK_FONT_SIZE, Palette.UI_TEXT_DIM)


## Card border: the outline, or a thicker highlight. Shared with AreaButton (P3-5).
static func draw_card_frame(ci: CanvasItem, rect: Rect2, highlight: bool = false) -> void:
	var border := Palette.UI_DROP_HIGHLIGHT if highlight else Palette.OUTLINE
	ci.draw_rect(rect, border, false, Palette.OUTLINE_WIDTH * (2.0 if highlight else 1.0))


## Rainbow badge: nested arcs over the top half, outlined.
func _draw_badge(c: Vector2) -> void:
	var count := Palette.RAINBOW_BADGE.size()
	_top.draw_circle(c, BADGE_RADIUS + BADGE_STEP, Palette.OUTLINE)
	for i in count:
		var r := BADGE_RADIUS + BADGE_STEP * 0.5 - BADGE_STEP * float(i) * 0.9
		if r <= 0.5:
			continue
		_top.draw_arc(c, r, PI, TAU, 16, Palette.RAINBOW_BADGE[i], BADGE_ARC_WIDTH, true)
