class_name Credits
extends RefCounted
## Reads assets/credits.json and turns it into text, for CREDITS.md (tools/generate_credits.gd)
## and the in-game credits screen. The JSON is the only place credits are written by hand.

const CREDITS_PATH := "res://assets/credits.json"
## The credits baked into a script by tools/generate_credits.gd, because exports skip .json files.
const BAKED := preload("res://scripts/util/credits_data.gd")
const ART_TEXT := "All creatures, tiles, icons and UI shapes are drawn in code for Gelemon."
const NONE_TEXT := "None yet."
const HEADER := "# Credits\n\nGenerated from `assets/credits.json` by `tools/generate_credits.gd`. Do not edit by hand; edit the JSON and run the generator.\n"


## The credits shipped with the game (baked from credits.json). Reports an error if empty.
static func load_data() -> Dictionary:
	var data: Dictionary = BAKED.DATA
	if data.is_empty():
		push_error("credits data is missing: run tools/generate_credits.gd")
	return data


## Reads assets/credits.json itself. Returns an empty Dictionary if it is missing or broken.
static func load_json(path: String = CREDITS_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed
	return {}


## One line for an entry of tools or assets: title, author, license, source, changes.
static func entry_line(entry: Dictionary) -> String:
	var line: String = str(entry.get("title", entry.get("file", "?")))
	if entry.has("author"):
		line += " by %s" % entry["author"]
	if entry.has("license"):
		line += ", %s license" % entry["license"]
	var changes: String = str(entry.get("changes", ""))
	if changes != "" and changes != "none":
		line += ", changes: %s" % changes
	return line


## The engine entry as a line, e.g. "Godot Engine, MIT license".
static func engine_line(data: Dictionary) -> String:
	var engine: Dictionary = data.get("engine", {})
	return entry_line(engine) if not engine.is_empty() else ""


## The credits as sections: Array of { "title": String, "lines": Array[String] }, in display
## order (engine, art, fonts / sound / music, tools). Each line may end in a source URL.
static func sections(data: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var engine: Dictionary = data.get("engine", {})
	if not engine.is_empty():
		out.append({"title": "Engine", "lines": [_with_source(engine)]})
	out.append({"title": "Art", "lines": [ART_TEXT]})
	var assets: Array = data.get("assets", [])
	var asset_lines: Array[String] = []
	for entry: Dictionary in assets:
		asset_lines.append(_with_source(entry))
	if asset_lines.is_empty():
		asset_lines.append(NONE_TEXT)
	out.append({"title": "Fonts, sound and music", "lines": asset_lines})
	var tool_lines: Array[String] = []
	for entry: Dictionary in data.get("tools", []):
		tool_lines.append(_with_source(entry))
	if not tool_lines.is_empty():
		out.append({"title": "Tools (not shipped in the game)", "lines": tool_lines})
	return out


## The whole CREDITS.md text for the given credits data.
static func markdown(data: Dictionary) -> String:
	var text: String = HEADER
	for section: Dictionary in sections(data):
		text += "\n## %s\n\n" % section["title"]
		var lines: Array = section["lines"]
		if lines.size() == 1 and (lines[0] == ART_TEXT or lines[0] == NONE_TEXT):
			text += lines[0] + "\n"
			continue
		for line: String in lines:
			text += "- %s\n" % line
	return text


static func _with_source(entry: Dictionary) -> String:
	var line: String = entry_line(entry)
	if entry.has("source"):
		line += ". %s" % entry["source"]
	return line
