class_name PartyHud
extends CanvasLayer
## Party HUD (P2-9): a column down the left side with one PartySlot per filled team slot,
## in slot order. Refreshes on team change, level-up, XP change, rainbow and game_loaded.

const MARGIN := 12.0
const SPACING := 8.0

var _column: VBoxContainer


func _ready() -> void:
	_column = VBoxContainer.new()
	_column.position = Vector2(MARGIN, MARGIN)
	_column.add_theme_constant_override("separation", int(SPACING))
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_column)
	EventBus.team_changed.connect(refresh)
	EventBus.creature_leveled.connect(_on_creature_event)
	EventBus.creature_became_rainbow.connect(_on_creature_event_id)
	EventBus.xp_changed.connect(_on_xp_changed)
	EventBus.game_loaded.connect(refresh)
	EventBus.area_changed.connect(_on_area_changed)
	refresh()


## Rebuilds the squares from GameState.
func refresh() -> void:
	var members := GameState.team_members()
	while _column.get_child_count() > members.size():
		var extra := _column.get_child(_column.get_child_count() - 1)
		_column.remove_child(extra)
		extra.queue_free()
	while _column.get_child_count() < members.size():
		_column.add_child(PartySlot.new())
	for i in members.size():
		(_column.get_child(i) as PartySlot).show_creature(members[i])


## Number of squares currently shown.
func slot_count() -> int:
	return _column.get_child_count()


## Square at a position in the column.
func slot_at(index: int) -> PartySlot:
	return _column.get_child(index) as PartySlot


## Creatures off the team also level up (P3-10); the HUD shows only the team, so those are skipped.
func _on_creature_event(id: StringName, _level: int) -> void:
	if GameState.is_on_team(id):
		refresh()


func _on_creature_event_id(_id: StringName) -> void:
	refresh()


func _on_xp_changed(id: StringName, _xp: float, _level: int) -> void:
	if GameState.is_on_team(id):
		refresh()


func _on_area_changed(_id: StringName) -> void:
	refresh()
