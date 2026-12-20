extends GdUnitTestSuite
## P3-7: enemy health bar.


func _enemy(rainbow: bool = false) -> Enemy:
	var enemy: Enemy = auto_free(Enemy.new())
	enemy.setup(Content.creature(&"mossling"), rainbow, 100.0, Vector2i.ZERO)
	add_child(enemy)
	return enemy


func test_hidden_before_damage() -> void:
	assert_bool(_enemy().health_bar.visible).is_false()


func test_shown_after_damage() -> void:
	var enemy := _enemy()
	enemy.take_hit(10.0)
	assert_bool(enemy.health_bar.visible).is_true()
	assert_float(enemy.health_bar.fraction).is_equal_approx(0.9, 0.001)


func test_rainbow_enemy_uses_same_bar() -> void:
	var enemy := _enemy(true)
	enemy.take_hit(10.0)
	assert_bool(enemy.health_bar.visible).is_true()


func test_colour_thresholds() -> void:
	assert_object(HealthBar.colour_for(1.0)).is_equal(Palette.HEALTH_HIGH)
	assert_object(HealthBar.colour_for(0.51)).is_equal(Palette.HEALTH_HIGH)
	assert_object(HealthBar.colour_for(0.5)).is_equal(Palette.HEALTH_MID)
	assert_object(HealthBar.colour_for(0.1)).is_equal(Palette.HEALTH_MID)
	assert_object(HealthBar.colour_for(0.09)).is_equal(Palette.HEALTH_LOW)
	assert_object(HealthBar.colour_for(0.01)).is_equal(Palette.HEALTH_LOW)


func test_hidden_on_defeat() -> void:
	var enemy := _enemy()
	enemy.take_hit(10.0)
	enemy.take_hit(1000.0)
	assert_bool(enemy.is_alive()).is_false()
	assert_bool(enemy.health_bar.visible).is_false()


func test_removed_with_enemy_on_defeat_flow() -> void:
	var enemy := _enemy()
	var bar := enemy.health_bar
	enemy.take_hit(10.0)
	enemy.free()
	assert_bool(is_instance_valid(bar)).is_false()


func test_low_hp_fill_is_inside_outline_and_visible() -> void:
	var enemy := _enemy()
	enemy.take_hit(97.0)
	var bar := enemy.health_bar
	var fill := bar.fill_rect()
	var inner := bar.outer_rect().grow(-Palette.OUTLINE_WIDTH)
	assert_bool(inner.encloses(fill)).is_true()
	assert_float(fill.size.x).is_greater_equal(HealthBar.MIN_FILL_WIDTH)
