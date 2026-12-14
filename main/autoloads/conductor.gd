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

func _ready() -> void:
	add_child(player)
	player.finished.connect(_on_player_finished)
	
func play_song(stream: AudioStream, song_bpm: float = 120, offset_ms: float = 0, p_lead_in: float = 2) -> void:
	bpm = song_bpm
	sec_per_beat = 60 / bpm
	audio_offset_ms = offset_ms
	lead_in_time = p_lead_in
	last_reported_beat = -1
	song_position = -lead_in_time
	song_position_in_beats = song_position / sec_per_beat
	player.stream = stream
	_audio_started = false
	is_playing = true

func stop_song() -> void:
	player.stop()
	is_playing = false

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
	song_position_in_beats = song_position / sec_per_beat
	var current_beat := int(floor(song_position_in_beats))
	if current_beat > last_reported_beat:
		last_reported_beat = current_beat
		beat.emit(current_beat)
		
func _on_player_finished() -> void:
	is_playing = false
	song_finished.emit()
