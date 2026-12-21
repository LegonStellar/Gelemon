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
## Audio bus names (default_bus_layout.tres). Music plays on MUSIC_BUS, every effect on SFX_BUS.
const MASTER_NAME := &"Master"
const MUSIC_BUS_NAME := &"Music"
const SFX_BUS_NAME := &"SFX"
## Config key of the Music and SFX volumes (Master uses KEY_VOLUME).
const KEY_MUSIC := "music_volume"
const KEY_SFX := "sfx_volume"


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


## Config key for a bus: Master, Music or SFX.
static func key_for_bus(bus: StringName) -> String:
	match bus:
		MUSIC_BUS_NAME:
			return KEY_MUSIC
		SFX_BUS_NAME:
			return KEY_SFX
	return KEY_VOLUME


## Linear volume (0 to 1) stored for `bus` at `path`, or DEFAULT_VOLUME if there is none.
static func load_bus_volume(bus: StringName, path: String = SETTINGS_PATH) -> float:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return DEFAULT_VOLUME
	var value: Variant = config.get_value(SECTION, key_for_bus(bus), DEFAULT_VOLUME)
	if not (value is float or value is int) or not is_finite(float(value)):
		return DEFAULT_VOLUME
	return clampf(float(value), 0.0, 1.0)


## Stores a linear volume (clamped to 0..1) for `bus` at `path`. Returns true on success.
static func save_bus_volume(bus: StringName, volume: float, path: String = SETTINGS_PATH) -> bool:
	var config := ConfigFile.new()
	config.load(path)
	config.set_value(SECTION, key_for_bus(bus), clampf(volume, 0.0, 1.0))
	var err := config.save(path)
	if err != OK:
		push_error("Settings: could not save %s (%s)" % [path, error_string(err)])
	return err == OK


## Sets a bus to a linear volume (0 to 1). Zero mutes it. Does nothing if the bus is missing.
static func apply_bus_volume(bus: StringName, volume: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		return
	var v := clampf(volume, 0.0, 1.0)
	AudioServer.set_bus_mute(index, v <= 0.0)
	if v > 0.0:
		AudioServer.set_bus_volume_db(index, linear_to_db(v))


## Linear volume a bus plays at now (0 when muted or missing).
static func current_bus_volume(bus: StringName) -> float:
	var index := AudioServer.get_bus_index(bus)
	if index < 0 or AudioServer.is_bus_mute(index):
		return 0.0
	return clampf(db_to_linear(AudioServer.get_bus_volume_db(index)), 0.0, 1.0)


## Applies the stored Master, Music and SFX volumes from `path`.
static func apply_all(path: String = SETTINGS_PATH) -> void:
	apply_volume(load_volume(path))
	apply_bus_volume(MUSIC_BUS_NAME, load_bus_volume(MUSIC_BUS_NAME, path))
	apply_bus_volume(SFX_BUS_NAME, load_bus_volume(SFX_BUS_NAME, path))
