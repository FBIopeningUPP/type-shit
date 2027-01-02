extends Control
signal change_screen(screen_name: String)
const INK := Color("#222536")
const PLAY_ICON_LIGHT := preload("res://assets/third_party/kenney/ui-pack/png/extra/default/icon_play_light.png")
const GREY_DEPTH := preload("res://assets/third_party/kenney/ui-pack/png/grey/default/button_rectangle_depth_flat.png")
const GREY_DEPTH_2X := preload("res://assets/third_party/kenney/ui-pack/png/grey/double/button_rectangle_depth_flat.png")
const BLUE_DEPTH := preload("res://assets/third_party/kenney/ui-pack/png/blue/default/button_rectangle_depth_flat.png")
const BLUE_FLAT := preload("res://assets/third_party/kenney/ui-pack/png/blue/default/button_rectangle_flat.png")
const DIFF_DEPTH := {
	"Easy": preload("res://assets/third_party/kenney/ui-pack/png/green/double/button_rectangle_depth_flat.png"),
	"Normal": preload("res://assets/third_party/kenney/ui-pack/png/yellow/double/button_rectangle_depth_flat.png"),
	"Hard": preload("res://assets/third_party/kenney/ui-pack/png/red/double/button_rectangle_depth_flat.png"),
}
const DIFF_FLAT := {
	"Easy": preload("res://assets/third_party/kenney/ui-pack/png/green/double/button_rectangle_flat.png"),
	"Normal": preload("res://assets/third_party/kenney/ui-pack/png/yellow/double/button_rectangle_flat.png"),
	"Hard": preload("res://assets/third_party/kenney/ui-pack/png/red/double/button_rectangle_flat.png"),
}
@onready var card_upload: Button = %CardUpload
@onready var file_dialog: FileDialog = %AudioFileDialog
@onready var sensitivity_slider: HSlider = %SensitivitySlider
@onready var sensitivity_label: Label = %SensitivityLabel
@onready var min_gap_slider: HSlider = %MinGapSlider
@onready var min_gap_label: Label = %MinGapLabel
@onready var btn_start: Button = %BtnStart
@onready var best_score_label: Label = %BestScoreLabel
@onready var preview_player: AudioStreamPlayer = %PreviewPlayer
var _web_cb: JavaScriptObject

func _ready() -> void:
	card_upload.set_meta("freq", 93.7)
	card_upload.alignment = HORIZONTAL_ALIGNMENT_LEFT
	card_upload.add_theme_constant_override("icon_max_width", 20)
	card_upload.pressed.connect(func():
		_select_station(93.7, "Upload a song")
		_open_web_file_picker() if OS.has_feature("web") else file_dialog.popup_centered(Vector2i(800, 500))
	)
	sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	min_gap_slider.value_changed.connect(_on_min_gap_changed)
	sensitivity_slider.value = GameState.sensitivity
	min_gap_slider.value = GameState.min_gap_ms
	_on_sensitivity_changed(sensitivity_slider.value)
	_on_min_gap_changed(min_gap_slider.value)
	btn_start.pressed.connect(func(): GameState.save_settings(); change_screen.emit("game"))
	%BtnEditor.pressed.connect(func(): change_screen.emit("editor"))
	file_dialog.file_selected.connect(_on_audio_file_selected)
	%BtnDiffEasy.pressed.connect(func(): _set_difficulty("Easy"))
	%BtnDiffNormal.pressed.connect(func(): _set_difficulty("Normal"))
	%BtnDiffHard.pressed.connect(func(): _set_difficulty("Hard"))
	_update_diff_buttons()
	_populate_chart_cards()
	for c in %Cards.get_children():
		if c != card_upload:
			c.pressed.emit()
			return

func _select_station(freq: float, station_name: String) -> void:
	GameState.selected_freq = freq
	GameState.selected_station_name = station_name
	var top_bar := get_tree().current_scene.get_node_or_null("%TopBar")
	if top_bar:
		top_bar.set_frequency(freq, true)
	_update_station_icons()
	Conductor.play_tune_sfx()

func _style_btn(btn: Button, n_tex: Texture2D, h_tex: Texture2D, p_tex: Texture2D, n_ink: Color, a_ink: Color, tm: float, tmb: float, tmb_p: float, pad_x: float, pad_b: float) -> void:
	btn.add_theme_stylebox_override("normal", _tex_box(n_tex, tm, tmb, pad_x, 10.0, pad_b))
	btn.add_theme_stylebox_override("focus", _tex_box(n_tex, tm, tmb, pad_x, 10.0, pad_b))
	btn.add_theme_stylebox_override("hover", _tex_box(h_tex, tm, tmb, pad_x, 10.0, pad_b))
	btn.add_theme_stylebox_override("pressed", _tex_box(p_tex, tm, tmb_p, pad_x, 14.0, pad_b - 4.0))
	btn.add_theme_color_override("font_color", n_ink)
	btn.add_theme_color_override("font_focus_color", n_ink)
	btn.add_theme_color_override("font_hover_color", a_ink)
	btn.add_theme_color_override("font_pressed_color", a_ink)

func _tex_box(tex: Texture2D, tm: float, tmb: float, pad_x: float, pad_t: float, pad_b: float) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = tm
	sb.texture_margin_top = tm
	sb.texture_margin_right = tm
	sb.texture_margin_bottom = tmb
	sb.content_margin_left = pad_x
	sb.content_margin_top = pad_t
	sb.content_margin_right = pad_x
	sb.content_margin_bottom = pad_b
	return sb

func _update_station_icons() -> void:
	for c in %Cards.get_children():
		if c is Button:
			var sel := is_equal_approx(float(c.get_meta("freq", -1)), GameState.selected_freq)
			c.icon = PLAY_ICON_LIGHT if sel else null
			_style_btn(c, BLUE_DEPTH if sel else GREY_DEPTH, BLUE_DEPTH, BLUE_FLAT, Color.WHITE if sel else INK, Color.WHITE, 10.0, 14.0, 10.0, 20.0, 16.0)

func _update_diff_buttons() -> void:
	var map := {"Easy": %BtnDiffEasy, "Normal": %BtnDiffNormal, "Hard": %BtnDiffHard}
	for d in map.keys():
		var sel: bool = d == GameState.selected_difficulty
		var active_ink: Color = INK if d == "Normal" else Color.WHITE
		_style_btn(map[d], DIFF_DEPTH[d] if sel else GREY_DEPTH_2X, DIFF_DEPTH[d], DIFF_FLAT[d], active_ink if sel else INK, active_ink, 20.0, 28.0, 20.0, 18.0, 16.0)

func _on_sensitivity_changed(val: float) -> void:
	GameState.sensitivity = val
	sensitivity_label.text = "Sensitivity: %d%%" % int(val)

func _on_min_gap_changed(val: float) -> void:
	GameState.min_gap_ms = val
	min_gap_label.text = "Minimum gap: %d ms" % int(val)

func _apply_stream(stream: AudioStream, title: String) -> void:
	if stream == null:
		return
	GameState.song_stream = stream
	GameState.song_title = title
	GameState.song_bpm = 120
	card_upload.text = "93.7 - " + title
	_refresh_best_score()
	preview_player.stream = stream
	preview_player.play()

func _on_audio_file_selected(path: String) -> void:
	var ext := path.get_extension().to_lower()
	var stream: AudioStream = null
	match ext:
		"mp3": stream = AudioStreamMP3.load_from_file(path)
		"ogg": stream = AudioStreamOggVorbis.load_from_file(path)
		"wav": stream = AudioStreamWAV.load_from_file(path)
		_: push_error("Unsupported audio format: " + ext); return
	_apply_stream(stream, path.get_file().get_basename())
func _open_web_file_picker() -> void:
	_web_cb = JavaScriptBridge.create_callback(_open_web_file_loaded)
	JavaScriptBridge.get_interface("window")._gd_file_cb = _web_cb
	JavaScriptBridge.eval("""
		const inp = document.createElement('input');
		inp.type = 'file'; inp.accept = '.mp3,.ogg,.wav';
		inp.onchange = async (e) => {
			const f = e.target.files[0]; if (!f) return;
			const buf = new Uint8Array(await f.arrayBuffer());
			window._gd_file_cb(f.name, Array.from(buf));
		};
		inp.click();
	""")

func _open_web_file_loaded(args: Array) -> void:
	var file_name := str(args[0])
	var bytes := PackedByteArray(args[1])
	var stream: AudioStream = null
	match file_name.get_extension().to_lower():
		"mp3": stream = AudioStreamMP3.load_from_buffer(bytes)
		"ogg": stream = AudioStreamOggVorbis.load_from_buffer(bytes)
		"wav": stream = AudioStreamWAV.load_from_buffer(bytes)
	_apply_stream(stream, file_name.get_basename())

func _refresh_best_score() -> void:
	var best := GameState.get_best_score(GameState.song_title)
	best_score_label.text = "%s | NO RECORD YET" % GameState.song_title if best.is_empty() else "%s | best: %s (%d, %.1f%%)" % [
		GameState.song_title, best.get("grade", "-"), int(best.get("score", 0)), float(best.get("accuracy", 0.0))
	]

func _set_difficulty(diff: String) -> void:
	GameState.selected_difficulty = diff
	Conductor.play_tune_sfx()
	_refresh_best_score()
	_update_diff_buttons()
func _populate_chart_cards() -> void:
	var seen := {}
	var station_freqs: Array[float] = [93.7]
	var idx := 0
	for dir_path in ["user://charts", "res://charts"]:
		var d := DirAccess.open(dir_path)
		if d == null:
			continue
		for file_name in d.get_files():
			if not file_name.ends_with(".json") or seen.has(file_name):
				continue
			seen[file_name] = true
			var chart := ChartLoader.load_chart(dir_path + "/" + file_name)
			if chart.is_empty():
				continue
			var freq := 89.5 + idx * 4.0
			idx += 1
			station_freqs.append(freq)
			var btn := Button.new()
			btn.text = "%.1f FM - %s (%d BPM)" % [freq, chart.get("title", file_name), int(chart.get("bpm", 120))]
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.custom_minimum_size = Vector2(0, 64)
			btn.add_theme_font_size_override("font_size", 22)
			btn.set_meta("freq", freq)
			btn.add_theme_constant_override("icon_max_width", 22)
			%Cards.add_child(btn)
			btn.pressed.connect(func():
				_select_station(freq, str(chart.get("artist", "type-shit")))
				GameState.selected_chart_path = str(chart.get("source_path", ""))
				GameState.song_stream = null
				GameState.song_title = str(chart.get("title", file_name))
				GameState.song_bpm = float(chart.get("bpm", 120.0))
				preview_player.stop()
				_refresh_best_score()
			)
	var top_bar := get_tree().current_scene.get_node_or_null("%TopBar")
	if top_bar:
		top_bar.dial.stations = station_freqs
		top_bar.dial.queue_redraw()
func _exit_tree() -> void:
	preview_player.stop()
