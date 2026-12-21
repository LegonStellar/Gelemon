class_name Main
extends Node
## In-game screen flow (P3-5). The start screen switches here once progress is ready.
##
## arena --(Skill tree button)--> skill tree --(Team button)--> team screen
## - Team screen X / Esc: back to the skill tree.
## - Skill tree X / Esc: back to the arena, which is built again (reloaded) so team changes
##   take effect; Arena.build places the team with TeamSquad.place_at.
## - Arena area bar: travelling to another area reloads the arena there.
## - Settings cog (arena and skill tree): the settings panel over the screen. Its "Save and
##   return to main menu" saves the game and goes back to the start screen.
## - Reaching 100 % (EventBus.game_completed, P4-6): the ending screen over whatever screen is
##   open, with the arena paused under it. "Keep playing" or Esc closes it and play goes on.
## The arena is freed while the skill tree is open, and paused while the settings or the
## ending screen are open.

enum Screen { ARENA, SKILL_TREE, TEAM }

## Emitted after "Save and return to main menu" saved the game, before the scene switches.
signal returned_to_menu

const ARENA_SCENE := preload("res://scenes/arena/arena.tscn")
const SKILL_TREE_SCENE := preload("res://scenes/skill_tree/skill_tree.tscn")
const TEAM_SCENE := preload("res://scenes/team/team.tscn")
const SETTINGS_SCENE := preload("res://scenes/settings/settings_panel.tscn")
const ENDING_SCENE := preload("res://scenes/ending/ending_screen.tscn")
const START_SCENE := "res://scenes/start/start_screen.tscn"
## Shown in the settings panel when "Save and return to main menu" cannot save.
const SAVE_FAILED_TEXT := "The game could not be saved, so you are still in the game. Check the debug output."
## Canvas layer of the menu screens, above every arena layer.
const SCREEN_LAYER := 10
## Canvas layer of hint banners, above the menu screens and below the settings panel.
const HINT_LAYER := 15
## Canvas layer of the settings panel, above the menu screens.
const SETTINGS_LAYER := 20
## Canvas layer of the ending screen, above everything else.
const ENDING_LAYER := 30

## Save file written by "Save and return to main menu". Tests point it at a scratch file.
var save_path: String = SaveManager.SAVE_PATH
## Settings file for the settings panel. Tests point it at a scratch file.
var settings_path: String = Settings.SETTINGS_PATH

## The arena, or null while the skill tree is open.
var arena: Arena
## The skill tree, or null while the arena is shown.
var skill_tree: SkillTree
## The team screen open on top of the skill tree, or null.
var overlay: Control
## The settings panel, or null.
var settings: SettingsPanel
## The ending screen, or null.
var ending: EndingScreen

var _screens: CanvasLayer
var _settings_layer: CanvasLayer
var _hint_layer: CanvasLayer
## The hint banner on screen, or null.
var hint: HintBanner
var _hint_id: StringName = &""
var _hint_queue: Array[StringName] = []
var _ending_layer: CanvasLayer


func _ready() -> void:
	# Being in the game means a game is running, also when this scene is run on its own.
	SaveManager.session_active = true
	_screens = CanvasLayer.new()
	_screens.name = "Screens"
	_screens.layer = SCREEN_LAYER
	add_child(_screens)
	_hint_layer = CanvasLayer.new()
	_hint_layer.name = "Hints"
	_hint_layer.layer = HINT_LAYER
	add_child(_hint_layer)
	_settings_layer = CanvasLayer.new()
	_settings_layer.name = "Settings"
	_settings_layer.layer = SETTINGS_LAYER
	add_child(_settings_layer)
	_ending_layer = CanvasLayer.new()
	_ending_layer.name = "Ending"
	_ending_layer.layer = ENDING_LAYER
	add_child(_ending_layer)
	EventBus.game_completed.connect(show_ending, CONNECT_DEFERRED)
	EventBus.creature_unlocked.connect(func(_id: StringName) -> void: show_hint(Hints.FIRST_UNLOCK))
	open_arena()


## The screen the player sees now (under the settings panel, if that is open).
func current_screen() -> Screen:
	if overlay is TeamScreen:
		return Screen.TEAM
	if skill_tree != null:
		return Screen.SKILL_TREE
	return Screen.ARENA


## Closes every menu and builds a fresh arena for the current area.
func open_arena() -> void:
	_clear_hint()
	close_settings()
	_drop(overlay)
	overlay = null
	_drop(skill_tree)
	skill_tree = null
	_drop(arena)
	arena = ARENA_SCENE.instantiate()
	add_child(arena)
	arena.hud.skill_tree_requested.connect(open_skill_tree, CONNECT_DEFERRED)
	arena.hud.settings_requested.connect(open_settings, CONNECT_DEFERRED)
	arena.hud.area_chosen.connect(func(_id: StringName) -> void: open_arena(), CONNECT_DEFERRED)
	_update_arena_pause()
	show_hint(Hints.MOVE)


## Frees the arena and opens the skill tree.
func open_skill_tree() -> void:
	_clear_hint()
	close_settings()
	_drop(arena)
	arena = null
	_drop(overlay)
	overlay = null
	_ensure_skill_tree()
	skill_tree.visible = true
	show_hint(Hints.FIRST_SKILL)


## Builds the skill tree if it does not exist yet (hidden state is the caller's business).
func _ensure_skill_tree() -> void:
	if skill_tree != null:
		return
	skill_tree = SKILL_TREE_SCENE.instantiate()
	_screens.add_child(skill_tree)
	skill_tree.close_requested.connect(open_arena, CONNECT_DEFERRED)
	skill_tree.team_requested.connect(open_team, CONNECT_DEFERRED)
	skill_tree.settings_requested.connect(open_settings, CONNECT_DEFERRED)


## Opens the team screen on top of the skill tree.
func open_team() -> void:
	_clear_hint()
	close_settings()
	_drop(arena)
	arena = null
	_drop(overlay)
	_ensure_skill_tree()
	var team: TeamScreen = TEAM_SCENE.instantiate()
	overlay = team
	# Hidden, so its Esc and clicks go to the screen on top.
	skill_tree.visible = false
	_screens.add_child(team)
	team.close_requested.connect(open_skill_tree, CONNECT_DEFERRED)
	show_hint(Hints.FIRST_TEAM_CHANGE)


## Shows a first-time hint banner, once per install (seen hints live in the settings file).
## A hint is marked seen only when it is displayed. While another hint is on screen the new
## one waits in a queue and shows when that one is dismissed. Returns true if it was shown now.
func show_hint(hint_id: StringName) -> bool:
	if Hints.is_seen(hint_id, settings_path) or hint_id == _hint_id or hint_id in _hint_queue:
		return false
	if hint != null:
		_hint_queue.append(hint_id)
		return false
	_display_hint(hint_id)
	return true


func _display_hint(hint_id: StringName) -> void:
	Hints.mark_seen(hint_id, settings_path)
	_hint_id = hint_id
	hint = HintBanner.new(Hints.text_of(hint_id))
	_hint_layer.add_child(hint)
	hint.dismissed.connect(_on_hint_dismissed.bind(hint))


func _on_hint_dismissed(banner: HintBanner) -> void:
	if banner != hint:
		return
	hint = null
	_hint_id = &""
	while not _hint_queue.is_empty():
		var next: StringName = _hint_queue.pop_front()
		if not Hints.is_seen(next, settings_path):
			_display_hint(next)
			return


## Drops the banner and the queue (a screen change: queued hints belong to the screen left).
func _clear_hint() -> void:
	_drop(hint)
	hint = null
	_hint_id = &""
	_hint_queue.clear()


## The move hint goes away as soon as the player moves the view.
func _process(_delta: float) -> void:
	if _hint_id == Hints.MOVE and is_instance_valid(hint) \
			and Input.get_vector(ArenaCamera.ACTION_LEFT, ArenaCamera.ACTION_RIGHT,
			ArenaCamera.ACTION_UP, ArenaCamera.ACTION_DOWN) != Vector2.ZERO:
		hint.dismiss()


## Opens the settings panel over the current screen and pauses the arena under it.
func open_settings() -> void:
	if settings != null:
		return
	settings = SETTINGS_SCENE.instantiate()
	settings.settings_path = settings_path
	_settings_layer.add_child(settings)
	settings.closed.connect(close_settings, CONNECT_DEFERRED)
	settings.return_to_menu_requested.connect(func() -> void: save_and_return_to_menu(), CONNECT_DEFERRED)
	_update_arena_pause()


## Closes the settings panel, if open, and resumes the arena (unless the ending is open).
func close_settings() -> void:
	_drop(settings)
	settings = null
	_update_arena_pause()


## Shows the ending screen over the current screen and pauses the arena under it.
func show_ending() -> void:
	if ending != null:
		return
	ending = ENDING_SCENE.instantiate()
	_ending_layer.add_child(ending)
	ending.closed.connect(close_ending, CONNECT_DEFERRED)
	_update_arena_pause()


## Closes the ending screen, if open; play goes on where it was.
func close_ending() -> void:
	_drop(ending)
	ending = null
	_update_arena_pause()


## The arena runs only while no panel (settings, ending) is open over it.
func _update_arena_pause() -> void:
	if arena == null:
		return
	var paused := settings != null or ending != null
	arena.process_mode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT


## Saves the game, stops autosave and goes back to the start screen (settings are saved by
## the panel). If the game cannot be saved, the player stays in the game and the settings
## panel shows why. Returns true if it returned to the menu.
func save_and_return_to_menu() -> bool:
	if not SaveManager.save_game(save_path):
		if settings != null:
			settings.show_error(SAVE_FAILED_TEXT)
		return false
	SaveManager.session_active = false
	returned_to_menu.emit()
	# Only switch scenes when this is the running scene (not inside a test).
	if is_inside_tree() and get_tree().current_scene == self:
		get_tree().change_scene_to_file(START_SCENE)
	return true


## Takes a node out of the tree at once (so it stops listening and drawing) and frees it.
func _drop(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.queue_free()
