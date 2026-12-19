extends SceneTree
## Headless economy simulator (task P1-5). Plays Gelemon with a simple bot and prints when each
## upgrade was bought, when areas unlocked and how long the rift took to reach 100 %.
##
## Usage:
##   "$GODOT_BIN" --headless --path . --script res://tools/simulate.gd -- --minutes 180
## Options (after "--"):
##   --minutes N   simulated minutes to play (default 180); stops early at 100 %
##   --seed N      random seed (default 1); the same seed gives the same run
##   --json PATH   also write the results as JSON (res://, user:// or a file system path)
##
## The bot and the combat model live in tools/economy_sim.gd (EconomySim). This file only reads
## the command line. Scripts run with --script are compiled before the autoloads exist, so the
## simulator is loaded at runtime instead of named here.

const SIM_PATH := "res://tools/economy_sim.gd"
const DEFAULT_MINUTES := 180.0
const DEFAULT_SEED := 1

var _started: bool = false


func _process(_delta: float) -> bool:
	if _started:
		return true
	_started = true
	var options := _parse_args(OS.get_cmdline_user_args())
	if options.has("error"):
		printerr(options.error)
		quit(1)
		return true
	_disable_autosave()
	var sim_script: GDScript = load(SIM_PATH)
	var sim: RefCounted = sim_script.new()
	sim.set("seed_value", options.seed)
	var result: Dictionary = sim.call("run", options.minutes)
	print(sim.call("format_report"))
	if options.json != "":
		var file := FileAccess.open(options.json, FileAccess.WRITE)
		if file == null:
			printerr("Could not write %s: %s" % [options.json, error_string(FileAccess.get_open_error())])
			quit(1)
			return true
		file.store_string(JSON.stringify(result, "\t"))
		file.close()
		print("JSON written to %s" % options.json)
	quit(0)
	return true


## Returns { minutes, seed, json } or { error } for bad input.
func _parse_args(args: PackedStringArray) -> Dictionary:
	var options := {"minutes": DEFAULT_MINUTES, "seed": DEFAULT_SEED, "json": ""}
	var i := 0
	while i < args.size():
		var key := args[i]
		var value := args[i + 1] if i + 1 < args.size() else ""
		match key:
			"--minutes":
				if not value.is_valid_float() or value.to_float() <= 0.0:
					return {"error": "--minutes needs a positive number"}
				options.minutes = value.to_float()
			"--seed":
				if not value.is_valid_int():
					return {"error": "--seed needs a whole number"}
				options.seed = value.to_int()
			"--json":
				if value == "":
					return {"error": "--json needs a path"}
				options.json = value
			_:
				return {"error": "Unknown option %s. Use --minutes N, --seed N, --json PATH." % key}
		i += 2
	return options


## The simulation must never touch the player's real save, so the autosave is switched off
## before anything runs. SaveManager is looked up by node name so this file still compiles
## before the autoloads exist.
func _disable_autosave() -> void:
	var save_manager := root.get_node_or_null(^"SaveManager")
	if save_manager == null:
		return
	if "enabled" in save_manager:
		save_manager.set("enabled", false)
	save_manager.process_mode = Node.PROCESS_MODE_DISABLED
