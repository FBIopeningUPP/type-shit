extends Control

signal change_screen(screen_name: String)

@onready var dial: Control = %Dial
@onready var card_upload: Button = %CardUpload
@onready var file_dialog: FileDialog = %AudioFileDialog
@onready var card_demo: Button = %CardDemo
@onready var sensitivity_slider: HSlider = %SensitivitySlider
@onready var sensitivity_label: Label = %SensitivityLabel
@onready var min_gap_slider: HSlider = %MinGapSlider
@onready var min_gap_label: Label = %MinGapLabel
@onready var btn_start: Button = %BtnStart
@onready var best_score_label: Label = %BestScoreLabel
@onready var scroll_speed_slider: HSlider = %ScrollSpeedSlider
@onready var scroll_speed_label: Label = %ScrollSpeedLabel
@onready var music_vol_slider: HSlider = %MusicVolSlider
@onready var music_vol_label: Label = %MusicVolLabel
@onready var sfx_vol_slider: HSlider = %SfxVolSlider
@onready var sfx_vol_label: Label = %SfxVolLabel
@onready var preview_player: AudioStreamPlayer = %PreviewPlayer
var _web_cb: JavaScriptObject
func _ready() -> void:
	card_upload.pressed.connect(func():
		_select_station(93.7, "Upload a song")
		if OS.has_feature("web"):
			_open_web_file_picker()
		else:
			file_dialog.popup_centered(Vector2i(800, 500))
	)
	card_demo.pressed.connect(func():
		_select_station(105.5, "Demo Track")
		GameState.song_stream = null
		GameState.song_title = "Demo Track"
		_refresh_best_score()
		preview_player.stop()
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
	%BtnEditor.pressed.connect(func(): change_screen.emit("editor"))
	
	dial.set_frequency(GameState.selected_freq, false)
	
	file_dialog.file_selected.connect(_on_audio_file_selected)
	
	scroll_speed_slider.value = GameState.scroll_speed
	music_vol_slider.value = GameState.music_volume
	sfx_vol_slider.value = GameState.sfx_volume
	scroll_speed_label.text = "Scroll Speed: %d px/s" % int(GameState.scroll_speed)
	music_vol_label.text = "Music Volume: %d%%" % int(GameState.music_volume)
	sfx_vol_label.text = "SFX Volume: %d%%" % int(GameState.sfx_volume)
	
	scroll_speed_slider.value_changed.connect(func(v: float):
		GameState.scroll_speed = v
		scroll_speed_label.text = "Scroll Speed: %d px/s" % int(v)
	)
	music_vol_slider.value_changed.connect(func(v: float):
		GameState.music_volume = v
		music_vol_label.text = "Music Volume: %d%%" % int(v)
		GameState.apply_audio_volume()
	)
	sfx_vol_slider.value_changed.connect(func(v: float):
		GameState.sfx_volume = v
		sfx_vol_label.text = "SFX Volume: %d%%" % int(v)
		GameState.apply_audio_volume()
	)
	%BtnDiffEasy.pressed.connect(func(): _set_difficulty("Easy"))
	%BtnDiffNormal.pressed.connect(func(): _set_difficulty("Normal"))
	%BtnDiffHard.pressed.connect(func(): _set_difficulty("Hard"))
	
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
		GameState.song_bpm = 120.0
		card_upload.text = "93.7 - " + GameState.song_title
		_refresh_best_score()
		preview_player.stream = stream
		preview_player.play()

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

func _set_difficulty(diff: String) -> void:
	GameState.selected_difficulty = diff
	Conductor.play_tune_sfx()
	_refresh_best_score()

func _open_web_file_picker() -> void:
	_web_cb = JavaScriptBridge.create_callback(_open_web_file_loaded)
	JavaScriptBridge.get_interface("window")._gd_file_cb = _web_cb
	JavaScriptBridge.eval("""
		const inp = document.createElement('input');
		inp.type = 'file';
		inp.accept = '.mp3,.ogg,.wav';
		inp.onchange = async (e) => {
			const f = e.target.files[0];
			if (!f) return;
			const buf = new Uint8Array(await f.arrayBuffer());
			window._gd_file_cb(f.name, Array.from(buf));
		};
		inp.click();
	""")

func _open_web_file_loaded(args: Array) -> void:
	var file_name: String = str(args[0])
	var bytes := PackedByteArray(args[1])
	var ext := file_name.get_extension().to_lower()
	var stream: AudioStream = null
	match ext:
		"mp3": stream = AudioStreamMP3.load_from_buffer(bytes)
		"ogg": stream = AudioStreamOggVorbis.load_from_buffer(bytes)
		"wav": stream = AudioStreamWAV.load_from_buffer(bytes)
	if stream:
		GameState.song_stream = stream
		GameState.song_title = file_name.get_basename()
		GameState.song_bpm = 120
		card_upload.text = "93.7 - " + GameState.song_title
		_refresh_best_score()
		preview_player.stream = stream
		preview_player.play()

func _exit_tree() -> void:
	preview_player.stop()
