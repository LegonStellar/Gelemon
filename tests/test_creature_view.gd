extends GdUnitTestSuite

const SPROUTKIN := preload("res://data/creatures/sproutkin.tres")


func _make_view() -> CreatureView:
	var view: CreatureView = auto_free(CreatureView.new())
	view.creature = SPROUTKIN
	add_child(view)
	return view


func test_rainbow_sets_shader_material() -> void:
	var view := _make_view()
	view.rainbow = true
	assert_object(view.material).is_not_null()
	var mat := view.material as ShaderMaterial
	assert_bool(mat.get_shader_parameter("rainbow_on")).is_true()
	view.rainbow = false
	assert_bool(mat.get_shader_parameter("rainbow_on")).is_false()


func test_hit_flash_starts_and_cooldown_limits_flashes() -> void:
	var view := _make_view()
	view.rainbow = true
	view.play_hit()
	var mat := view.material as ShaderMaterial
	var first: int = view._last_flash_msec
	view.play_hit()
	assert_int(view._last_flash_msec).is_equal(first)
	assert_float(mat.get_shader_parameter("flash")).is_equal(1.0)


func test_defeat_pop_finishes_and_hides() -> void:
	var view := _make_view()
	view.scale = Vector2(2, 2)
	var monitor := monitor_signals(view)
	view.play_defeat()
	assert_bool(view.is_defeated()).is_true()
	await assert_signal(monitor).is_emitted("defeat_finished")
	assert_bool(view.visible).is_false()
	view.reset()
	assert_bool(view.is_defeated()).is_false()
	assert_bool(view.visible).is_true()
	assert_vector(view.scale).is_equal(Vector2(2, 2))
	assert_float(view.modulate.a).is_equal(1.0)


func test_hit_flash_works_without_rainbow() -> void:
	var view := _make_view()
	assert_bool(view.rainbow).is_false()
	view.play_hit()
	var mat := view.material as ShaderMaterial
	assert_object(mat).is_not_null()
	assert_float(mat.get_shader_parameter("flash")).is_equal(1.0)


func test_reset_mid_pop_stops_the_pop() -> void:
	var view := _make_view()
	view.scale = Vector2(1.5, 1.5)
	var monitor := monitor_signals(view)
	view.play_defeat()
	await get_tree().create_timer(0.05).timeout
	view.reset()
	await get_tree().create_timer(0.4).timeout
	await assert_signal(monitor).wait_until(50).is_not_emitted("defeat_finished")
	assert_bool(view.visible).is_true()
	assert_vector(view.scale).is_equal(Vector2(1.5, 1.5))
	assert_float(view.modulate.a).is_equal(1.0)


func test_reset_keeps_caller_scale_when_never_defeated() -> void:
	var view := _make_view()
	view.scale = Vector2(1.6, 1.6)
	view.reset()
	assert_vector(view.scale).is_equal(Vector2(1.6, 1.6))


func test_effects_outside_tree_do_not_crash() -> void:
	var view: CreatureView = auto_free(CreatureView.new())
	view.creature = SPROUTKIN
	view.play_hit()
	view.play_hit()
	view.play_defeat()
	assert_bool(view.is_defeated()).is_true()


func _area(poly: PackedVector2Array) -> float:
	var a := 0.0
	for i in poly.size():
		a += poly[i].cross(poly[(i + 1) % poly.size()])
	return absf(a) / 2.0


func test_every_body_shape_has_lit_and_shadow_parts() -> void:
	var view: CreatureView = auto_free(CreatureView.new())
	for shape in CreatureRecipe.BodyShape.values():
		var body := view._body_points(shape, 22.0)
		var lit_area := 0.0
		for piece in view.lit_pieces(body, 22.0):
			lit_area += _area(piece)
		assert_float(lit_area).is_greater(0.0)
		# Lit part is smaller than the body, so a shadow crescent remains.
		assert_float(lit_area).is_less(_area(body) * 0.98)
		assert_float(lit_area).is_greater(_area(body) * 0.4)


func test_rainbow_shader_does_not_double_apply_colour() -> void:
	# Regression: COLOR already includes the texture; multiplying again darkened and over-saturated the creature.
	var code: String = CreatureView.RAINBOW_SHADER.code
	assert_bool(code.contains("texture(TEXTURE, UV) * COLOR")).is_false()
	assert_bool(code.contains("outline_value")).is_true()
