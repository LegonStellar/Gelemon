class_name StartScreen
extends Control
## Start screen (P3-5), the first screen of the game. Left: the drawn title (TitleArt) above
## the menu (Continue, New game, Settings, Credits, Quit), a little below the middle. Right: a big
## mossling. Behind everything: a faint scrolling grid of creatures from the unlocked areas
## (CreatureWall). Autosave is off here (SaveManager.session_active); starting a game turns it
## on, emits game_started and, when this screen is the running scene, switches to scenes/main.

## Progress is ready (loaded or new); the game should open the arena.
signal game_started

## The in-game screen flow (arena, skill tree, team).
const GAME_SCENE := "res://scenes/main/main.tscn"
const SETTINGS_SCENE := preload("res://scenes/settings/settings_panel.tscn")
const CREDITS_SCENE := preload("res://scenes/credits/credits_screen.tscn")
## The creature shown big on the right.
const HERO_CREATURE := GameState.STARTER_CREATURE
## Share of the screen width where the hero's area starts.
const HERO_LEFT := 0.42
## Share of its area (width or height, whichever is tighter) the hero fills.
const HERO_FILL := 0.85
## Opacity of the creature background.
const BACKGROUND_ALPHA := 0.16
## Left edge of the menu column, as a share of the screen width.
const MENU_LEFT := 0.07
## Top of the buttons, as a share of the screen height (a little below the middle).
const BUTTONS_TOP := 0.56
const SCREEN_MARGIN := 16.0
const BUTTON_WIDTH := 260.0
const GAP := 10
const PANEL_PADDING := 16.0
## Shown when New game cannot save.
const SAVE_LOCKED_TEXT := "Cannot start a new game: the save file could not be read or moved aside, and it is kept safe. Check the debug output."
const SAVE_FAILED_TEXT := "Cannot start a new game: the save could not be written. Check the debug output."
## Letter height of the drawn title.
const TITLE_HEIGHT := 84.0

## Save file used by Continue and New game. Tests point it at a scratch file.
var save_path: String = SaveManager.SAVE_PATH
## Settings file for the volume. Tests point it at a scratch file.
var settings_path: String = Settings.SETTINGS_PATH

var _wall: CreatureWall
var _hero_area: Control
var _hero: CreatureView
var _column: VBoxContainer
var _title: TitleArt
var _menu_panel: PanelContainer
var _continue_button: Button
var _new_game_button: Button
var _settings_button: Button
var _credits_button: Button
var _quit_button: Button
var _status_label: Label
var _confirm: ConfirmationDialog
var _settings: SettingsPanel
var _credits: CreditsScreen


func _ready() -> void:
	# No automatic saves until the player starts or continues a game.
	SaveManager.session_active = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Settings.apply_volume(Settings.load_volume(settings_path))
	add_child(GameAudio.new())

	var bg := ColorRect.new()
	bg.color = Palette.UI_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	_wall = CreatureWall.new()
	_wall.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wall.opacity = BACKGROUND_ALPHA
	add_child(_wall)

	_hero_area = Control.new()
	_hero_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hero_area.anchor_left = HERO_LEFT
	_hero_area.anchor_right = 1.0
	_hero_area.anchor_bottom = 1.0
	add_child(_hero_area)
	_hero = CreatureView.new()
	# One big view: drawn live, a baked frame this size would be a huge texture (P5-8).
	_hero.live = true
	_hero.creature = Content.creature(HERO_CREATURE)
	_hero_area.add_child(_hero)
	_hero_area.resized.connect(_place_hero)

	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", GAP * 2)
	add_child(_column)
	_title = TitleArt.new()
	_title.letter_height = TITLE_HEIGHT
	_column.add_child(_title)

	_menu_panel = PanelContainer.new()
	_menu_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.UI_PANEL
	style.border_color = Palette.OUTLINE
	style.set_border_width_all(int(Palette.OUTLINE_WIDTH))
	style.set_content_margin_all(PANEL_PADDING)
	_menu_panel.add_theme_stylebox_override("panel", style)
	_column.add_child(_menu_panel)
	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation", GAP)
	_menu_panel.add_child(menu)
	_continue_button = _menu_button(menu, "Continue", continue_game)
	_new_game_button = _menu_button(menu, "New game", _on_new_game_pressed)
	_settings_button = _menu_button(menu, "Settings", show_settings)
	_credits_button = _menu_button(menu, "Credits", show_credits)
	_quit_button = _menu_button(menu, "Quit", _quit)
	# A web page cannot close itself.
	_quit_button.visible = not OS.has_feature("web")

	_status_label = Label.new()
	_status_label.add_theme_color_override("font_color", Palette.UI_BAD)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.custom_minimum_size.x = BUTTON_WIDTH
	_status_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_column.add_child(_status_label)

	_confirm = ConfirmationDialog.new()
	_confirm.title = "New game"
	_confirm.dialog_text = "Start a new game? Your saved progress will be replaced."
	_confirm.ok_button_text = "New game"
	_confirm.confirmed.connect(func() -> void: start_new_game())
	add_child(_confirm)

	resized.connect(_place_column)
	_column.minimum_size_changed.connect(_place_column)
	game_started.connect(_open_game, CONNECT_DEFERRED)
	refresh()
	_place_column()
	_place_hero()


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
	_begin_session()
	return true


## Replaces progress with a new game, saves it, and starts the game. Returns false (and stays
## here, with a message) if the save cannot be written: then nothing could be saved this
## session, so the game must not start. A locked save (newer build, or a broken save that
## could not be kept) is never overwritten; it is checked first so progress is left alone.
func start_new_game() -> bool:
	if SaveManager.is_locked(save_path):
		_status_label.text = SAVE_LOCKED_TEXT
		return false
	GameState.new_game()
	if not SaveManager.save_game(save_path):
		_status_label.text = SAVE_FAILED_TEXT
		return false
	_begin_session()
	return true


## Opens the settings panel over the menu.
func show_settings() -> void:
	if _settings != null:
		return
	_settings = SETTINGS_SCENE.instantiate()
	_settings.settings_path = settings_path
	# Here "Save and return to main menu" just closes the panel: this is the main menu.
	_settings.closed.connect(close_settings, CONNECT_DEFERRED)
	_settings.return_to_menu_requested.connect(close_settings, CONNECT_DEFERRED)
	add_child(_settings)


## Closes the settings panel, if open.
func close_settings() -> void:
	if _settings == null:
		return
	remove_child(_settings)
	_settings.queue_free()
	_settings = null
	refresh()


## True while the settings panel is shown.
func is_settings_open() -> bool:
	return _settings != null


## Opens the credits screen over the menu.
func show_credits() -> void:
	if _credits != null:
		return
	_credits = CREDITS_SCENE.instantiate()
	_credits.closed.connect(close_credits, CONNECT_DEFERRED)
	_set_menu_focusable(false)
	add_child(_credits)


## Closes the credits screen, if open.
func close_credits() -> void:
	if _credits == null:
		return
	remove_child(_credits)
	_credits.queue_free()
	_credits = null
	_set_menu_focusable(true)
	_credits_button.grab_focus()


func _set_menu_focusable(focusable: bool) -> void:
	var mode: Control.FocusMode = Control.FOCUS_ALL if focusable else Control.FOCUS_NONE
	for button: Button in [_continue_button, _new_game_button, _settings_button, _credits_button, _quit_button]:
		button.focus_mode = mode


## The credits screen while it is open, else null.
func credits_screen() -> CreditsScreen:
	return _credits


## The settings panel while it is open, else null.
func settings_panel() -> SettingsPanel:
	return _settings


## The background creature grid.
func wall() -> CreatureWall:
	return _wall


func _begin_session() -> void:
	_status_label.text = ""
	SaveManager.autosave_path = save_path
	SaveManager.session_active = true
	game_started.emit()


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


## Puts the title and menu on the left, with the buttons starting a little below the middle.
func _place_column() -> void:
	_column.size = _column.get_combined_minimum_size()
	var buttons_offset: float = _title.get_combined_minimum_size().y + GAP * 2
	var top: float = size.y * BUTTONS_TOP - buttons_offset
	top = clampf(top, SCREEN_MARGIN, maxf(SCREEN_MARGIN, size.y - _column.size.y - SCREEN_MARGIN))
	_column.position = Vector2(maxf(SCREEN_MARGIN, size.x * MENU_LEFT), top)


## Scales the hero creature to fill most of the right side, centred on its drawn extent.
func _place_hero() -> void:
	var def := _hero.creature
	if def == null:
		return
	var r := CreatureView.body_radius(def)
	var extent := Vector2(CreatureView.EXTENT_HALF_WIDTH * 2.0,
			CreatureView.EXTENT_UP + CreatureView.EXTENT_DOWN) * r
	var area := _hero_area.size
	var s := minf(area.x / extent.x, area.y / extent.y) * HERO_FILL
	_hero.scale = Vector2.ONE * s
	# The view's origin is the body centre; the drawing reaches further up than down.
	var drop := (CreatureView.EXTENT_UP - CreatureView.EXTENT_DOWN) / 2.0 * r * s
	_hero.position = area / 2.0 + Vector2(0.0, drop)


func _menu_button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.x = BUTTON_WIDTH
	button.pressed.connect(func() -> void: action.call())
	parent.add_child(button)
	return button
