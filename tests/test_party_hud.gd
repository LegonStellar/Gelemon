extends GdUnitTestSuite
## Party HUD (P2-9): one square per filled team slot, XP bar and level from GameState.

var _hud: PartyHud


func before_test() -> void:
	GameState.new_game()
	_hud = PartyHud.new()
	add_child(_hud)
	auto_free(_hud)


func test_one_square_per_filled_slot() -> void:
	assert_int(_hud.slot_count()).is_equal(1)
	GameState.unlock_creature(&"fernfox")
	GameState.add_team_slot()
	GameState.set_team_slot(1, &"fernfox")
	assert_int(_hud.slot_count()).is_equal(2)
	assert_str(String(_hud.slot_at(1).creature_id)).is_equal("fernfox")
	GameState.set_team_slot(0, &"")
	assert_int(_hud.slot_count()).is_equal(1)
	assert_str(String(_hud.slot_at(0).creature_id)).is_equal("fernfox")


func test_xp_fraction_follows_game_state() -> void:
	var slot := _hud.slot_at(0)
	assert_float(slot.xp_fraction()).is_equal(0.0)
	GameState.add_xp(GameState.STARTER_CREATURE, StatMath.xp_to_next(1) / 2.0)
	assert_float(slot.xp_fraction()).is_equal_approx(0.5, 0.001)


func test_max_level_bar_is_full() -> void:
	GameState.creatures[GameState.STARTER_CREATURE].level = StatMath.MAX_LEVEL
	_hud.refresh()
	assert_float(_hud.slot_at(0).xp_fraction()).is_equal(1.0)


func test_rainbow_and_game_loaded_refresh() -> void:
	GameState.make_rainbow(GameState.STARTER_CREATURE)
	assert_bool(_hud.slot_at(0)._view.rainbow).is_true()
	GameState.new_game()
	EventBus.game_loaded.emit()
	assert_bool(_hud.slot_at(0)._view.rainbow).is_false()
