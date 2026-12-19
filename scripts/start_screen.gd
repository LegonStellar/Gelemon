class_name StartScreen
extends Control
## Start screen (P3-5), the first screen of the game: Continue (load the save through
## SaveManager), New game, Settings (volume) and Quit. Starting a game emits game_started;
## when this screen is the running scene it then switches to the game (scenes/main).

## Progress is ready (loaded or new); the game should open the arena.
signal game_started

## The in-game screen flow (arena, skill tree, team, areas).
const GAME_SCENE := "res://scenes/main/main.tscn"
const TITLE_FONT_SIZE := 64
const BUTTON_WIDTH := 240.0
const GAP := 10
const PANEL_PADDING := 20.0
const PREVIEW_SIZE := Vector2(160, 130)
const PREVIEW_SCALE := 1.6
## Slider step for the volume, as a fraction of full volume.
const VOLUME_STEP := 0.05

## Save file used by Continue and New game. Tests point it at a scratch file.
var save_path: String = SaveManager.SAVE_PATH
## Settings file for the volume. Tests point it at a scratch file.
var settings_path: String = Settings.SETTINGS_PATH

var _menu_box: VBoxContainer
var _settings_box: VBoxContainer
var _continue_button: Button
var _new_game_button: Button
var _quit_button: Button
var _status_label: Label
var _volume_slider: HSlider
var _volume_label: Label
var _confirm: ConfirmationDialog


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Settings.apply_volume(Settings.load_volume(settings_path))

	var bg := ColorRect.new()
	bg.color = Palette.UI_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", GAP * 2)
	center.add_child(column)

	var title := _label("Gelemon", TITLE_FONT_SIZE, Palette.UI_ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	column.add_child(_make_preview())

	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.UI_PANEL
	style.border_color = Palette.OUTLINE
	style.set_border_width_all(int(Palette.OUTLINE_WIDTH))
	style.set_content_margin_all(PANEL_PADDING)
	panel.add_theme_stylebox_override("panel", style)
	column.add_child(panel)
	var inner := VBoxContainer.new()
	panel.add_child(inner)

	_menu_box = VBoxContainer.new()
	_menu_box.add_theme_constant_override("separation", GAP)
	inner.add_child(_menu_box)
	_continue_button = _menu_button("Continue", continue_game)
	_new_game_button = _menu_button("New game", _on_new_game_pressed)
	_menu_button("Settings", show_settings)
	_quit_button = _menu_button("Quit", _quit)
	# A web page cannot close itself.
	_quit_button.visible = not OS.has_feature("web")

	_settings_box = VBoxContainer.new()
	_settings_box.add_theme_constant_override("separation", GAP)
	_settings_box.visible = false
	inner.add_child(_settings_box)
	_settings_box.add_child(_label("Settings", 0, Palette.UI_ACCENT))
	var volume_row := HBoxContainer.new()
	volume_row.add_theme_constant_override("separation", GAP)
	_settings_box.add_child(volume_row)
	volume_row.add_child(_label("Volume", 0, Palette.UI_TEXT))
	_volume_slider = HSlider.new()
	_volume_slider.min_value = 0.0
	_volume_slider.max_value = 1.0
	_volume_slider.step = VOLUME_STEP
	_volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_volume_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	volume_row.add_child(_volume_slider)
	_volume_label = _label("", 0, Palette.UI_TEXT)
	volume_row.add_child(_volume_label)
	_volume_slider.set_value_no_signal(Settings.load_volume(settings_path))
	_update_volume_label()
	_volume_slider.value_changed.connect(set_volume)
	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size.x = BUTTON_WIDTH
	back.pressed.connect(show_menu)
	_settings_box.add_child(back)

	_status_label = _label("", 0, Palette.UI_BAD)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.custom_minimum_size.x = BUTTON_WIDTH
	column.add_child(_status_label)

	_confirm = ConfirmationDialog.new()
	_confirm.title = "New game"
	_confirm.dialog_text = "Start a new game? Your saved progress will be replaced."
	_confirm.ok_button_text = "New game"
	_confirm.confirmed.connect(start_new_game)
	add_child(_confirm)

	game_started.connect(_open_game, CONNECT_DEFERRED)
	refresh()


## True if a save (or the temp or backup file SaveManager can recover from) exists.
func has_save() -> bool:
	for path: String in [save_path, save_path + SaveManager.TMP_SUFFIX, save_path + SaveManager.BACKUP_SUFFIX]:
		if FileAccess.file_exists(path):
			return true
	return false


## Updates the buttons from the save on disk.
func refresh() -> void:
	_continue_button.disabled = not has_save()
	_continue_button.tooltip_text = "Load your save" if has_save() else "No save yet"


## Loads the save through SaveManager and starts the game. Returns false (and stays here,
## with a message) if it cannot be loaded.
func continue_game() -> bool:
	if not SaveManager.load_game(save_path):
		_status_label.text = "Could not load the save. Start a new game, or check the debug output."
		refresh()
		return false
	_status_label.text = ""
	game_started.emit()
	return true


## Replaces progress with a new game, saves it, and starts the game.
func start_new_game() -> void:
	GameState.new_game()
	SaveManager.save_game(save_path)
	_status_label.text = ""
	game_started.emit()


## Sets, applies and stores the master volume (0 to 1).
func set_volume(volume: float) -> void:
	var v := clampf(volume, 0.0, 1.0)
	Settings.apply_volume(v)
	Settings.save_volume(v, settings_path)
	_volume_slider.set_value_no_signal(v)
	_update_volume_label()


## Shows the settings panel in place of the menu.
func show_settings() -> void:
	_menu_box.visible = false
	_settings_box.visible = true


## Shows the main menu in place of the settings panel.
func show_menu() -> void:
	_settings_box.visible = false
	_menu_box.visible = true
	refresh()


## True while the settings panel is shown.
func is_settings_open() -> bool:
	return _settings_box.visible


func _on_new_game_pressed() -> void:
	if has_save():
		_confirm.popup_centered()
	else:
		start_new_game()


func _open_game() -> void:
	# Only switch scenes when this screen is the running scene (not inside a test).
	if is_inside_tree() and get_tree().current_scene == self:
		get_tree().change_scene_to_file(GAME_SCENE)


func _quit() -> void:
	# Same path as closing the window, so SaveManager decides whether to save.
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	get_tree().quit()


func _update_volume_label() -> void:
	_volume_label.text = "%d %%" % roundi(_volume_slider.value * 100.0)


func _make_preview() -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = PREVIEW_SIZE
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view := CreatureView.new()
	view.creature = Content.creature(GameState.STARTER_CREATURE)
	view.position = PREVIEW_SIZE / 2.0
	view.scale = Vector2.ONE * PREVIEW_SCALE
	holder.add_child(view)
	return holder


func _menu_button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.x = BUTTON_WIDTH
	button.pressed.connect(func() -> void: action.call())
	_menu_box.add_child(button)
	return button


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and is_settings_open():
		show_menu()
		get_viewport().set_input_as_handled()


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", color)
	if font_size > 0:
		label.add_theme_font_size_override("font_size", font_size)
	return label
