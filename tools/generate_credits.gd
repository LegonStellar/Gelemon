extends SceneTree
## Writes CREDITS.md and scripts/util/credits_data.gd (the credits baked in for exports) from assets/credits.json (task P5-2).
## Usage: "$GODOT_BIN" --headless --path . --script res://tools/generate_credits.gd
## Scripts run with --script are compiled before the class cache is used, so Credits is
## loaded at runtime instead of named here.

const CREDITS_SCRIPT := "res://scripts/util/credits.gd"
const OUTPUT := "res://CREDITS.md"
const BAKED_OUTPUT := "res://scripts/util/credits_data.gd"


func _initialize() -> void:
	var credits: GDScript = load(CREDITS_SCRIPT)
	var data: Dictionary = credits.call("load_json")
	if data.is_empty():
		push_error("assets/credits.json is missing or not valid JSON")
		quit(1)
		return
	var baked := FileAccess.open(BAKED_OUTPUT, FileAccess.WRITE)
	if baked == null:
		push_error("cannot write %s" % BAKED_OUTPUT)
		quit(1)
		return
	baked.store_string("## Generated from assets/credits.json by tools/generate_credits.gd. Do not edit.\nextends RefCounted\n\nconst DATA := %s\n" % var_to_str(data))
	baked.close()
	var file := FileAccess.open(OUTPUT, FileAccess.WRITE)
	if file == null:
		push_error("cannot write %s" % OUTPUT)
		quit(1)
		return
	file.store_string(credits.call("markdown", data))
	file.close()
	print("wrote ", OUTPUT)
	quit(0)
