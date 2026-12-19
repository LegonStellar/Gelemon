extends GdUnitTestSuite

const SPROUTKIN := preload("res://data/creatures/sproutkin.tres")


func _make_view() -> CreatureView:
	var view: CreatureView = auto_free(CreatureView.new())
	view.creature = SPROUTKIN
	add_child(view)
	return view


func test_rainbow_sets_shader_material() -> void:
	var view := _make_view()
	assert_object(view.material).is_null()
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
	assert_float(view.modulate.a).is_equal(1.0)


func test_all_body_shapes_draw_without_error() -> void:
	for shape in CreatureRecipe.BodyShape.values():
		var def: CreatureDef = SPROUTKIN.duplicate(true)
		def.recipe.body_shape = shape
		var view: CreatureView = auto_free(CreatureView.new())
		view.creature = def
		add_child(view)
		view.queue_redraw()
		await get_tree().process_frame
		assert_int(view._body_points(shape, 22.0).size()).is_greater(10)


func test_rainbow_shader_does_not_double_apply_colour() -> void:
	# Regression: COLOR already includes the texture; multiplying again darkened and over-saturated the creature.
	var code: String = CreatureView.RAINBOW_SHADER.code
	assert_bool(code.contains("texture(TEXTURE, UV) * COLOR")).is_false()
	assert_bool(code.contains("outline_value")).is_true()
