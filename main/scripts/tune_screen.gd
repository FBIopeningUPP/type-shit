extends Control

signal change_screen(screen_name: String)

@onready var dial: Control = %Dial
@onready var card_upload: Button = %CardUpload
@onready var file_dialog: FileDialog = %AudioFileDialog
@onready var card_capture: Button = %CardCapture
@onready var card_demo: Button = %CardDemo
@onready var sensitivity_slider: HSlider = %SensitivitySlider
@onready var sensitivity_label: Label = %SensitivityLabel
@onready var min_gap_slider: HSlider = %MinGapSlider
@onready var min_gap_label: Label = %MinGapLabel
@onready var btn_start: Button = %BtnStart
@onready var audio_offset_slider: HSlider = %AudioOffsetSlider
@onready var audio_offset_label: Label = %AudioOffsetLabel
@onready var visual_offset_slider: HSlider = %VisualOffsetSlider
@onready var visual_offset_label: Label = %VisualOffsetLabel
@onready var best_score_label: Label = %BestScoreLabel
@onready var btn_calibrate: Button = %BtnCalibrate
var _calibrating: bool = false
var _cal_taps: Array[float] = []
var _cal_start_ms: int = 0

func _ready() -> void:
	card_upload.pressed.connect(func():
		_select_station(93.7, "Upload a song")
		file_dialog.popup_centered(Vector2i(800, 500))
	)
	card_capture.pressed.connect(func(): _select_station(99.1, "Capture Audio"))
	card_demo.pressed.connect(func():
		_select_station(105.5, "Demo Track")
		GameState.song_stream = null
		GameState.song_title = "Demo Track"
		_refresh_best_score()
	)
	sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	min_gap_slider.value_changed.connect(_on_min_gap_changed)
	sensitivity_slider.value = GameState.sensitivity
	min_gap_slider.value = GameState.min_gap_ms
	_on_sensitivity_changed(sensitivity_slider.value)
	_on_min_gap_changed(min_gap_slider.value)
	
	btn_start.pressed.connect(func():
		GameState.save_settings()
		change_screen.emit("game")
	)
	
	dial.set_frequency(GameState.selected_freq, false)
	
	file_dialog.file_selected.connect(_on_audio_file_selected)
	
	audio_offset_slider.value = GameState.audio_offset_ms
	visual_offset_slider.value = GameState.visual_offset_ms
	audio_offset_slider.value_changed.connect(func(v: float):
		GameState.audio_offset_ms = v
		audio_offset_label.text = "Audio Offset: %d ms" % int(v)
	)
	visual_offset_slider.value_changed.connect(func(v: float):
		GameState.visual_offset_ms = v
		visual_offset_label.text = "Visual Offset: %d ms" % int(v)
	)
	_refresh_best_score()
	btn_calibrate.pressed.connect(_start_calibration)
func _select_station(freq: float, station_name: String) -> void:
	GameState.selected_freq = freq
	GameState.selected_station_name = station_name
	dial.set_frequency(freq, true)
	Conductor.play_tune_sfx()
	
func _on_sensitivity_changed(val: float) -> void:
	GameState.sensitivity = val
	sensitivity_label.text = "Sensitivity: %d%%" % int(val)

func _on_min_gap_changed(val: float) -> void:
	GameState.min_gap_ms = val
	min_gap_label.text = "Minimum gap: %d ms" % int(val)

func _on_audio_file_selected(path: String) -> void:
	var ext := path.get_extension().to_lower()
	var stream: AudioStream = null
	match ext:
		"mp3":
			stream = AudioStreamMP3.load_from_file(path)
		"ogg":
			stream = AudioStreamOggVorbis.load_from_file(path)
		"wav":
			stream = AudioStreamWAV.load_from_file(path)
		_:
			push_error("Unsupported audio format: " + ext)
			return
	if stream:
		GameState.song_stream = stream
		GameState.song_title = path.get_file().get_basename()
		card_upload.text = "93.7 - " + GameState.song_title
		_refresh_best_score()

func _refresh_best_score() -> void:
	var best := GameState.get_best_score(GameState.song_title)
	if best.is_empty():
		best_score_label.text = "%s | NO RECORD YET" % GameState.song_title
	else:
		best_score_label.text = "%s | best: %s (%d, %.1f%%)" % [
			GameState.song_title,
			best.get("grade", "-"),
			int(best.get("score", 0)),
			float(best.get("accuracy", 0)),
		]

func _start_calibration() -> void:
	if _calibrating:
		return
	_calibrating = true
	_cal_taps.clear()
	_cal_start_ms = Time.get_ticks_msec()
	btn_calibrate.text = "Tap SPACE on each tick (0/4)..."
	for i in range(4):
		get_tree().create_timer(i * 0.5).timeout.connect(func():
			if _calibrating:
				Conductor.play_hit_sfx()
		)

func _unhandled_input(event: InputEvent) -> void:
	if not _calibrating:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		var elapsed_sec := (Time.get_ticks_msec() - _cal_start_ms) / 1000.0
		var beat_idx := clampi(roundi(elapsed_sec / 0.5), 0, 3)
		var error_ms := (elapsed_sec - (beat_idx * 0.5)) * 1000
		_cal_taps.append(error_ms)
		btn_calibrate.text = "Tap SPACE on each tick (%d/4)..." % _cal_taps.size()
		if _cal_taps.size() >= 4:
			var sum := 0.0
			for t in _cal_taps:
				sum += t
			var avg_ms := clampf(sum / _cal_taps.size(), -200, 200)
			audio_offset_slider.value = snappedf(avg_ms, 5)
			_calibrating = false
			btn_calibrate.text = "Calibrated: %d ms (click to redo)" % int(audio_offset_slider.value)
