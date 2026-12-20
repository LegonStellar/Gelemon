class_name Arena
extends Node2D
## Arena screen: the current area's isometric ground, the player's team and the camera.
## Spawner (P2-3) and team units (P2-4) add their nodes here and use the tile helpers below.
## The root is y-sorted, and so are Props, Team and Spawner, so enemies, team units and tall
## props sort by height together: whoever touches the ground lower on screen draws in front.
## Each sorts by the bottom of its shadow (P2-13): a creature's view hangs under a Footing node
## there (CreatureView.anchor_on_ground) while the creature's position stays its body centre,
## and a DecorProp sits there itself (ArenaDecor.ground_offset). Ground sits below them
## (z_index -1); projectiles, pulse rings and drops above them (z_index 1).

## Group every enemy node joins. Team units target nodes in it (see TeamTargets).
const ENEMY_GROUP := &"enemies"

@onready var ground: TileMapLayer = $Ground
## Solid decorations live here, y-sorted with the Team and Spawner nodes (see ArenaDecor).
@onready var props: Node2D = $Props
@onready var decor: ArenaDecor = $Decor
@onready var background: ArenaBackground = $Background
@onready var team: TeamSquad = $Team
@onready var camera: ArenaCamera = $Camera
@onready var spawner: Spawner = $Spawner
@onready var hud: ArenaHud = $Hud

## Id of the area the ground was built for.
var area_id: StringName


func _ready() -> void:
	EventBus.area_changed.connect(_on_area_changed)
	# Loading a save changes current_area without area_changed; game_loaded covers it.
	# GameState.new_game() emits area_changed itself.
	EventBus.game_loaded.connect(sync_to_current_area)
	build(GameState.current_area)
	hud.attach(self)
	get_viewport().size_changed.connect(update_view_inset)
	# Material drops fly to their counter in the HUD (world position, so the camera can move).
	spawner.pickup_target = hud.counter_world_position


## Rebuilds the ground for an area: its tile ramp, grid size and decorations.
func build(id: StringName) -> void:
	var def := Content.area(id)
	if def == null:
		push_error("Arena: unknown area '%s'" % id)
		return
	area_id = id
	ground.clear()
	ground.tile_set = IsoTiles.build_tile_set(def.tile_ramp)
	# Same area id -> same layout every visit.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(id))
	for y in def.grid_size.y:
		for x in def.grid_size.x:
			var variant := IsoTiles.pick_variant(rng.randf())
			ground.set_cell(Vector2i(x, y), IsoTiles.SOURCE_ID, IsoTiles.atlas_coords(variant))
	background.set_ramp(def.tile_ramp)
	decor.tall_parent = props
	decor.rebuild(def, cell_to_world, board_polygon())
	camera.bounds = world_bounds()
	camera.top_inset = hud.top_bar_height()
	camera.reset_view()
	team.clear_effects()
	team.board = board_polygon()
	team.place_at(camera.bounds.get_center())


## Tells the camera how tall the HUD's area bar is, so the board is framed below it.
## Called on window resize; the view keeps its place and is only re-clamped.
func update_view_inset() -> void:
	camera.top_inset = hud.top_bar_height()


## Rebuilds the ground if GameState.current_area is not the area it was built for.
## Either way, shots and pulse rings in flight are cleared (the Spawner clears its own
## enemies and drops on game_loaded).
func sync_to_current_area() -> void:
	if GameState.current_area != area_id:
		build(GameState.current_area)
	else:
		team.clear_effects()


## Cells blocked by solid decorations, as a set (cell -> true). Enemies never spawn there;
## team units are not affected.
func blocked_cells() -> Dictionary:
	return decor.blocked_cells()


## Every ground cell (no particular order).
func tile_cells() -> Array[Vector2i]:
	return ground.get_used_cells()


## World position of the centre of a cell's top face.
func cell_to_world(cell: Vector2i) -> Vector2:
	return ground.to_global(ground.map_to_local(cell))


## Cell under a world position.
func world_to_cell(world_pos: Vector2) -> Vector2i:
	return ground.local_to_map(ground.to_local(world_pos))


## Outline of the board's top faces in world space: the convex hull of the corner cells'
## diamonds. Unlike world_bounds() it leaves out the empty corners around the diamond.
func board_polygon() -> PackedVector2Array:
	var cells := tile_cells()
	if cells.is_empty():
		return PackedVector2Array()
	var half := Vector2(IsoTiles.TILE_SIZE) / 2.0
	var corners := PackedVector2Array()
	for cell in cells:
		var center := cell_to_world(cell)
		corners.append_array([center + Vector2(half.x, 0.0), center - Vector2(half.x, 0.0),
				center + Vector2(0.0, half.y), center - Vector2(0.0, half.y)])
	var hull := Geometry2D.convex_hull(corners)
	# convex_hull repeats the first point at the end.
	if hull.size() > 1 and hull[0] == hull[hull.size() - 1]:
		hull.remove_at(hull.size() - 1)
	return hull


## World rectangle covering every ground tile (top faces).
func world_bounds() -> Rect2:
	var cells := tile_cells()
	if cells.is_empty():
		return Rect2()
	var half := Vector2(IsoTiles.TILE_SIZE) / 2.0
	var rect := Rect2(cell_to_world(cells[0]), Vector2.ZERO)
	for cell in cells:
		var center := cell_to_world(cell)
		rect = rect.expand(center - half).expand(center + half)
	return rect


func _on_area_changed(id: StringName) -> void:
	build(id)
