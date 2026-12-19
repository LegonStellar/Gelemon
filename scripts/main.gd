class_name Main
extends Node
## In-game screen flow (P3-5). The start screen switches here once progress is ready.
##
## arena --(Skill tree button)--> skill tree --(Team button)--> team screen
##                                           --(Areas button)--> area select
## - Team screen X / Esc: back to the skill tree.
## - Area select X / Esc: back to the skill tree. Going to an area: back to the arena.
## - Skill tree X / Esc: back to the arena, which is built again (reloaded) so team changes
##   take effect; Arena.build places the team with TeamSquad.place_at.
## The arena is freed while the skill tree is open, so nothing fights while in the menus.

enum Screen { ARENA, SKILL_TREE, TEAM, AREAS }

const ARENA_SCENE := preload("res://scenes/arena/arena.tscn")
const SKILL_TREE_SCENE := preload("res://scenes/skill_tree/skill_tree.tscn")
const TEAM_SCENE := preload("res://scenes/team/team.tscn")
const AREA_SELECT_SCENE := preload("res://scenes/area_select/area_select.tscn")
## Canvas layer of the menu screens, above every arena layer.
const SCREEN_LAYER := 10

## The arena, or null while the skill tree is open.
var arena: Arena
## The skill tree, or null while the arena is shown.
var skill_tree: SkillTree
## The team screen or area select open on top of the skill tree, or null.
var overlay: Control

var _screens: CanvasLayer


func _ready() -> void:
	_screens = CanvasLayer.new()
	_screens.name = "Screens"
	_screens.layer = SCREEN_LAYER
	add_child(_screens)
	open_arena()


## The screen the player sees now.
func current_screen() -> Screen:
	if overlay is TeamScreen:
		return Screen.TEAM
	if overlay is AreaSelect:
		return Screen.AREAS
	if skill_tree != null:
		return Screen.SKILL_TREE
	return Screen.ARENA


## Closes every menu and builds a fresh arena for the current area.
func open_arena() -> void:
	_drop(overlay)
	overlay = null
	_drop(skill_tree)
	skill_tree = null
	_drop(arena)
	arena = ARENA_SCENE.instantiate()
	add_child(arena)
	arena.hud.skill_tree_requested.connect(open_skill_tree, CONNECT_DEFERRED)


## Frees the arena and opens the skill tree.
func open_skill_tree() -> void:
	_drop(arena)
	arena = null
	_drop(overlay)
	overlay = null
	if skill_tree == null:
		skill_tree = SKILL_TREE_SCENE.instantiate()
		_screens.add_child(skill_tree)
		skill_tree.close_requested.connect(open_arena, CONNECT_DEFERRED)
		skill_tree.team_requested.connect(open_team, CONNECT_DEFERRED)
		skill_tree.areas_requested.connect(open_area_select, CONNECT_DEFERRED)
	skill_tree.visible = true


## Opens the team screen on top of the skill tree.
func open_team() -> void:
	var team: TeamScreen = TEAM_SCENE.instantiate()
	_open_overlay(team)
	team.close_requested.connect(open_skill_tree, CONNECT_DEFERRED)


## Opens the area select on top of the skill tree. Going to an area returns to the arena.
func open_area_select() -> void:
	var areas: AreaSelect = AREA_SELECT_SCENE.instantiate()
	_open_overlay(areas)
	areas.close_requested.connect(open_skill_tree, CONNECT_DEFERRED)
	areas.area_chosen.connect(func(_id: StringName) -> void: open_arena(), CONNECT_DEFERRED)


func _open_overlay(screen: Control) -> void:
	if skill_tree == null:
		open_skill_tree()
	_drop(overlay)
	overlay = screen
	# Hidden, so its Esc and clicks go to the screen on top.
	skill_tree.visible = false
	_screens.add_child(screen)


## Takes a node out of the tree at once (so it stops listening and drawing) and frees it.
func _drop(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.queue_free()
