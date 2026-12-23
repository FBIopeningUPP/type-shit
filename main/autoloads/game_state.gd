extends Node

const KEYBIND_PRESETS := {
	"DFJK": [KEY_D, KEY_F, KEY_J, KEY_K],
	"AS;'": [KEY_A, KEY_S, KEY_SEMICOLON, KEY_APOSTROPHE],
	"ZX,.": [KEY_Z, KEY_X, KEY_COMMA, KEY_PERIOD],
}

var keybind_preset: String = "DFJK"

var selected_freq: float = 93.7
var selected_station_name: String = "Night shift signals"
var song_title: String = "Demo Track"
var song_stream: AudioStream = null
var song_bpm: float = 120

var sensitivity: float = 62 
var min_gap_ms: float = 120

var audio_offset_ms: float = 0

var score: int = 0
var max_combo: int = 0
var accuracy: float = 100
var failed: bool = false
var last_signal: float = 100
var last_was_new_record: bool = false

var judgments: Dictionary = {
	"marvelous": 0,
	"perfect": 0,
	"great": 0,
	"good": 0,
	"miss": 0,
}

const SAVE_PATH := "user://save.json"
const SETTINGS_PATH := "user://settings.cfg"

var high_scores: Dictionary = {}
var scroll_speed: float = 650

var music_volume: float = 85
var sfx_volume: float = 85
var selected_difficulty: String = "Normal"
var selected_chart_path: String = "res://charts/for_better_tomorrow.json"

var test_chart_path: String = ""
var return_to_editor: bool = false

var editor_audio_path: String = ""
var editor_song_id: String = ""

func _ready() -> void:
	load_scores()
	load_settings()
	apply_audio_volume()

func apply_keybinds(preset: String) -> void:
	if not KEYBIND_PRESETS.has(preset):
		return
	keybind_preset = preset
	var keys: Array = KEYBIND_PRESETS[preset]
	for i in range(4):
		var action := "lane_" + str(i)
		InputMap.action_erase_events(action)
		var ev := InputEventKey.new()
		ev.physical_keycode = keys[i]
		InputMap.action_add_event(action, ev)

func load_scores() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		high_scores = parsed

func save_current_score(grade: String) -> void:
	var key := _record_key(song_title)
	var prev: Dictionary = high_scores.get(key, {})
	if score > int(prev.get("score", -1)):
		high_scores[key] = {
			"score": score,
			"accuracy": accuracy,
			"max_combo": max_combo,
			"grade": grade,
		}
		var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		file.store_string(JSON.stringify(high_scores, "\t"))
	if failed:
		return
	last_was_new_record = score > int(prev.get("score", -1))

func get_best_score(title: String, difficulty: String = "") -> Dictionary:
	var diff := difficulty if difficulty != "" else selected_difficulty
	var key := "%s::%s" % [title, diff]
	if high_scores.has(key):
		return high_scores[key]
	return high_scores.get(title, {})

func reset_results() -> void:
	score = 0
	max_combo = 0 
	accuracy = 100
	for k in judgments.keys():
		judgments[k] = 0
	failed = false
	last_signal = 100
	last_was_new_record = false
		
func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("gameplay", "sensitivity", sensitivity)
	cfg.set_value("gameplay", "min_gap_ms", min_gap_ms)
	cfg.set_value("gameplay", "scroll_speed", scroll_speed)
	cfg.set_value("calibration", "audio_offset_ms", audio_offset_ms)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("gameplay", "keybind_preset", keybind_preset)
	cfg.set_value("gameplay", "selected_difficulty", selected_difficulty)
	cfg.save(SETTINGS_PATH)

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	sensitivity = float(cfg.get_value("gameplay", "sensitivity", sensitivity))
	min_gap_ms = float(cfg.get_value("gameplay", "min_gap_ms", min_gap_ms))
	scroll_speed = float(cfg.get_value("gameplay", "scroll_speed", scroll_speed))
	audio_offset_ms = float(cfg.get_value("calibration", "audio_offset_ms", audio_offset_ms))
	music_volume = float(cfg.get_value("audio", "music_volume", music_volume))
	sfx_volume = float(cfg.get_value("audio", "sfx_volume", sfx_volume))
	keybind_preset = str(cfg.get_value("gameplay", "keybind_preset", keybind_preset))
	selected_difficulty = str(cfg.get_value("gameplay", "selected_difficulty", selected_difficulty))
	
func apply_audio_volume() -> void:
	_set_bus_pct(&"Music", music_volume)
	_set_bus_pct(&"SFX", sfx_volume)

func _set_bus_pct(bus_name: StringName, pct: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	AudioServer.set_bus_mute(idx, pct <= 0)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(pct / 100, 0.001)))

func _record_key(title: String) -> String:
	return "%s::%s" % [title, selected_difficulty]
