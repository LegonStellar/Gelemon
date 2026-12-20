class_name AreaBar
extends HBoxContainer
## Arena area bar (P3-5): one AreaButton per area, in area order, at the top middle of the
## arena. Clicking another unlocked area travels there (GameState.travel_to) and emits
## area_chosen; the screen flow (Main) then reloads the arena. Locked areas do nothing.

## The player travelled to an area (GameState.current_area has already changed).
signal area_chosen(area_id: StringName)

const GAP := 8

var _buttons: Dictionary[StringName, AreaButton] = {}


func _ready() -> void:
	add_theme_constant_override("separation", GAP)
	for def in Content.areas_in_order():
		var button := AreaButton.new()
		button.show_area(def)
		button.pressed.connect(choose.bind(def.id))
		add_child(button)
		_buttons[def.id] = button
	EventBus.area_unlocked.connect(func(_id: StringName) -> void: refresh())
	EventBus.area_changed.connect(func(_id: StringName) -> void: refresh())
	EventBus.game_loaded.connect(refresh)


## The button of an area, or null.
func button_for(area_id: StringName) -> AreaButton:
	return _buttons.get(area_id)


## Number of area buttons.
func button_count() -> int:
	return _buttons.size()


## Redraws every button from GameState.
func refresh() -> void:
	for id in _buttons:
		_buttons[id].refresh()


## Travels to an area. Returns false (and does nothing) for a locked or the current area.
func choose(area_id: StringName) -> bool:
	if area_id == GameState.current_area or not GameState.travel_to(area_id):
		return false
	area_chosen.emit(area_id)
	return true
