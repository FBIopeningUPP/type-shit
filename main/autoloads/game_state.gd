extends Node

var selected_freq: float = 93.7
var selected_station_name: String = "Night shift signals"
var song_title: String = "Demo Track"
var song_stream: AudioStream = null
var song_bpm: float = 120

var senstivity: float = 62 
var min_gap_ms: float = 120

var audio_offset_ms: float = 0
var visual_offset_ms: float = 0

var score: int = 0
var max_combo: int = 0
var accuracy: float = 100
var judgements: Dictionary = {
	"marvelous": 0,
	"perfect": 0,
	"great": 0,
	"good": 0,
	"miss": 0,
}

func reset_results() -> void:
	score = 0
	max_combo = 0 
	accuracy = 100
	for k in judgements.keys():
		judgements[k] = 0
