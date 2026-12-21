extends GdUnitTestSuite

var _screen: TeamScreen


func before_test() -> void:
	GameState.new_game()
	_screen = auto_free(load("res://scenes/team/team.tscn").instantiate())
	_screen.size = Vector2(1000, 700)
	add_child(_screen)


func _unlock_all() -> void:
	for id in Content.creatures:
		GameState.unlock_creature(id)


func test_collection_lists_every_creature_and_locks_undiscovered() -> void:
	assert_int(_screen.collection_order().size()).is_equal(Content.creatures.size())
	var card: TeamCard = _screen._cards[&"mossling"]
	assert_bool(card.is_draggable()).is_true()
	for id in Content.creatures:
		if id != &"mossling":
			assert_bool(_screen._cards[id].is_draggable()).is_false()
			assert_str(_screen._cards[id].tooltip_for()).contains("Not discovered")


func test_unlock_and_rainbow_refresh_cards() -> void:
	GameState.unlock_creature(&"fernfox")
	assert_bool(_screen._cards[&"fernfox"].is_draggable()).is_true()
	GameState.make_rainbow(&"fernfox")
	assert_str(_screen._cards[&"fernfox"].tooltip_for()).contains("Rainbow")
	assert_str(_screen._cards[&"fernfox"].tooltip_for()).contains("Lv 1")


func test_locked_slots_follow_team_slots() -> void:
	assert_bool(_screen._slots[0].locked_slot).is_false()
	assert_bool(_screen._slots[1].locked_slot).is_true()
	GameState.add_team_slot()
	assert_bool(_screen._slots[1].locked_slot).is_false()


func test_drop_on_empty_slot_and_locked_slot() -> void:
	_unlock_all()
	GameState.add_team_slot()
	assert_bool(_screen.place_in_slot(&"fernfox", -1, 1)).is_true()
	assert_str(String(GameState.team[1])).is_equal("fernfox")
	assert_bool(_screen.place_in_slot(&"fernfox", -1, 2)).is_false()


func test_drop_from_collection_replaces_occupant() -> void:
	_unlock_all()
	_screen.place_in_slot(&"fernfox", -1, 0)
	assert_str(String(GameState.team[0])).is_equal("fernfox")
	assert_bool(GameState.is_on_team(&"mossling")).is_false()


func test_drag_between_slots_swaps() -> void:
	_unlock_all()
	GameState.add_team_slot()
	_screen.place_in_slot(&"fernfox", -1, 1)
	_screen.place_in_slot(&"fernfox", 1, 0)
	assert_str(String(GameState.team[0])).is_equal("fernfox")
	assert_str(String(GameState.team[1])).is_equal("mossling")


func test_remove_keeps_last_member() -> void:
	_unlock_all()
	assert_bool(_screen.remove_from_slot(0)).is_false()
	GameState.add_team_slot()
	_screen.place_in_slot(&"fernfox", -1, 1)
	assert_bool(_screen.remove_from_slot(0)).is_true()
	assert_bool(GameState.is_on_team(&"mossling")).is_false()


func test_card_drag_data_and_drop_rules() -> void:
	var slot: TeamCard = _screen._slots[0]
	var data: Variant = slot.drag_data()
	assert_int(data.from_slot).is_equal(0)
	assert_str(String(data.creature_id)).is_equal("mossling")
	assert_bool(slot._can_drop_data(Vector2.ZERO, data)).is_true()
	assert_bool(slot._can_drop_data(Vector2.ZERO, "junk")).is_false()
	var grid_card: TeamCard = _screen._cards[&"mossling"]
	# A collection card takes slot drags (to remove) but not collection drags.
	assert_bool(grid_card._can_drop_data(Vector2.ZERO, data)).is_true()
	assert_bool(grid_card._can_drop_data(Vector2.ZERO, {"creature_id": &"mossling", "from_slot": -1})).is_false()
	var locked: TeamCard = _screen._slots[3]
	assert_bool(locked._can_drop_data(Vector2.ZERO, data)).is_false()
	assert_object(locked.drag_data()).is_null()


func test_remove_drop_target_accepts_only_slot_drags() -> void:
	assert_bool(_screen._can_remove(Vector2.ZERO, {"creature_id": &"mossling", "from_slot": 0})).is_true()
	assert_bool(_screen._can_remove(Vector2.ZERO, {"creature_id": &"mossling", "from_slot": -1})).is_false()


func test_ui_cancel_closes() -> void:
	var closed: Array[bool] = []
	_screen.close_requested.connect(func() -> void: closed.append(true))
	var ev := InputEventAction.new()
	ev.action = &"ui_cancel"
	ev.pressed = true
	_screen._unhandled_input(ev)
	assert_int(closed.size()).is_equal(1)


func test_drop_on_collection_card_removes_member() -> void:
	_unlock_all()
	GameState.add_team_slot()
	_screen.place_in_slot(&"fernfox", -1, 1)
	_screen._cards[&"glowcap"]._drop_data(Vector2.ZERO, {"creature_id": &"fernfox", "from_slot": 1})
	assert_bool(GameState.is_on_team(&"fernfox")).is_false()
	assert_bool(GameState.is_on_team(&"mossling")).is_true()


func test_collection_drag_of_team_member_swaps() -> void:
	_unlock_all()
	GameState.add_team_slot()
	_screen.place_in_slot(&"fernfox", -1, 1)
	_screen.place_in_slot(&"fernfox", -1, 0)
	assert_str(String(GameState.team[0])).is_equal("fernfox")
	assert_str(String(GameState.team[1])).is_equal("mossling")


func test_hover_highlight_clears_when_cursor_leaves() -> void:
	var slot: TeamCard = _screen._slots[0]
	slot._can_drop_data(Vector2.ZERO, slot.drag_data())
	assert_bool(slot._hover_drop).is_true()
	# The headless test cursor is not over the card at (-1000, -1000).
	slot.global_position = Vector2(-1000, -1000)
	slot._process(0.0)
	assert_bool(slot._hover_drop).is_false()


func test_collection_follows_area_order() -> void:
	var order := _screen.collection_order()
	var last := -1
	for id in order:
		var area := Content.area(Content.creature(id).area_id)
		if area != null:
			assert_int(area.order).is_greater_equal(last)
			last = area.order


func test_off_team_level_up_shows_without_team_change() -> void:
	GameState.unlock_creature(&"fernfox")
	var card: TeamCard = _screen._cards[&"fernfox"]
	assert_str(card.tooltip_text).contains("Lv 1")
	GameState.add_xp(&"fernfox", StatMath.xp_to_next(1))
	assert_bool(GameState.is_on_team(&"fernfox")).is_false()
	assert_str(card.tooltip_text).contains("Lv 2")


## P5-9: hovering a card fills the top-right stats pane with that creature's name and stats.
func test_hover_fills_stats_pane_and_exit_clears_it() -> void:
	assert_str(_screen._stats_name.text).is_empty()
	assert_str(_screen._stats_values.text).is_empty()
	assert_bool(_screen._stats_pane.visible).is_true()
	var card: TeamCard = _screen._cards[&"mossling"]
	card.mouse_entered.emit()
	assert_str(_screen._stats_name.text).is_equal(Content.creature(&"mossling").display_name)
	assert_str(_screen._stats_info.text).contains("Lv 1")
	for stat in Stats.TEAM_STATS:
		var line := "%s  %s" % [TeamScreen.STAT_LABELS[stat], NumberFormat.short(Stats.team_stat(&"mossling", stat))]
		assert_str(_screen._stats_values.text).contains(line)
	card.mouse_exited.emit()
	assert_str(_screen._stats_name.text).is_empty()
	assert_str(_screen._stats_info.text).is_empty()
	assert_str(_screen._stats_values.text).is_empty()
	assert_bool(_screen._stats_pane.visible).is_true()


## P5-9: team slots fill the pane too, and it follows level and rainbow changes while hovered.
func test_slot_hover_and_live_refresh() -> void:
	var slot := _screen._slots[0]
	slot.mouse_entered.emit()
	assert_str(_screen._stats_name.text).is_equal(Content.creature(&"mossling").display_name)
	assert_str(_screen._stats_info.text).contains("On the team")
	GameState.make_rainbow(&"mossling")
	assert_str(_screen._stats_info.text).contains("Rainbow")
	var dmg := "%s  %s" % [TeamScreen.STAT_LABELS[&"damage"], NumberFormat.short(Stats.team_stat(&"mossling", &"damage"))]
	assert_str(_screen._stats_values.text).contains(dmg)
	# An empty slot and a locked slot leave the pane blank.
	slot.mouse_exited.emit()
	_screen._slots[1].mouse_entered.emit()
	assert_str(_screen._stats_name.text).is_empty()
	assert_str(_screen._stats_values.text).is_empty()


## P5-9: a BUFF creature shows its boosts (Stats.buff_multiplier_of), an undiscovered one the tooltip.
func test_stats_pane_buff_and_locked() -> void:
	_screen._cards[&"fernfox"].mouse_entered.emit()
	assert_str(_screen._stats_name.text).is_empty()
	assert_str(_screen._stats_info.text).contains("Not discovered")
	GameState.unlock_creature(&"fernfox")
	_screen._cards[&"fernfox"].mouse_entered.emit()
	assert_str(_screen._stats_name.text).is_equal(Content.creature(&"fernfox").display_name)
	var members: Array[StringName] = [&"fernfox"]
	for stat in Content.creature(&"fernfox").buffs:
		var line := "%s  x%s" % [TeamScreen.STAT_LABELS[stat], NumberFormat.short(Stats.buff_multiplier_of(members, stat))]
		assert_str(_screen._stats_values.text).contains(line)
	assert_str(_screen._stats_values.text).not_contains("Damage  ")


## P5-9: the pane sits in the top-right corner, right-aligned with the X button and below it.
func test_stats_pane_sits_under_the_close_button() -> void:
	await await_idle_frame()
	var pane := _screen._stats_pane.get_global_rect()
	var close_rect := Rect2()
	for b: Button in _screen.find_children("*", "Button", true, false):
		if b.text == "X":
			close_rect = b.get_global_rect()
	assert_float(pane.end.x).is_equal_approx(close_rect.end.x, 1.0)
	assert_float(pane.position.y).is_greater_equal(close_rect.end.y)
	assert_bool(pane.intersects(close_rect)).is_false()
	assert_float(pane.position.x).is_greater(_screen.get_global_rect().get_center().x)
