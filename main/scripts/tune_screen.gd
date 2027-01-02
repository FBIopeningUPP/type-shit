extends Control

const PLAY_ICON := preload("res://assets/third_party/kenney/ui-pack/png/extra/default/icon_play_dark.png")
const INK := Color("#1a1816")
const DIFF_COLORS := {
	"Easy": Color("#8fd1a8"),
	"Normal": Color("#f7dc6f"),
	"Hard": Color("#f28b82")
}

signal change_screen(screen_name: String)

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
		if OS.has_feature("web"):
			_open_web_file_picker()
		else:
			file_dialog.popup_centered(Vector2i(800, 500))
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
	
	file_dialog.file_selected.connect(_on_audio_file_selected)
	
	%BtnDiffEasy.pressed.connect(func(): _set_difficulty("Easy"))
	%BtnDiffNormal.pressed.connect(func(): _set_difficulty("Normal"))
	%BtnDiffHard.pressed.connect(func(): _set_difficulty("Hard"))
	_update_diff_buttons()
	_populate_chart_cards()
	_select_first_station()
	
func _select_first_station() -> void:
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

func _update_station_icons() -> void:
	for c in %Cards.get_children():
		if c is Button:
			c.icon = PLAY_ICON if is_equal_approx(float(c.get_meta("freq", -1.0)), GameState.selected_freq) else null
	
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
	_update_diff_buttons()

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

func _update_diff_buttons() -> void:
	var map := {"Easy": %BtnDiffEasy, "Normal": %BtnDiffNormal, "Hard": %BtnDiffHard}
	for d in map.keys():
		var btn: Button = map[d]
		var selected: bool = d == GameState.selected_difficulty
		var col: Color = DIFF_COLORS[d] if selected else Color("#fbf8ef")
		btn.add_theme_stylebox_override("normal", _sticker_box(col, 4 if selected else 2, 0 if not selected else 4))
		btn.add_theme_stylebox_override("hover", _sticker_box(DIFF_COLORS[d].lightened(0.18), 3, 4))
		btn.add_theme_stylebox_override("pressed", _sticker_box(DIFF_COLORS[d], 3, 0))
		btn.add_theme_color_override("font_color", INK)
		btn.add_theme_color_override("font_hover_color", INK)
		btn.add_theme_color_override("font_pressed_color", INK)

func _sticker_box(fill: Color, border_w: int = 3, shadow_px: int = 3) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = INK
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 18
	sb.content_margin_top = 10
	sb.content_margin_right = 10
	sb.content_margin_bottom = 10
	sb.shadow_color = INK
	sb.shadow_size = 0
	sb.shadow_offset = Vector2(shadow_px, shadow_px)
	return sb

func _skin_button(btn: Button, raised: Texture2D, flat: Texture2D) -> void:
	for state in ["normal", "hover"]:
		btn.add_theme_stylebox_override(state, _texture_stylebox(raised, 16.0, 8.0, 14.0, 14.0))
	btn.add_theme_stylebox_override("pressed", _texture_stylebox(flat, 16.0, 12.0, 10.0, 10.0))

func _texture_stylebox(tex: Texture2D, ml: float, mt: float, mb: float, tmb: float = 10.0) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 10.0
	sb.texture_margin_top = 10.0
	sb.texture_margin_right = 10.0
	sb.texture_margin_bottom = tmb
	sb.content_margin_left = ml
	sb.content_margin_top = mt
	sb.content_margin_right = ml
	sb.content_margin_bottom = mb
	return sb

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

func _populate_chart_cards() -> void:
	var seen := {}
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
			var freq := 89.5 + idx * 4
			idx += 1
			var btn := Button.new()
			btn.text = "%.1f FM - %s (%d BPM)" % [freq, chart.get("title", file_name), int(chart.get("bpm", 120))]
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.custom_minimum_size = Vector2(0, 56)
			btn.add_theme_font_size_override("font_size", 21)
			btn.set_meta("freq", freq)
			btn.add_theme_constant_override("icon_max_width", 20)
			%Cards.add_child(btn)
			var card_tints := [Color("#d9edf7"), Color("#fce8d5"), Color("#e2f0d9"), Color("#f7e4f0")]
			var tint: Color = card_tints[idx % card_tints.size()]
			btn.add_theme_stylebox_override("normal", _sticker_box(tint, 3, 3))
			btn.add_theme_stylebox_override("hover", _sticker_box(tint.lightened(0.08), 3, 5))
			btn.add_theme_stylebox_override("pressed", _sticker_box(Color("#f7dc6f"), 3, 0))
			btn.add_theme_color_override("font_color", INK)
			btn.add_theme_color_override("font_hover_color", INK)
			btn.add_theme_color_override("font_pressed_color", INK)
			btn.pivot_offset = Vector2(180, 28)
			var base_rot := deg_to_rad(randf_range(-0.9, 0.9))
			btn.rotation = base_rot
			btn.mouse_entered.connect(func():
				create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(btn, "rotation", 0, 0.14)
			)
			btn.mouse_exited.connect(func():
				create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(btn, "rotation", base_rot, 0.14)
			)
			btn.pressed.connect(func():
				_select_station(freq, str(chart.get("artist", "type-shit")))
				GameState.selected_chart_path = str(chart.get("source_path", ""))
				GameState.song_stream = null
				GameState.song_title = str(chart.get("title", file_name))
				GameState.song_bpm = float(chart.get("bpm", 120))
				preview_player.stop()
				_refresh_best_score()
			)
			var station_freqs: Array[float] = [93.7]
			for c in %Cards.get_children():
				if c is Button and c != card_upload:
					station_freqs.append(float(c.get_meta("freq", 89.5)))
			var top_bar := get_tree().current_scene.get_node_or_null("%TopBar")
			if top_bar:
				top_bar.dial.stations = station_freqs
				top_bar.dial.queue_redraw()

func _exit_tree() -> void:
	preview_player.stop()
