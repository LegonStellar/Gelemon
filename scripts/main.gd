extends Node2D
## Phase 0 placeholder: shows every creature of the current area, drawn in code.
## Replaced by the real screen flow in task P3-5.

const SPACING := 150.0


func _ready() -> void:
	var title := Label.new()
	title.text = "Gelemon starter project: %s" % Content.area(GameState.current_area).display_name
	title.position = Vector2(40, 30)
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Palette.UI_TEXT)
	add_child(title)

	var hint := Label.new()
	hint.text = "Code-drawn creatures from res://data. Next tasks: see docs/PLAN.md. Click a creature to toggle rainbow."
	hint.position = Vector2(40, 72)
	hint.add_theme_color_override("font_color", Palette.UI_TEXT_DIM)
	add_child(hint)

	var pool := Content.spawn_pool(GameState.current_area)
	pool.sort_custom(func(a: CreatureDef, b: CreatureDef) -> bool: return a.tier < b.tier)
	var start_x := 640.0 - SPACING * (pool.size() - 1) / 2.0
	for i in pool.size():
		var def := pool[i]
		var view := CreatureView.new()
		view.creature = def
		view.position = Vector2(start_x + SPACING * i, 330)
		view.scale = Vector2(1.6, 1.6)
		add_child(view)
		var label := Label.new()
		label.text = "%s\n%s" % [def.display_name, CreatureDef.Tier.keys()[def.tier].capitalize()]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size = Vector2(SPACING, 50)
		label.position = view.position + Vector2(-SPACING / 2.0, 70)
		label.add_theme_color_override("font_color", Palette.UI_TEXT)
		add_child(label)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for child in get_children():
			if child is CreatureView and child.position.distance_to(event.position) < 50.0:
				child.rainbow = not child.rainbow
