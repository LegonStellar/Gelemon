extends Node
## Sound effects and music (P5-1). Autoload "GameAudio", so the music keeps playing across
## screens. Listens to EventBus and plays short sounds, clicks every BaseButton that enters the
## tree, and loops the music. Music plays on the Music bus, every effect (clicks too) on the SFX
## bus; Settings sets the volume of each bus. Files are listed in assets/credits.json.

const SFX_DIR := "res://assets/third_party/kenney_interface_sounds/"
const MUSIC: AudioStream = preload("res://assets/third_party/cleytonkauffman_snow_theme/BGM_Snow_Theme_Loop.ogg")
const SFX_DEFEATED: AudioStream = preload(SFX_DIR + "drop_002.ogg")
const SFX_MATERIAL: AudioStream = preload(SFX_DIR + "pluck_001.ogg")
const SFX_UNLOCKED: AudioStream = preload(SFX_DIR + "confirmation_002.ogg")
const SFX_RAINBOW: AudioStream = preload(SFX_DIR + "maximize_006.ogg")
const SFX_LEVELED: AudioStream = preload(SFX_DIR + "confirmation_004.ogg")
const SFX_SKILL: AudioStream = preload(SFX_DIR + "bong_001.ogg")
const SFX_TEAM: AudioStream = preload(SFX_DIR + "switch_003.ogg")
const SFX_AREA: AudioStream = preload(SFX_DIR + "open_002.ogg")
const SFX_COMPLETED: AudioStream = preload(SFX_DIR + "maximize_009.ogg")
const SFX_HIT: AudioStream = preload(SFX_DIR + "tick_001.ogg")
const SFX_CLICK: AudioStream = preload(SFX_DIR + "click_003.ogg")

## Music volume in dB (quiet, under the effects; the Music slider scales it further).
const MUSIC_DB := -8.0
## Effect volume in dB.
const SFX_DB := -4.0
const HIT_DB := -14.0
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
	Settings.apply_all()
	var music_stream := MUSIC as AudioStreamOggVorbis
	if music_stream != null:
		music_stream.loop = true
	_music = AudioStreamPlayer.new()
	_music.stream = MUSIC
	_music.volume_db = MUSIC_DB
	_music.bus = Settings.MUSIC_BUS_NAME
	add_child(_music)
	for i in SFX_VOICES:
		var voice := AudioStreamPlayer.new()
		voice.volume_db = SFX_DB
		voice.bus = Settings.SFX_BUS_NAME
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
	# Every button in the game clicks, without each screen knowing about the audio.
	get_tree().node_added.connect(_on_node_added)
	_music.play()


## Plays an effect on a free voice (SFX bus). Returns false if it was skipped (same effect too
## soon, or every voice busy).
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


## Plays the button click.
func play_click() -> bool:
	return play_sfx(SFX_CLICK)


## True while the music loop is playing.
func music_playing() -> bool:
	return _music != null and _music.playing


## The player that plays the music (for tests).
func music_player() -> AudioStreamPlayer:
	return _music


## The effect voices (for tests).
func voices() -> Array[AudioStreamPlayer]:
	return _voices


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		(node as BaseButton).pressed.connect(play_click)


func _exit_tree() -> void:
	# Free the players so the playing stream is released cleanly at exit.
	if _music != null:
		_music.free()
		_music = null
	for voice in _voices:
		voice.free()
	_voices.clear()
