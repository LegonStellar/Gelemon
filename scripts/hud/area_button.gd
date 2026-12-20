class_name AreaButton
extends BaseButton
## One square of the arena's area bar (P3-5), styled like a TeamCard. A locked area shows the
## same "?" face as an undiscovered creature. An unlocked area shows one ground tile of the
## area (IsoTiles) with a small decoration from its own AreaDef.decorations (ArenaDecor).
## The current area gets the highlighted frame. Pressing it is handled by AreaBar.

const SIZE := TeamCard.SIZE
## Scale of the ground tile inside the card.
const TILE_SCALE := 1.0
## Scale of the decoration on the tile.
const DECOR_SCALE := 0.55
## Gap between the bottom of the tile block and the bottom of the card.
const TILE_BOTTOM_GAP := 14.0
## Decoration kinds in order of preference: the first one the area lists is drawn.
const DECOR_PREFERENCE: Array[ArenaDecor.Kind] = [
	ArenaDecor.Kind.TREE, ArenaDecor.Kind.CORAL, ArenaDecor.Kind.CACTUS,
	ArenaDecor.Kind.PILLAR, ArenaDecor.Kind.PINE, ArenaDecor.Kind.CRYSTAL,
	ArenaDecor.Kind.BUSH, ArenaDecor.Kind.FLOWER, ArenaDecor.Kind.ROCK, ArenaDecor.Kind.GRASS,
]
## Tile variant used when the area lists no decoration: a tile with its own small flowers.
const FALLBACK_TILE := IsoTiles.Variant.FLOWER

var area: AreaDef
var unlocked: bool = false
var current: bool = false


func _init() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	size = custom_minimum_size
	focus_mode = Control.FOCUS_NONE
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


## Shows an area and reads its lock state from GameState.
func show_area(def: AreaDef) -> void:
	area = def
	refresh()


## Re-reads lock and current state from GameState.
func refresh() -> void:
	if area == null:
		return
	unlocked = GameState.unlocked_areas.has(area.id)
	current = GameState.current_area == area.id
	disabled = not unlocked or current
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not disabled else Control.CURSOR_ARROW
	tooltip_text = tooltip_for()
	queue_redraw()


## Hover text: the area name, its difficulty and state, or the skill that unlocks it.
func tooltip_for() -> String:
	if area == null:
		return ""
	if not unlocked:
		var skill := Content.skill(area.unlock_skill_id)
		return "Locked area" + ("\nUnlocked by skill: %s" % skill.display_name if skill != null else "")
	var lines: Array[String] = [area.display_name, "Enemy HP x%s" % NumberFormat.short(area.enemy_difficulty())]
	lines.append("You are here" if current else "Click to travel here")
	return "\n".join(lines)


## Decoration kind drawn for an area: the first of DECOR_PREFERENCE its data lists, or -1.
static func decoration_kind(def: AreaDef) -> int:
	for kind in DECOR_PREFERENCE:
		var kind_name: StringName = ArenaDecor.KIND_NAMES.find_key(kind)
		var count: Variant = def.decorations.get(kind_name, def.decorations.get(String(kind_name), 0))
		if int(count) > 0:
			return kind
	return -1


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, Vector2(SIZE, SIZE))
	if area == null or not unlocked:
		TeamCard.draw_card_face(self, rect, TeamCard.LOCKED_TEXT)
		TeamCard.draw_card_frame(self, rect)
		return
	TeamCard.draw_card_face(self, rect, "")
	var kind := decoration_kind(area)
	var variant: int = IsoTiles.Variant.PLAIN if kind >= 0 else FALLBACK_TILE
	var region := Vector2(IsoTiles.region_size())
	var tile_size := region * TILE_SCALE
	var tile_pos := Vector2((SIZE - tile_size.x) / 2.0, SIZE - TILE_BOTTOM_GAP - tile_size.y)
	draw_texture_rect_region(IsoTiles.atlas_texture(area.tile_ramp), Rect2(tile_pos, tile_size),
			Rect2(Vector2(IsoTiles.atlas_coords(variant)) * region, region))
	if kind >= 0:
		# Centre of the tile's top face, in card pixels.
		var base := tile_pos + Vector2(IsoTiles.TILE_SIZE) * TILE_SCALE / 2.0
		# ArenaDecor draws the prop; a short-lived helper, so no node outlives this draw.
		var decor := ArenaDecor.new()
		decor.set_ramp(area.tile_ramp)
		draw_set_transform(base, 0.0, Vector2.ONE * DECOR_SCALE)
		decor.draw_prop(self, kind as ArenaDecor.Kind, Vector2.ZERO, 0)
		draw_set_transform(Vector2.ZERO)
		decor.free()
	TeamCard.draw_card_frame(self, rect, current or (is_hovered() and not disabled))
