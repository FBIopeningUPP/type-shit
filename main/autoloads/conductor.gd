extends Node

signal beat(beat_number:int)
signal song_finished

@export var bpm: float = 120
@export var audio_offset_ms: float = 0

var song_position: float = 0
var song_position_in_beats: float = 0
var sec_per_beat: float = .5
var last_reported_beat: int = -1
var is_playing: bool = false
var lead_in_time: float = 2
var _audio_started: bool = false

@onready var player: AudioStreamPlayer = AudioStreamPlayer.new()
@onready var sfx_player: AudioStreamPlayer = AudioStreamPlayer.new()
@onready var miss_player: AudioStreamPlayer = AudioStreamPlayer.new()
var _lane_wavs: Array[AudioStreamWAV] = []
var _tune_wav: AudioStreamWAV

signal live_onset(target_time: float, is_heavy: bool)

@onready var lookahead_player: AudioStreamPlayer = AudioStreamPlayer.new()
var _spectrum: AudioEffectSpectrumAnalyzerInstance
var _spec_history: Array[float] = []
var _last_live_onset: float = -1
var _miss_wav: AudioStreamWAV
func _ready() -> void:
	add_child(player)
	player.finished.connect(_on_player_finished)
	player.bus = &"Music"
	add_child(sfx_player)
	sfx_player.bus = &"SFX"
	add_child(miss_player)
	miss_player.bus = &"SFX"
	add_child(lookahead_player)
	lookahead_player.bus = &"Analysis"
	var bus_idx := AudioServer.get_bus_index(&"Analysis")
	if bus_idx != -1:
		_spectrum = AudioServer.get_bus_effect_instance(bus_idx, 0) as AudioEffectSpectrumAnalyzerInstance
	_tune_wav = _make_click_wav(320, 0.06, true)
	for freq in [523.25, 659.25, 783.99, 1046]:
		_lane_wavs.append(_make_click_wav(freq, 0.04))
	_miss_wav = _make_click_wav(110, 0.09, true)
func play_song(stream: AudioStream, song_bpm: float = 120, offset_ms: float = 0, p_lead_in: float = 2) -> void:
	bpm = song_bpm
	sec_per_beat = 60 / bpm
	audio_offset_ms = offset_ms
	lead_in_time = p_lead_in
	last_reported_beat = -1
	song_position = -lead_in_time
	song_position_in_beats = song_position / sec_per_beat
	player.stream = stream
	_spec_history.clear()
	_last_live_onset = -1
	lookahead_player.stream = stream
	if stream != null:
		lookahead_player.play()
	_audio_started = false
	is_playing = true

func stop_song() -> void:
	player.stop()
	is_playing = false
	lookahead_player.stop()

func _process(delta: float) -> void:
	if not is_playing:
		return
	
	if not _audio_started:
		song_position += delta
		if song_position >= 0:
			_audio_started = true
			if player.stream != null:
				player.play()
	else:
		if player.stream != null:
			var time := (
				player.get_playback_position()
				+ AudioServer.get_time_since_last_mix()
				- AudioServer.get_output_latency()
				- (audio_offset_ms / 1000)
			)
			song_position = maxf(time, 0)
		else:
			song_position += delta
	if _spectrum and lookahead_player.playing:
		var bass := _spectrum.get_magnitude_for_frequency_range(40, 180).length()
		var mid := _spectrum.get_magnitude_for_frequency_range(180, 2000).length()
		var energy := bass * 1.4 + mid
		var avg := 0.001
		if not _spec_history.is_empty():
			var s := 0
			for h in _spec_history:
				s += h
			avg = maxf(s / _spec_history.size(), 0.002)
		var target_t := song_position + lead_in_time
		var thresh := lerpf(2.2, 1.25, GameState.sensitivity / 100)
		var min_gap := GameState.min_gap_ms / 1000
		if energy > avg * thresh and (target_t - _last_live_onset) >= min_gap:
			live_onset.emit(target_t, bass > avg * (thresh * 1.1))
			_last_live_onset = target_t
		_spec_history.append(energy)
		if _spec_history.size() > 24:
			_spec_history.pop_front()
	song_position_in_beats = song_position / sec_per_beat
	var current_beat := int(floor(song_position_in_beats))
	if current_beat > last_reported_beat:
		last_reported_beat = current_beat
		beat.emit(current_beat)
		
func _on_player_finished() -> void:
	is_playing = false
	song_finished.emit()
	
func play_hit_sfx(lane: int = 0) -> void:
	sfx_player.stream = _lane_wavs[lane % 4]
	sfx_player.play()

func play_tune_sfx() -> void:
	sfx_player.stream = _tune_wav
	sfx_player.play()

func _make_click_wav(freq: float, duration_sec: float, noisy: bool = false) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * duration_sec)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in range(count):
		var t := float(i) / rate
		var env := 1 - (float(i) / count)
		var sample := randf_range(-.4, .4) if noisy else sin(TAU * freq * t) * 0.45
		bytes.encode_s16(i * 2, int(clampf(sample * env, -1, 1) * 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = bytes
	return wav

func play_miss_sfx() -> void:
	miss_player.stream = _miss_wav
	miss_player.play()
