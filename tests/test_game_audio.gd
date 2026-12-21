extends GdUnitTestSuite
## Sound effects, music, button clicks and separate volumes (P5-1).

const SCRIPT := preload("res://scripts/audio/game_audio.gd")
const DIRS := ["res://assets/third_party/kenney_interface_sounds/", "res://assets/third_party/cleytonkauffman_snow_theme/"]
const ALLOWED_LICENSES := ["CC0 1.0", "CC-BY 4.0", "MIT", "SIL Open Font License 1.1"]
const NOT_ALLOWED := ["NC", "ND", "personal"]

var _dir: String
var _bus_before: Dictionary = {}


func before_test() -> void:
	_dir = "user://test_audio_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(_dir)
	for bus: StringName in [Settings.MASTER_NAME, Settings.MUSIC_BUS_NAME, Settings.SFX_BUS_NAME]:
		_bus_before[bus] = Settings.current_bus_volume(bus)


func after_test() -> void:
	for bus: StringName in _bus_before:
		Settings.apply_bus_volume(bus, _bus_before[bus])
	for f in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(f))
	DirAccess.remove_absolute(_dir)


func _audio() -> Node:
	var audio: Node = auto_free(SCRIPT.new())
	add_child(audio)
	return audio


func _busy(audio: Node) -> int:
	var n := 0
	for v: AudioStreamPlayer in audio.voices():
		if v.playing:
			n += 1
	return n


func test_autoload_is_registered() -> void:
	assert_object(get_tree().root.get_node_or_null("GameAudio")).is_not_null()
	assert_bool(GameAudio.music_playing()).is_true()
	assert_str(String(ProjectSettings.get_setting("autoload/GameAudio"))).contains("game_audio.gd")


func test_music_plays_on_music_bus_and_loops() -> void:
	var audio := _audio()
	assert_bool(audio.music_playing()).is_true()
	assert_str(String(audio.music_player().bus)).is_equal("Music")
	assert_bool((SCRIPT.MUSIC as AudioStreamOggVorbis).loop).is_true()


func test_effects_play_on_sfx_bus() -> void:
	var audio := _audio()
	EventBus.skill_bought.emit(&"x", 1)
	assert_int(_busy(audio)).is_equal(1)
	for v: AudioStreamPlayer in audio.voices():
		assert_str(String(v.bus)).is_equal("SFX")


func test_buses_exist_and_route_to_master() -> void:
	for bus: StringName in [Settings.MUSIC_BUS_NAME, Settings.SFX_BUS_NAME]:
		var i := AudioServer.get_bus_index(bus)
		assert_int(i).is_greater(0)
		assert_str(String(AudioServer.get_bus_send(i))).is_equal("Master")


func test_button_click_plays_and_is_throttled() -> void:
	var audio := _audio()
	var button: Button = auto_free(Button.new())
	add_child(button)
	button.pressed.emit()
	assert_int(_busy(audio)).is_equal(1)
	button.pressed.emit()
	assert_int(_busy(audio)).is_equal(1)


func test_same_effect_is_throttled() -> void:
	var audio := _audio()
	assert_bool(audio.play_sfx(SCRIPT.SFX_DEFEATED)).is_true()
	assert_bool(audio.play_sfx(SCRIPT.SFX_DEFEATED)).is_false()
	assert_bool(audio.play_sfx(SCRIPT.SFX_MATERIAL)).is_true()


func test_voices_are_limited() -> void:
	var audio := _audio()
	var streams: Array[AudioStream] = [SCRIPT.SFX_DEFEATED, SCRIPT.SFX_MATERIAL, SCRIPT.SFX_UNLOCKED,
		SCRIPT.SFX_RAINBOW, SCRIPT.SFX_LEVELED, SCRIPT.SFX_SKILL, SCRIPT.SFX_TEAM, SCRIPT.SFX_AREA,
		SCRIPT.SFX_COMPLETED]
	var played := 0
	for s in streams:
		if audio.play_sfx(s):
			played += 1
	assert_int(played).is_less_equal(SCRIPT.SFX_VOICES)


func test_volumes_are_separate_and_persist() -> void:
	var path := _dir.path_join("s.cfg")
	Settings.save_bus_volume(Settings.MUSIC_BUS_NAME, 0.3, path)
	Settings.save_bus_volume(Settings.SFX_BUS_NAME, 0.6, path)
	Settings.save_volume(0.9, path)
	Settings.apply_all(path)
	assert_float(Settings.current_bus_volume(Settings.MUSIC_BUS_NAME)).is_equal_approx(0.3, 0.001)
	assert_float(Settings.current_bus_volume(Settings.SFX_BUS_NAME)).is_equal_approx(0.6, 0.001)
	assert_float(Settings.current_volume()).is_equal_approx(0.9, 0.001)
	assert_float(Settings.load_bus_volume(Settings.MUSIC_BUS_NAME, _dir.path_join("none.cfg"))).is_equal(Settings.DEFAULT_VOLUME)


func test_settings_panel_has_separate_sliders() -> void:
	var panel: SettingsPanel = auto_free(SettingsPanel.new())
	panel.settings_path = _dir.path_join("p.cfg")
	add_child(panel)
	panel.set_music_volume(0.25)
	panel.set_sfx_volume(0.5)
	assert_float(Settings.current_bus_volume(Settings.MUSIC_BUS_NAME)).is_equal_approx(0.25, 0.001)
	assert_float(Settings.current_bus_volume(Settings.SFX_BUS_NAME)).is_equal_approx(0.5, 0.001)
	assert_float(Settings.load_bus_volume(Settings.MUSIC_BUS_NAME, panel.settings_path)).is_equal_approx(0.25, 0.001)
	assert_float(panel.music_volume()).is_equal_approx(0.25, 0.001)
	assert_float(panel.sfx_volume()).is_equal_approx(0.5, 0.001)
	var again: SettingsPanel = auto_free(SettingsPanel.new())
	again.settings_path = panel.settings_path
	add_child(again)
	assert_float(again.music_volume()).is_equal_approx(0.25, 0.001)


func test_every_audio_file_is_credited_with_allowed_license() -> void:
	var credits: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/credits.json"))
	var credited := {}
	for entry: Dictionary in credits["assets"]:
		credited[entry["file"]] = entry
	var found := 0
	for d: String in DIRS:
		for f in DirAccess.get_files_at(d):
			if f.get_extension() in ["wav", "ogg", "mp3"]:
				found += 1
				var rel := (d + f).trim_prefix("res://")
				assert_bool(credited.has(rel)).override_failure_message("%s not credited" % rel).is_true()
				var entry: Dictionary = credited[rel]
				assert_bool(entry["license"] in ALLOWED_LICENSES).override_failure_message("%s: license %s" % [rel, entry["license"]]).is_true()
				assert_str(entry["source"]).starts_with("https://")
	assert_int(found).is_greater(10)
