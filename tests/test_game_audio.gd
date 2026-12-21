extends GdUnitTestSuite
## Sound effects and music (P5-1): events play sounds, throttling, and every audio file is credited.

const DIR := "res://assets/third_party/generated/"


func _audio() -> GameAudio:
	var audio: GameAudio = auto_free(GameAudio.new())
	add_child(audio)
	return audio


func _busy(audio: GameAudio) -> int:
	var n := 0
	for child in audio.get_children():
		if child is AudioStreamPlayer and child.playing and child.stream != GameAudio.MUSIC:
			n += 1
	return n


func test_music_plays_and_loops() -> void:
	var audio := _audio()
	assert_bool(audio.music_playing()).is_true()


func test_event_plays_a_sound() -> void:
	var audio := _audio()
	EventBus.skill_bought.emit(&"x", 1)
	assert_int(_busy(audio)).is_equal(1)


func test_same_effect_is_throttled() -> void:
	var audio := _audio()
	assert_bool(audio.play_sfx(GameAudio.SFX_DEFEATED)).is_true()
	assert_bool(audio.play_sfx(GameAudio.SFX_DEFEATED)).is_false()
	assert_bool(audio.play_sfx(GameAudio.SFX_MATERIAL)).is_true()


func test_voices_are_limited() -> void:
	var audio := _audio()
	var streams: Array[AudioStream] = [GameAudio.SFX_DEFEATED, GameAudio.SFX_MATERIAL, GameAudio.SFX_UNLOCKED,
		GameAudio.SFX_RAINBOW, GameAudio.SFX_LEVELED, GameAudio.SFX_SKILL, GameAudio.SFX_TEAM, GameAudio.SFX_AREA,
		GameAudio.SFX_COMPLETED]
	var played := 0
	for s in streams:
		if audio.play_sfx(s):
			played += 1
	assert_int(played).is_less_equal(GameAudio.SFX_VOICES)


func test_every_audio_file_is_credited() -> void:
	var credits: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/credits.json"))
	var credited := {}
	for entry: Dictionary in credits["assets"]:
		credited[entry["file"]] = entry["license"]
	for f in DirAccess.get_files_at(DIR):
		if f.get_extension() in ["wav", "ogg", "mp3"]:
			var rel := (DIR + f).trim_prefix("res://")
			assert_bool(credited.has(rel)).override_failure_message("%s not credited" % rel).is_true()
			assert_str(credited[rel]).is_equal("CC0 1.0")
