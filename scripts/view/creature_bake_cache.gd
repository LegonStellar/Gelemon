class_name CreatureBakeCache
extends Node
## Shared textures of every creature drawing (P5-8). Drawing a creature's shapes is many draw
## calls and about a millisecond of script, so redrawing every CreatureView each frame made the
## arena slow. Each CreatureDef is drawn here once per pixel density, in its rest pose, into
## shared atlas pages (DrawingBake), and CreatureViews show those frames:
## - one ground shadow frame;
## - the body with open eyes and with closed eyes (the blink);
## - BLOB bodies, whose outline ripples with time, have RIPPLE_FRAMES of each.
## Wobble, hit squash and the defeat pop are transforms of the frames, and rainbow and the hit
## flash are done by the shared premultiplied shader, so nothing is drawn again per frame.
##
## Densities come in steps of 2^(1/DENSITY_STEPS), rounded up, so a frame is never shown bigger
## than it was drawn. A creature already drawn at a step up to REUSE_STEPS above the one asked for
## is shown from that one instead of drawing another. Frames of every density share the same
## pages (each frame's drawing is scaled into its own spot), so a new density costs only its
## frames, not a page.
##
## Frames are drawn a few at a time (BAKE_BUDGET per frame). Until a creature's frames are ready,
## frames() gives the nearest ready density, or null: the view then draws its shapes itself.
## Views hold the frames they show (hold() / release()); a page is freed only when no view holds
## any frames on it and none were asked for in KEEP_FRAMES, and only while more than MAX_PAGES are
## in use. A paused view keeps holding its frames, so its pages stay.
##
## The cache adds itself to the scene tree root the first time it is used (shared(), called from
## CreatureView._draw(); no autoload).

## Frames of one creature at one density.
class Frames:
	extends RefCounted
	## The pixel density the frames were drawn at.
	var density: float = 1.0
	## Number of ripple steps of the body (1 unless the body ripples).
	var phases: int = 1
	## Page texture of each frame, its source rect on the page (pixels), and where it goes
	## relative to the body centre (logical units). Frame order: shadow, then the open-eyed
	## bodies (one per phase), then the blinking bodies.
	var textures: Array[Texture2D] = []
	var sources: Array[Rect2] = []
	var rect: Rect2 = Rect2()
	## Process frame from which every frame of this set is drawn on its page.
	var ready_frame: int = -1
	## False once its pages were freed, or the set was given up before it was drawn.
	var valid: bool = true
	## Its key in the cache.
	var key: String = ""
	## Views showing these frames, and the process frame they were last asked for.
	var users: int = 0
	var last_used: int = 0

	## True when every frame is on its page and drawn.
	func is_ready() -> bool:
		return valid and ready_frame >= 0 and Engine.get_process_frames() >= ready_frame

	## Index of the body frame for ripple `phase` (0 .. phases - 1), blinking or not.
	func body_index(phase: int, blink: bool) -> int:
		return 1 + phase + (phases if blink else 0)


## One atlas page with simple shelf packing.
class Page:
	extends RefCounted
	var bake: DrawingBake
	## Frame sets with at least one frame on this page.
	var sets: Array[Frames] = []
	## Views added this process frame (drawn this frame); hidden on the next one.
	var fresh: Array[CreatureView] = []
	var fresh_frame: int = -1
	var cursor: Vector2 = Vector2.ZERO
	var shelf_height: float = 0.0

	## Top-left pixel corner for a frame of `size` pixels, or (-1, -1) if the page is full.
	func place(size: Vector2) -> Vector2:
		var limit := float(PAGE_SIZE)
		if cursor.x + size.x > limit:
			cursor = Vector2(0.0, cursor.y + shelf_height)
			shelf_height = 0.0
		if cursor.y + size.y > limit or size.x > limit:
			return Vector2(-1.0, -1.0)
		var corner := cursor
		cursor.x += size.x
		shelf_height = maxf(shelf_height, size.y)
		return corner

	## True when no view holds frames on this page and none were asked for since `since`.
	func is_unused(since: int) -> bool:
		for fs in sets:
			if fs.valid and (fs.users > 0 or fs.last_used > since):
				return false
		return true


## Width and height of an atlas page in pixels.
const PAGE_SIZE := 2048
## Frames drawn into the pages per process frame, so a new creature or zoom level never stalls.
const BAKE_BUDGET := 8
## Ripple steps baked for bodies whose outline ripples (BLOB): one turn of the ripple is TAU s.
const RIPPLE_FRAMES := 16
## Density steps per doubling.
const DENSITY_STEPS := 4
## Frames drawn up to this many steps above the wanted one are used instead of drawing more.
const REUSE_STEPS := 2
## Pages kept before unused ones are freed.
const MAX_PAGES := 3
## Frames asked for within this many process frames count as in use.
const KEEP_FRAMES := 30
## Empty pixels round every frame, so neighbours never bleed in when filtered.
const FRAME_PADDING := 2.0
## Frames are drawn this many process frames after they are added (the page renders once).
const RENDER_DELAY := 1

static var _shared: CreatureBakeCache

var _pages: Array[Page] = []
## "id@step" -> Frames.
var _frames: Dictionary[String, Frames] = {}
## Frames still to draw: [Frames, Page, CreatureDef, frame index, position on the page].
## The views are made only when drawn, so nothing waits outside the tree.
var _queue: Array = []


## The shared cache, added to the scene tree root if needed. Null in the editor or with no tree.
static func shared() -> CreatureBakeCache:
	if Engine.is_editor_hint():
		return null
	if _shared != null and is_instance_valid(_shared):
		return _shared
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	_shared = CreatureBakeCache.new()
	_shared.name = "CreatureBakeCache"
	# Views ask from _draw(), after the tree has set its nodes up, so the root is free to take
	# a child now (a deferred add would leave the cache outside the tree for a frame).
	tree.root.add_child(_shared)
	return _shared


## The density step for a density: the smallest 2^(n / DENSITY_STEPS) at or above it.
static func density_step(density: float) -> int:
	return ceili(log(maxf(density, DrawingBake.MIN_DENSITY)) / log(2.0) * DENSITY_STEPS - 0.001)


## The density of a step.
static func step_density(step: int) -> float:
	return pow(2.0, float(step) / DENSITY_STEPS)


## Number of ripple frames a creature needs.
static func ripple_phases(def: CreatureDef) -> int:
	if def != null and def.recipe != null and def.recipe.body_shape == CreatureRecipe.BodyShape.BLOB:
		return RIPPLE_FRAMES
	return 1


## A view starts showing `fs` (null is ignored).
static func hold(fs: Frames) -> void:
	if fs != null:
		fs.users += 1


## A view stops showing `fs` (null is ignored).
static func release(fs: Frames) -> void:
	if fs != null:
		fs.users = maxi(fs.users - 1, 0)


## Ready frames of `def` for showing at `density` pixels per unit. Uses frames drawn (or being
## drawn) from the wanted density step up to REUSE_STEPS above it; otherwise starts drawing the
## wanted step. Until they are ready it gives the nearest ready step (bigger first), or null. Densities above
## DrawingBake.MAX_DENSITY are never baked (null).
func frames(def: CreatureDef, density: float) -> Frames:
	if def == null or def.recipe == null or density > DrawingBake.MAX_DENSITY or not is_inside_tree():
		return null
	var now := Engine.get_process_frames()
	var step := density_step(density)
	# A step a little bigger, drawn or on its way, serves too.
	var wanted: Frames = null
	for reuse in range(step, step + REUSE_STEPS + 1):
		var near := _frames.get(_key(def.id, reuse)) as Frames
		if near == null:
			continue
		near.last_used = now
		if near.is_ready():
			return near
		if wanted == null:
			wanted = near
	if wanted == null:
		wanted = _start(def, step)
	wanted.last_used = now
	var best: Frames = null
	var best_score := INF
	for fs: Frames in _frames.values():
		if not fs.is_ready() or not fs.key.begins_with(String(def.id) + "@"):
			continue
		var other := density_step(fs.density)
		# Prefer steps above the wanted one (shrunk, never blown up), nearest first.
		var score := float(other - step) if other >= step else 1000.0 + float(step - other)
		if score < best_score:
			best_score = score
			best = fs
	if best != null:
		best.last_used = now
	return best


## Number of frames still waiting to be drawn.
func pending() -> int:
	return _queue.size()


## Draws every waiting frame now (tests, and screens that want everything at once).
func flush() -> void:
	while not _queue.is_empty():
		_bake_next()


## Every density step with frames.
func steps() -> Array[int]:
	var out: Array[int] = []
	for fs: Frames in _frames.values():
		var step := density_step(fs.density)
		if not out.has(step):
			out.append(step)
	return out


## Number of atlas pages in use.
func page_count() -> int:
	return _pages.size()


## The frames of `def` at density step `step`, or null.
func frames_at(def: CreatureDef, step: int) -> Frames:
	return _frames.get(_key(def.id, step)) as Frames


func _process(_delta: float) -> void:
	_hide_drawn()
	for i in BAKE_BUDGET:
		if _queue.is_empty():
			break
		_bake_next()
	_evict()


func _key(id: StringName, step: int) -> String:
	return "%s@%d" % [id, step]


func _start(def: CreatureDef, step: int) -> Frames:
	var fs := Frames.new()
	fs.key = _key(def.id, step)
	fs.density = step_density(step)
	fs.phases = ripple_phases(def)
	fs.last_used = Engine.get_process_frames()
	var d := fs.density
	var r := CreatureView.body_radius(def)
	var pad := Palette.OUTLINE_WIDTH + FRAME_PADDING
	# Whole pixels for the body centre, so frames sit on the screen's pixel grid at 1:1.
	var centre := Vector2(ceilf((CreatureView.EXTENT_HALF_WIDTH * r + pad) * d),
			ceilf((CreatureView.EXTENT_UP * r + pad) * d))
	var size := centre + Vector2(ceilf((CreatureView.EXTENT_HALF_WIDTH * r + pad) * d),
			ceilf((CreatureView.EXTENT_DOWN * r + pad) * d))
	fs.rect = Rect2(-centre / d, size / d)
	var count := 1 + fs.phases * 2
	for i in count:
		var spot := _place(size)
		var page: Page = spot[0]
		var source := Rect2(spot[1], size)
		if not page.sets.has(fs):
			page.sets.append(fs)
		fs.textures.append(page.bake.get_texture())
		fs.sources.append(source)
		_queue.append([fs, page, def, i, source.position + centre])
	_frames[fs.key] = fs
	return fs


## [Page, pixel corner] for a frame of `size` pixels, adding a page if needed.
func _place(size: Vector2) -> Array:
	if not _pages.is_empty():
		var last: Page = _pages[_pages.size() - 1]
		var corner := last.place(size)
		if corner.x >= 0.0:
			return [last, corner]
	var page := Page.new()
	page.bake = DrawingBake.new()
	add_child(page.bake)
	# Pixels as units: every frame's drawing is scaled to its own density in its spot.
	page.bake.setup(Vector2.ONE * PAGE_SIZE, 1.0)
	# Cleared on its first render only: later renders draw just the new frames over the old
	# ones (drawn frames are hidden), so adding a frame never redraws the whole page.
	page.bake.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	_pages.append(page)
	return [page, page.place(size)]


func _bake_next() -> void:
	var job: Array = _queue.pop_front()
	var fs: Frames = job[0]
	var page: Page = job[1]
	# Give up on frames nobody asked for lately (zoom steps passed through on the way).
	if fs.valid and fs.users == 0 and Engine.get_process_frames() - fs.last_used > KEEP_FRAMES:
		fs.valid = false
		_frames.erase(fs.key)
	if not fs.valid or not is_instance_valid(page.bake):
		return
	var view := _source(job[2], job[3], fs.phases, fs.density, job[4])
	page.bake.add_drawing(view)
	page.fresh.append(view)
	page.fresh_frame = Engine.get_process_frames()
	# The set is ready once its last frame is drawn; frames of one set are queued together.
	var waiting := false
	for other in _queue:
		if other[0] == fs:
			waiting = true
			break
	if not waiting:
		fs.ready_frame = Engine.get_process_frames() + RENDER_DELAY


## Hides the views drawn on an earlier frame: the page keeps their pixels (it is never cleared
## again) and does not draw them again.
func _hide_drawn() -> void:
	var now := Engine.get_process_frames()
	for page in _pages:
		if page.fresh.is_empty() or page.fresh_frame >= now:
			continue
		for view in page.fresh:
			view.visible = false
		page.fresh.clear()


## The held view that draws frame `index` (shadow, open bodies, blinking bodies) of `def`,
## scaled to `density`, with its body centre at pixel `at`.
func _source(def: CreatureDef, index: int, phases: int, density: float, at: Vector2) -> CreatureView:
	var view := CreatureView.new()
	view.creature = def
	view.live = true
	if index == 0:
		view.hold_part(CreatureView.Part.SHADOW, 0.0, false)
	else:
		var body := index - 1
		var phase := body % phases
		view.hold_part(CreatureView.Part.BODY, TAU * phase / phases, body >= phases)
	view.position = at
	view.scale = Vector2.ONE * density
	return view


## Frees the oldest page nobody uses while more than MAX_PAGES are in use. The newest page,
## which takes new frames, is kept.
func _evict() -> void:
	if _pages.size() <= MAX_PAGES:
		return
	var since := Engine.get_process_frames() - KEEP_FRAMES
	for i in _pages.size() - 1:
		var page := _pages[i]
		if not page.is_unused(since):
			continue
		for fs in page.sets:
			fs.valid = false
			_frames.erase(fs.key)
		# Frames of those sets on other pages are dropped with them; the space stays until
		# that page goes too.
		page.bake.queue_free()
		_pages.remove_at(i)
		return
