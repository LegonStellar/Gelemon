class_name GameAudio
extends Node
## Sound effects and music (P5-1). Listens to EventBus and plays short sounds; plays the music
## loop. Added by StartScreen and Main (there is no autoload for it), so the music restarts when
## the scene switches. All files are in assets/third_party/generated and listed in credits.json.
## Volume is the Master bus (Settings), so the settings slider covers everything here.

const DIR := "res://assets/third_party/generated/"
const MUSIC: AudioStream = preload(DIR + "music_loop.wav")
const SFX_DEFEATED: AudioStream = preload(DIR + "enemy_defeated.wav")
const SFX_MATERIAL: AudioStream = preload(DIR + "material_collected.wav")
const SFX_UNLOCKED: AudioStream = preload(DIR + "creature_unlocked.wav")
const SFX_RAINBOW: AudioStream = preload(DIR + "creature_rainbow.wav")
const SFX_LEVELED: AudioStream = preload(DIR + "creature_leveled.wav")
const SFX_SKILL: AudioStream = preload(DIR + "skill_bought.wav")
const SFX_TEAM: AudioStream = preload(DIR + "team_changed.wav")
const SFX_AREA: AudioStream = preload(DIR + "area_unlocked.wav")
const SFX_COMPLETED: AudioStream = preload(DIR + "game_completed.wav")
const SFX_HIT: AudioStream = preload(DIR + "hit.wav")

## Music volume in dB (quiet, under the effects).
const MUSIC_DB := -14.0
## Effect volume in dB.
const SFX_DB := -6.0
const HIT_DB := -16.0
## Effects that can overlap at once; a new one beyond this is dropped.
const SFX_VOICES := 8
## Shortest time between two plays of the same effect, in seconds (busy fights, many drops).
const MIN_GAP := 0.06
const HIT_MIN_GAP := 0.12

var _music: AudioStreamPlayer
var _voices: Array[AudioStreamPlayer] = []
var _last_play: Dictionary = {}


func _ready() -> void:
	# Keep playing while the arena is paused under a panel.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music = AudioStreamPlayer.new()
	_music.stream = MUSIC
	_music.volume_db = MUSIC_DB
	_music.finished.connect(_music.play)
	add_child(_music)
	for i in SFX_VOICES:
		var voice := AudioStreamPlayer.new()
		voice.volume_db = SFX_DB
		add_child(voice)
		_voices.append(voice)
	EventBus.enemy_defeated.connect(func(_id: StringName, _rainbow: bool) -> void: play_sfx(SFX_DEFEATED))
	EventBus.enemy_damaged.connect(func(_id: StringName, _a: float, _p: Vector2) -> void: play_sfx(SFX_HIT, HIT_DB, HIT_MIN_GAP))
	EventBus.material_collected.connect(func(_id: StringName, _n: int) -> void: play_sfx(SFX_MATERIAL))
	EventBus.creature_unlocked.connect(func(_id: StringName) -> void: play_sfx(SFX_UNLOCKED))
	EventBus.creature_became_rainbow.connect(func(_id: StringName) -> void: play_sfx(SFX_RAINBOW))
	EventBus.creature_leveled.connect(func(_id: StringName, _l: int) -> void: play_sfx(SFX_LEVELED))
	EventBus.skill_bought.connect(func(_id: StringName, _r: int) -> void: play_sfx(SFX_SKILL))
	EventBus.team_changed.connect(func() -> void: play_sfx(SFX_TEAM))
	EventBus.area_unlocked.connect(func(_id: StringName) -> void: play_sfx(SFX_AREA))
	EventBus.game_completed.connect(func() -> void: play_sfx(SFX_COMPLETED))
	_music.play()


## Plays an effect on a free voice. Returns false if it was skipped (same effect too soon, or
## every voice busy).
func play_sfx(stream: AudioStream, db: float = SFX_DB, min_gap: float = MIN_GAP) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last_play.get(stream, -INF)) < min_gap:
		return false
	for voice in _voices:
		if not voice.playing:
			_last_play[stream] = now
			voice.stream = stream
			voice.volume_db = db
			voice.play()
			return true
	return false


## True while the music loop is playing.
func music_playing() -> bool:
	return _music != null and _music.playing
