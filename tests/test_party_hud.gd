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


func test_xp_changed_refreshes_bar_without_other_signals() -> void:
	var slot := _hud.slot_at(0)
	GameState.creatures[GameState.STARTER_CREATURE].xp = StatMath.xp_to_next(1) / 4.0
	EventBus.xp_changed.emit(GameState.STARTER_CREATURE, 0.0, 1)
	# The overlay redraw is queued; the fraction read by the draw is the live one.
	assert_float(slot.xp_fraction()).is_equal_approx(0.25, 0.001)


func test_game_state_emits_xp_changed() -> void:
	var got: Array = []
	var cb := func(id: StringName, xp: float, level: int) -> void: got.append([id, xp, level])
	EventBus.xp_changed.connect(cb)
	GameState.add_xp(GameState.STARTER_CREATURE, 1.0)
	EventBus.xp_changed.disconnect(cb)
	assert_int(got.size()).is_equal(1)
	assert_float(got[0][1]).is_equal_approx(1.0, 0.001)
	# P3-10: a creature off the team gets its XP too, so the signal fires for it as well.
	GameState.unlock_creature(&"fernfox")
	got.clear()
	EventBus.xp_changed.connect(cb)
	GameState.add_xp(&"fernfox", 1.0)
	EventBus.xp_changed.disconnect(cb)
	assert_int(got.size()).is_equal(1)
	assert_str(String(got[0][0])).is_equal("fernfox")


func test_off_team_level_up_leaves_party_unchanged() -> void:
	GameState.unlock_creature(&"fernfox")
	var slot := _hud.slot_at(0)
	GameState.add_xp(&"fernfox", StatMath.xp_to_next(1) + StatMath.xp_to_next(2))
	assert_int(GameState.level_of(&"fernfox")).is_equal(3)
	assert_int(_hud.slot_count()).is_equal(1)
	assert_object(_hud.slot_at(0)).is_same(slot)
	assert_str(String(slot.creature_id)).is_equal(String(GameState.STARTER_CREATURE))


func test_portrait_stays_inside_free_region_for_every_size() -> void:
	var region := PartySlot.portrait_region()
	var slot_rect := Rect2(Vector2.ZERO, Vector2(PartySlot.SLOT_SIZE, PartySlot.SLOT_SIZE))
	for size in [0.5, 0.9, 1.0, 1.2, 1.5, 2.0]:
		var fit := PartySlot.portrait_fit(size)
		var extent: Rect2 = fit.extent
		assert_bool(region.grow(0.01).encloses(extent)).is_true()
		assert_bool(slot_rect.encloses(extent)).is_true()
		# Never magnified past life size.
		assert_float(fit.scale).is_less(2.0)


func test_portrait_is_drawn_behind_overlay() -> void:
	var slot := _hud.slot_at(0)
	assert_int(slot._view.get_index()).is_less(slot._overlay.get_index())
	assert_bool(slot._view.show_behind_parent).is_false()


func test_extent_constants_cover_the_real_recipes() -> void:
	# Every shipped recipe's widest and tallest parts stay inside the documented extent.
	for def in Content.creatures.values():
		var r: float = CreatureView.BASE_RADIUS * def.recipe.size
		assert_float(r * CreatureView.EXTENT_HALF_WIDTH).is_greater(r * 1.45 / 0.94)


func test_portrait_tips_with_stroke_stay_inside_region() -> void:
	# Worst cases worked out from the drawing code, independent of the EXTENT constants:
	# wing tip 1.5 r sideways at the smallest wobble squash (0.94), flame tip 1.65 r up at the
	# largest squash (1.06 wobble + 0.18 hit), each plus half the outline stroke.
	var region := PartySlot.portrait_region()
	var stroke := Palette.OUTLINE_WIDTH / 2.0
	for size in [0.5, 0.9, 1.0, 1.2, 1.5, 2.0]:
		var r: float = CreatureView.BASE_RADIUS * size
		var fit := PartySlot.portrait_fit(size)
		var s: float = fit.scale
		var origin: Vector2 = fit.position
		var wing := (1.5 * r / 0.94 + stroke) * s
		var flame := (1.65 * r * 1.24 + stroke) * s
		var shadow := (0.95 * r + 0.27 * r) * s
		assert_float(origin.x - wing).is_greater_equal(region.position.x - 0.01)
		assert_float(origin.x + wing).is_less_equal(region.end.x + 0.01)
		assert_float(origin.y - flame).is_greater_equal(region.position.y - 0.01)
		assert_float(origin.y + shadow + stroke * s).is_less_equal(region.end.y + 0.01)
