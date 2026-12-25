extends Node
## All audio. Autoload: Sfx. The contract is in docs/DESIGN.md.
##
## Loudness is balanced in the files themselves (assets/audio/source/make_audio.py),
## so `db` below only holds corrections.

const MUSIC_BUS := &"Music"
const SFX_BUS := &"SFX"

const MASTER_DB: float = -2.0          # headroom for many sounds at once
const LIMIT_DB: float = -1.0
const WEB_MASTER_DB: float = -6.5      # the web skips the limiter, so peaks need more room

const POOL_SIZE: int = 14
const SAME_SOUND_GAP_MSEC: int = 28     # a whole board of plates landing must not clip

const SFX_PATH := "res://assets/audio/sfx/%s.ogg"
const MUSIC_PATH := "res://assets/audio/music/%s.ogg"

# name -> [random pitch variation +-, number of variants (files name_1, name_2, ...)]
const SOUNDS: Dictionary = {
	&"ui_move": [0.04, 1],
	&"ui_accept": [0.0, 1],
	&"ui_back": [0.0, 1],
	&"plate_land": [0.1, 3],
	&"plate_break": [0.08, 3],
	&"blocked": [0.05, 1],
	&"portal": [0.02, 1],
	&"coolant": [0.02, 1],
	&"ignite": [0.05, 1],
	&"tick": [0.0, 1],
	&"stuck": [0.0, 1],
	&"rewind": [0.04, 1],
	&"explosion": [0.03, 1],
	&"defused": [0.0, 1],
	&"star": [0.0, 1],
	&"new_best": [0.0, 1],
	&"step": [0.0, 1],
	&"wipe": [0.05, 1],
}

# name -> volume correction in dB
const TRACKS: Dictionary = {&"menu": 4.5, &"game": 0.0, &"credits": 0.0}

# Minor pentatonic in semitones around the A of the step sound; fits the game music.
const STEP_SCALE: Array[int] = [-12, -9, -7, -5, -2, 0, 3, 5, 7, 10, 12, 15, 17]
const STEP_TOP_NOTES: int = 5           # long streaks keep dancing on the highest ones

const FADE_TIME: float = 0.9
const MUFFLE_TIME: float = 0.35
const MUFFLE_DB: float = -8.0
const OPEN_CUTOFF_HZ: float = 16000.0
const MUFFLED_CUTOFF_HZ: float = 650.0
const TENSION_TEMPO: float = 0.07       # music is up to 7 % faster

## Read it before `set_muffled(true)` if you want to restore the earlier state.
var is_muffled: bool = false

# Loaded at start-up instead of preloaded, so that a fresh checkout imports cleanly.
var _sounds: Dictionary = {}            # name -> Array of streams
var _tracks: Dictionary = {}            # name -> stream

var _pool: Array[AudioStreamPlayer] = []
var _pool_started: PackedInt64Array = []
var _last_played: Dictionary = {}
var _warned: Dictionary = {}

var _music_players: Array[AudioStreamPlayer] = []
var _music_levels: Array[float] = [0.0, 0.0]
var _music_track_db: Array[float] = [0.0, 0.0]
var _active_music: int = 0
var _track: StringName = &""
var _music_tween: Tween

var _fuse: AudioStreamPlayer
var _fuse_level: float = 0.0
var _fuse_on: bool = false

var _tension: float = 0.0
var _tension_target: float = 0.0
var _muffle: float = 0.0
var _low_pass: AudioEffectLowPassFilter


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_create_buses()
	_load_streams()

	for i in POOL_SIZE:
		_pool.append(_create_player(SFX_BUS))
		_pool_started.append(0)
	for i in 2:
		_music_players.append(_create_player(MUSIC_BUS))
	_fuse = _create_player(SFX_BUS)
	_fuse.stream = load(SFX_PATH % "fuse_loop")
	_fuse.process_mode = Node.PROCESS_MODE_PAUSABLE    # no hissing in the pause menu

	Progress.settings_changed.connect(_apply_volumes)
	_apply_volumes()


func _exit_tree() -> void:
	stop_all()


## Silence at once, for quitting.
func stop_all() -> void:
	_fuse_on = false
	_fuse_level = 0.0
	_track = &""
	if _music_tween:
		_music_tween.kill()
	for player in _pool + _music_players:
		player.stop()
	_fuse.stop()


func _process(delta: float) -> void:
	_tension = move_toward(_tension, _tension_target, delta * 1.5)
	for player in _music_players:
		if player.playing:
			_set_pitch(player, 1.0 + _tension * TENSION_TEMPO)

	_fuse_level = move_toward(_fuse_level, 1.0 if _fuse_on else 0.0, delta * (3.0 if _fuse_on else 8.0))
	if _fuse_level > 0.0:
		_set_pitch(_fuse, 0.92 + 0.38 * _tension)
		_fuse.volume_db = lerpf(-7.0, 1.0, _tension) + linear_to_db(_fuse_level)
	elif _fuse.playing:
		_fuse.stop()

	var muffle_goal := 1.0 if is_muffled else 0.0
	if _muffle != muffle_goal:
		_muffle = move_toward(_muffle, muffle_goal, delta / MUFFLE_TIME)
		_apply_volumes()


func play(sound: StringName, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	if not SOUNDS.has(sound):
		_warn_once(sound, "sound")
		return

	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(sound, -1000)) < SAME_SOUND_GAP_MSEC:
		return
	_last_played[sound] = now

	var jitter: float = SOUNDS[sound][0]
	var player := _take_player(now)
	player.stream = (_sounds[sound] as Array).pick_random()
	player.pitch_scale = maxf(0.05, pitch * randf_range(1.0 - jitter, 1.0 + jitter))
	player.volume_db = volume_db
	player.play()


## Musical footstep: climbs a scale as `streak` grows.
func play_step(streak: int) -> void:
	play(&"step", 2.0 ** (STEP_SCALE[_step_note(streak)] / 12.0))


func start_fuse() -> void:
	_fuse_on = true
	if not _fuse.playing:
		_fuse.volume_db = -60.0
		_fuse.play(randf() * _fuse.stream.get_length())


## Also lets the music calm down.
func stop_fuse() -> void:
	_fuse_on = false
	_tension_target = 0.0


## 0 = calm, 1 = about to blow. Called every frame while the fuse burns.
func set_tension(amount: float) -> void:
	_tension_target = clampf(amount, 0.0, 1.0)


## &"menu", &"game" or &"credits"; &"" fades music out.
func play_music(track: StringName) -> void:
	if track == _track:
		return
	if track != &"" and not TRACKS.has(track):
		_warn_once(track, "music track")
		return
	_track = track

	if _music_tween:
		_music_tween.kill()
	_music_tween = create_tween().set_parallel()

	var old := _active_music
	_active_music = 1 - old
	_music_tween.tween_method(_set_music_level.bind(old), _music_levels[old], 0.0, FADE_TIME)

	var player := _music_players[_active_music]
	player.stop()
	_set_music_level(0.0, _active_music)
	if track == &"":
		return
	player.stream = _tracks[track]
	_music_track_db[_active_music] = TRACKS[track]
	player.play()
	_music_tween.tween_method(_set_music_level.bind(_active_music), 0.0, 1.0, FADE_TIME)


## Duck / low-pass the music (pause menu, stuck, after an explosion).
func set_muffled(muffled: bool) -> void:
	is_muffled = muffled


func _step_note(streak: int) -> int:
	var last := STEP_SCALE.size() - 1
	if streak <= last:
		return maxi(0, streak)
	return last - (STEP_TOP_NOTES - 1) + absi(posmod(streak - last, (STEP_TOP_NOTES - 1) * 2) - (STEP_TOP_NOTES - 1))


func _set_music_level(level: float, index: int) -> void:
	_music_levels[index] = level
	var player := _music_players[index]
	# sqrt keeps the sum of two crossfading tracks about equally loud
	player.volume_db = _music_track_db[index] + linear_to_db(maxf(0.0001, sqrt(level)))
	if level <= 0.0 and player.playing:
		player.stop()


func _set_pitch(player: AudioStreamPlayer, pitch: float) -> void:
	if absf(player.pitch_scale - pitch) > 0.002:
		player.pitch_scale = pitch


## A free player, or the one that has been playing for the longest time.
func _take_player(now: int) -> AudioStreamPlayer:
	var best := 0
	for i in POOL_SIZE:
		if not _pool[i].playing:
			best = i
			break
		if _pool_started[i] < _pool_started[best]:
			best = i
	_pool_started[best] = now
	return _pool[best]


func _create_player(bus: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus
	add_child(player)
	return player


func _load_streams() -> void:
	for sound: StringName in SOUNDS:
		var variants: int = SOUNDS[sound][1]
		var streams: Array[AudioStream] = []
		for i in variants:
			streams.append(load(SFX_PATH % (sound if variants == 1 else "%s_%d" % [sound, i + 1])))
		_sounds[sound] = streams
	for track: StringName in TRACKS:
		_tracks[track] = load(MUSIC_PATH % track)


func _create_buses() -> void:
	# Not add_bus(): on the web Godot 4.7 puts that bus before Master, which cuts Master off
	# from the speakers and leaves the whole game silent.
	var names: Array[StringName] = [&"Master", MUSIC_BUS, SFX_BUS]
	AudioServer.bus_count = names.size()
	for i in range(1, names.size()):
		AudioServer.set_bus_name(i, names[i])
		AudioServer.set_bus_send(i, names[0])
	AudioServer.set_bus_volume_db(0, WEB_MASTER_DB if OS.has_feature("web") else MASTER_DB)
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = LIMIT_DB
	AudioServer.add_bus_effect(0, limiter)

	# Web builds play samples, which skip bus effects: there only the volume drops.
	_low_pass = AudioEffectLowPassFilter.new()
	_low_pass.cutoff_hz = OPEN_CUTOFF_HZ
	var music_bus := AudioServer.get_bus_index(MUSIC_BUS)
	AudioServer.add_bus_effect(music_bus, _low_pass)
	AudioServer.set_bus_effect_enabled(music_bus, 0, false)


func _apply_volumes() -> void:
	var music_bus := AudioServer.get_bus_index(MUSIC_BUS)
	_set_bus_volume(music_bus, Progress.music_volume, _muffle * MUFFLE_DB)
	_set_bus_volume(AudioServer.get_bus_index(SFX_BUS), Progress.sfx_volume, 0.0)
	_low_pass.cutoff_hz = OPEN_CUTOFF_HZ * (MUFFLED_CUTOFF_HZ / OPEN_CUTOFF_HZ) ** _muffle
	AudioServer.set_bus_effect_enabled(music_bus, 0, _muffle > 0.0)


func _set_bus_volume(bus: int, volume: float, extra_db: float) -> void:
	AudioServer.set_bus_mute(bus, volume <= 0.001)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(0.001, volume)) + extra_db)


func _warn_once(what: StringName, kind: String) -> void:
	if not _warned.has(what):
		_warned[what] = true
		push_warning("Sfx: unknown %s '%s'" % [kind, what])
