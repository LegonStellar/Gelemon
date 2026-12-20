class_name Settings
extends RefCounted
## Player settings that are not progress (P3-5): for now only the master volume. Stored in
## their own file, apart from the save, so New game never resets them.

const SETTINGS_PATH := "user://settings.cfg"
const SECTION := "audio"
const KEY_VOLUME := "master_volume"
## Linear volume (0 to 1) used before the player changes it.
const DEFAULT_VOLUME := 0.8
## Index of the Master audio bus.
const MASTER_BUS := 0


## Linear master volume (0 to 1) stored at `path`, or DEFAULT_VOLUME if there is none.
static func load_volume(path: String = SETTINGS_PATH) -> float:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return DEFAULT_VOLUME
	var value: Variant = config.get_value(SECTION, KEY_VOLUME, DEFAULT_VOLUME)
	if not (value is float or value is int) or not is_finite(float(value)):
		return DEFAULT_VOLUME
	return clampf(float(value), 0.0, 1.0)


## Stores a linear master volume (clamped to 0..1) at `path`. Returns true on success.
static func save_volume(volume: float, path: String = SETTINGS_PATH) -> bool:
	var config := ConfigFile.new()
	# Keep any other keys already in the file.
	config.load(path)
	config.set_value(SECTION, KEY_VOLUME, clampf(volume, 0.0, 1.0))
	var err := config.save(path)
	if err != OK:
		push_error("Settings: could not save %s (%s)" % [path, error_string(err)])
	return err == OK


## Sets the Master bus to a linear volume (0 to 1). Zero mutes it.
static func apply_volume(volume: float) -> void:
	var v := clampf(volume, 0.0, 1.0)
	AudioServer.set_bus_mute(MASTER_BUS, v <= 0.0)
	if v > 0.0:
		AudioServer.set_bus_volume_db(MASTER_BUS, linear_to_db(v))


## Linear volume the Master bus plays at now (0 when muted).
static func current_volume() -> float:
	if AudioServer.is_bus_mute(MASTER_BUS):
		return 0.0
	return clampf(db_to_linear(AudioServer.get_bus_volume_db(MASTER_BUS)), 0.0, 1.0)
