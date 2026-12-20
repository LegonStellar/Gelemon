extends GdUnitTestSuite
## P5-8: creatures are drawn once per density into shared textures (CreatureBakeCache) and
## CreatureViews show those frames instead of drawing their shapes every frame. The wobble, blink,
## ripple, hit flash, rainbow and defeat pop must keep working.

const MOSSLING := preload("res://data/creatures/mossling.tres")
const SPROUTKIN := preload("res://data/creatures/sproutkin.tres")


func _view(def: CreatureDef, parent: Node = null) -> CreatureView:
	var view: CreatureView = auto_free(CreatureView.new())
	view.creature = def
	if parent == null:
		add_child(view)
	else:
		parent.add_child(view)
	return view


## Redraws the views and draws every waiting frame until they all show baked frames.
func _bake(views: Array[CreatureView]) -> void:
	for i in 10:
		for view in views:
			view.queue_redraw()
		await await_idle_frame()
		var cache := CreatureBakeCache.shared()
		if cache != null and cache.is_inside_tree():
			cache.flush()
		var all := true
		for view in views:
			all = all and view.is_baked()
		if all:
			return


func test_views_of_one_creature_share_one_set_of_frames() -> void:
	var a := _view(SPROUTKIN)
	var b := _view(SPROUTKIN)
	await _bake([a, b])
	assert_bool(a.is_baked()).is_true()
	assert_bool(b.is_baked()).is_true()
	assert_object(a._baked).is_same(b._baked)
	# Shadow, then open-eyed and blinking bodies: one ripple step for a body that does not ripple.
	assert_int(a._baked.phases).is_equal(1)
	assert_int(a._baked.textures.size()).is_equal(3)
	# Both views use the one shared material, so they batch.
	assert_object(a.material).is_same(CreatureView.baked_material(false))
	assert_object(b.material).is_same(a.material)


func test_rippling_body_gets_ripple_and_blink_frames() -> void:
	var view := _view(MOSSLING)
	await _bake([view])
	var frames := view._baked
	assert_int(frames.phases).is_equal(CreatureBakeCache.RIPPLE_FRAMES)
	assert_int(frames.textures.size()).is_equal(1 + CreatureBakeCache.RIPPLE_FRAMES * 2)
	assert_int(frames.body_index(0, false)).is_equal(1)
	assert_int(frames.body_index(3, true)).is_equal(1 + CreatureBakeCache.RIPPLE_FRAMES + 3)


func test_baked_frames_are_drawn_once_and_never_again() -> void:
	var view := _view(SPROUTKIN)
	await _bake([view])
	var cache := CreatureBakeCache.shared()
	var sources := _sources_of(cache, view._baked, SPROUTKIN)
	assert_int(sources.size()).is_equal(3)
	for source in sources:
		# Held still and drawn live into the page; never processed, so never drawn again.
		assert_bool(source.live).is_true()
		assert_bool(source.is_processing()).is_false()
	# Showing the creature again, in more views, draws nothing new.
	var more: Array[CreatureView] = [view, _view(SPROUTKIN), _view(SPROUTKIN)]
	await _bake(more)
	assert_int(cache.pending()).is_equal(0)
	assert_int(_sources_of(cache, view._baked, SPROUTKIN).size()).is_equal(3)


func test_body_parts_split_shadow_and_blink() -> void:
	var view: CreatureView = auto_free(CreatureView.new())
	view.creature = SPROUTKIN
	view.hold_part(CreatureView.Part.BODY, 0.0, true)
	assert_bool(view.is_blinking()).is_true()
	assert_float(view.wobble_speed).is_equal(0.0)
	view.hold_part(CreatureView.Part.BODY, 0.0, false)
	# Time 0 is inside the blink window, but the frame is forced open.
	assert_bool(view.is_blinking()).is_false()
	var live: CreatureView = auto_free(CreatureView.new())
	live._time = CreatureView.BLINK_PERIOD + CreatureView.BLINK_TIME / 2.0
	assert_bool(live.is_blinking()).is_true()


func test_rainbow_and_flash_use_the_premultiplied_shader() -> void:
	var view := _view(SPROUTKIN)
	await _bake([view])
	view.rainbow = true
	assert_object(view.material).is_same(CreatureView.baked_material(true))
	assert_bool(CreatureView.baked_material(true).get_shader_parameter("rainbow_on")).is_true()
	assert_bool(CreatureView.baked_material(false).get_shader_parameter("rainbow_on")).is_false()
	# A flash needs the view's own material for its length, then it shares again.
	view._set_flash(0.5)
	var mat := view.material as ShaderMaterial
	assert_object(mat).is_not_same(CreatureView.baked_material(true))
	assert_object(mat.shader).is_same(CreatureView.BAKED_SHADER)
	assert_float(float(mat.get_shader_parameter("flash"))).is_equal(0.5)
	assert_bool(mat.get_shader_parameter("rainbow_on")).is_true()
	view._set_flash(0.0)
	assert_object(view.material).is_same(CreatureView.baked_material(true))


func test_hit_flash_still_flashes_a_baked_view() -> void:
	var view := _view(SPROUTKIN)
	await _bake([view])
	view.play_hit()
	var mat := view.material as ShaderMaterial
	assert_float(float(mat.get_shader_parameter("flash"))).is_equal(1.0)


func test_defeat_pop_and_faded_views_draw_live() -> void:
	var view := _view(SPROUTKIN)
	await _bake([view])
	view.play_defeat()
	view.queue_redraw()
	await await_idle_frame()
	assert_bool(view.is_baked()).is_false()
	# Live drawing goes back to the view's own material, which carries the flash.
	assert_object((view.material as ShaderMaterial).shader).is_same(CreatureView.RAINBOW_SHADER)
	var holder: Node2D = auto_free(Node2D.new())
	add_child(holder)
	var faded := _view(SPROUTKIN, holder)
	await _bake([faded])
	assert_bool(faded.is_baked()).is_true()
	holder.modulate.a = 0.5
	assert_bool(faded.is_opaque()).is_false()
	faded.queue_redraw()
	await await_idle_frame()
	assert_bool(faded.is_baked()).is_false()


func test_live_views_never_bake() -> void:
	var view := _view(SPROUTKIN)
	view.live = true
	for i in 3:
		view.queue_redraw()
		await await_idle_frame()
	assert_bool(view.is_baked()).is_false()


func test_pixel_density_follows_parents_but_not_the_defeat_pop() -> void:
	var holder: Node2D = auto_free(Node2D.new())
	holder.scale = Vector2(2.0, 2.0)
	add_child(holder)
	var view := _view(SPROUTKIN, holder)
	var base := view.pixel_density()
	holder.scale = Vector2(3.0, 3.0)
	assert_float(view.pixel_density()).is_equal_approx(base * 1.5, 0.0001)
	view._defeated = true
	view._rest_scale = Vector2.ONE
	view.scale = Vector2(1.25, 1.25)
	assert_float(view.pixel_density()).is_equal_approx(base * 1.5, 0.0001)


func test_density_steps_round_up() -> void:
	for d in [0.3, 0.9, 1.0, 1.37, 2.0, 3.1]:
		var step := CreatureBakeCache.density_step(d)
		assert_float(CreatureBakeCache.step_density(step)).is_greater_equal(d - 0.0001)
		assert_float(CreatureBakeCache.step_density(step - 1)).is_less(d)
	assert_float(CreatureBakeCache.step_density(CreatureBakeCache.density_step(1.0))).is_equal_approx(1.0, 0.0001)


func test_frames_wait_for_their_page_then_fall_back_to_a_ready_density() -> void:
	var cache: CreatureBakeCache = auto_free(CreatureBakeCache.new())
	add_child(cache)
	assert_object(cache.frames(SPROUTKIN, 1.0)).is_null()
	assert_int(cache.pending()).is_equal(3)
	cache.flush()
	await await_idle_frame()
	await await_idle_frame()
	var one := cache.frames(SPROUTKIN, 1.0)
	assert_object(one).is_not_null()
	# A new density is drawn later; meanwhile the ready one stands in.
	assert_object(cache.frames(SPROUTKIN, 2.0)).is_same(one)
	# Too big to bake: the view draws live.
	assert_object(cache.frames(SPROUTKIN, DrawingBake.MAX_DENSITY * 2.0)).is_null()


func test_paused_views_keep_their_pages_and_freed_ones_let_them_go() -> void:
	var cache: CreatureBakeCache = auto_free(CreatureBakeCache.new())
	add_child(cache)
	var held := cache._start(SPROUTKIN, 0)
	cache.flush()
	# A view shows these frames; it may be paused (never drawn, never asking again).
	CreatureBakeCache.hold(held)
	var first_page: DrawingBake = cache._pages[0].bake
	# Other creatures at other densities fill more pages than the cache keeps.
	var step := 1
	while cache.page_count() <= CreatureBakeCache.MAX_PAGES + 1:
		cache._start(MOSSLING, step)
		step += 1
	cache.flush()
	var long_ago := Engine.get_process_frames() - CreatureBakeCache.KEEP_FRAMES * 10
	for fs: CreatureBakeCache.Frames in cache._frames.values():
		fs.last_used = long_ago
	for i in 10:
		cache._evict()
	assert_int(cache.page_count()).is_equal(CreatureBakeCache.MAX_PAGES)
	assert_bool(held.valid).is_true()
	assert_bool(is_instance_valid(first_page) and not first_page.is_queued_for_deletion()).is_true()
	# Once no view holds them, the page can go.
	CreatureBakeCache.release(held)
	cache._start(MOSSLING, step)
	cache.flush()
	for fs: CreatureBakeCache.Frames in cache._frames.values():
		fs.last_used = long_ago
	for i in 10:
		cache._evict()
	assert_bool(held.valid).is_false()
	assert_bool(first_page.is_queued_for_deletion()).is_true()


func test_views_hold_their_frames_while_shown() -> void:
	var holder: Node2D = auto_free(Node2D.new())
	add_child(holder)
	var view := _view(SPROUTKIN, holder)
	await _bake([view])
	var frames := view._baked
	var users := frames.users
	assert_int(users).is_greater(0)
	# Paused like the arena under an overlay: still held.
	holder.process_mode = Node.PROCESS_MODE_DISABLED
	await await_idle_frame()
	assert_int(frames.users).is_equal(users)
	holder.remove_child(view)
	assert_int(frames.users).is_equal(users - 1)
	holder.add_child(view)


func test_party_portraits_and_arena_share_a_few_pages() -> void:
	var cache: CreatureBakeCache = auto_free(CreatureBakeCache.new())
	add_child(cache)
	var defs: Array[CreatureDef] = []
	for id: StringName in [&"mossling", &"sproutkin", &"lumenray", &"magmawyrm", &"yetiking", &"cindermite"]:
		defs.append(Content.creature(id))
	# Arena units at one density, portraits at the scale PartySlot fits each recipe size to.
	for def in defs:
		cache.frames(def, 1.4 * CreatureView.BAKE_SUPERSAMPLE)
	for size in [0.85, 1.0, 1.1, 1.35]:
		var fit := PartySlot.portrait_fit(size)
		for def in defs:
			cache.frames(def, float(fit.scale) * CreatureView.BAKE_SUPERSAMPLE)
	cache.flush()
	assert_int(cache.page_count()).is_less_equal(2)
	var area := 0.0
	for page in cache._pages:
		area += float(page.bake.size.x * page.bake.size.y)
	assert_float(area).is_less_equal(2.0 * CreatureBakeCache.PAGE_SIZE * CreatureBakeCache.PAGE_SIZE)


func test_frames_a_little_bigger_are_used_instead_of_drawing_more() -> void:
	var cache: CreatureBakeCache = auto_free(CreatureBakeCache.new())
	add_child(cache)
	cache.frames(SPROUTKIN, CreatureBakeCache.step_density(4))
	cache.flush()
	await await_idle_frame()
	await await_idle_frame()
	var big := cache.frames_at(SPROUTKIN, 4)
	assert_object(cache.frames(SPROUTKIN, CreatureBakeCache.step_density(4 - CreatureBakeCache.REUSE_STEPS))).is_same(big)
	assert_int(cache.pending()).is_equal(0)
	assert_int(cache.steps().size()).is_equal(1)


## The views drawn into the pages of `frames` (one density) for `def`.
func _sources_of(cache: CreatureBakeCache, frames: CreatureBakeCache.Frames, def: CreatureDef) -> Array[CreatureView]:
	var out: Array[CreatureView] = []
	for page in cache.get_children():
		var bake := page as DrawingBake
		if bake == null or not frames.textures.has(bake.get_texture()):
			continue
		for item in bake.drawings():
			var source := item as CreatureView
			if source != null and source.creature == def:
				out.append(source)
	return out
