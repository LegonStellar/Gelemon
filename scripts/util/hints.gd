class_name Hints
extends RefCounted
## First-time hints (P5-3): which hints exist, their text, and which ones the player has
## already seen. Seen hints are stored in the settings file (not in the save), so they
## are shown once per install and New game does not bring them back.

const MOVE := &"move"
const FIRST_UNLOCK := &"first_unlock"
const FIRST_SKILL := &"first_skill"
const FIRST_TEAM_CHANGE := &"first_team_change"

const SECTION := "hints"

const TEXTS := {
	MOVE: "Move the view with W A S D or the arrow keys. Drag with the right mouse button, scroll to zoom.",
	FIRST_UNLOCK: "New creature unlocked! Open the Skill tree, then Team, to put it on your team.",
	FIRST_SKILL: "Spend materials on a node to buy it. Green outlines are the ones you can afford.",
	FIRST_TEAM_CHANGE: "Click a creature card, then a team slot, to change your team. Leaving the tree applies it.",
}


## Text of a hint, or "" for an unknown id.
static func text_of(hint_id: StringName) -> String:
	return TEXTS.get(hint_id, "")


## True if the hint was already shown (stored at `path`).
static func is_seen(hint_id: StringName, path: String) -> bool:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return false
	return bool(config.get_value(SECTION, String(hint_id), false))


## Stores that the hint was shown. Keeps the other settings in the file.
static func mark_seen(hint_id: StringName, path: String) -> bool:
	var config := ConfigFile.new()
	config.load(path)
	config.set_value(SECTION, String(hint_id), true)
	var err := config.save(path)
	if err != OK:
		push_error("Hints: could not save %s (%s)" % [path, error_string(err)])
	return err == OK
