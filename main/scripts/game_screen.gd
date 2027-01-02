extends Control

const JUDGMENT_POINTS := {
	"marvelous": 300,
	"perfect": 300,
	"great": 200,
	"good": 100,
	"miss": 0,
}

const DIFF_RANK := {"Easy": 0, "Normal": 1, "Hard": 2, "Expert": 3}

const JUDGMENT_COLORS := {
	"marvelous": Color("#ffcc00"),
	"perfect": Color("#1c9fd7"),
	"great": Color("#16bb77"),
	"good": Color("#b8c2d8"),
	"miss": Color("#ee2747"),
}

const JUDGMENT_WEIGHT := {
	"marvelous": 1,
	"perfect": 1,
	"great": 0.6667,
	"good": 0.3333,
	"miss": 0,
}

const SIGNAL_BAR_TEX := [
	preload("res://assets/third_party/kenney/ui-pack/png/red/default/slide_horizontal_color_section.png"),
	preload("res://assets/third_party/kenney/ui-pack/png/yellow/default/slide_horizontal_color_section.png"),
	preload("res://assets/third_party/kenney/ui-pack/png/green/default/slide_horizontal_color_section.png"),
]

signal change_screen(screen_name: String)

@onready var pause_overlay: Control = %PauseOverlay
@onready var score_label: Label = %ScoreLabel
@onready var highway: Control = %Highway
@onready var song_progress: ProgressBar = %SongProgress
@onready var judgment_label: Label = %JudgmentLabel
@onready var signal_bar: ProgressBar = %SignalBar
var signal_strength: float = 100
var chart_end_time: float = -1
var _judgment_tween: Tween
var combo: int = 0
var total_notes_judged: int = 0
var weighted_sum: float = 0
var _resuming: bool = false
var _bar_state: int = -1
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.reset_results()
	highway.note_judged.connect(_on_note_judged)
	highway.hold_tick.connect(func(): GameState.score += 50; Conductor.play_hold_sfx(); _update_hud())
	highway.hold_broken.connect(_on_hold_broken)
	_update_hud()
	Conductor.song_finished.connect(_on_song_finished)
	Conductor.beat.connect(_on_beat)
	
	var notes: Array = []
	var bpm := GameState.song_bpm
	var offset_ms := GameState.audio_offset_ms
	var play_stream: AudioStream = GameState.song_stream
	if GameState.test_chart_path != "" or GameState.song_stream == null:
		var chart_path := GameState.test_chart_path if GameState.test_chart_path != "" else GameState.selected_chart_path
		var chart := ChartLoader.load_chart(chart_path)
		if chart.is_empty():
			return
		var diffs: Array = chart.get("difficulties", [])
		if diffs.is_empty():
			return
		var chosen: Dictionary = _pick_difficulty(diffs, GameState.selected_difficulty)
		notes = chosen.get("notes", [])
		bpm = float(chart.get("bpm", 120))
		offset_ms += float(chart.get("offset_ms", 0))
		if play_stream == null and str(chart.get("audio", "")) != "":
			play_stream = load(str(chart["audio"]))
		%SongTitleLabel.text = str(chart.get("title", GameState.song_title))
	elif GameState.song_stream != null:
		if GameState.song_stream is AudioStreamWAV:
			notes = BeatmapGenerator.generate(
				GameState.song_stream,
				GameState.sensitivity,
				GameState.min_gap_ms,
				bpm
			)
		else:
			Conductor.live_onset.connect(highway.spawn_live_onset)
	
	_update_signal_skin()
	highway.load_notes(notes)
	if not notes.is_empty():
		var last: NoteData = notes[-1]
		chart_end_time = last.time + last.duration + 1.5
	Conductor.play_song(play_stream, bpm, offset_ms)
	
	%StationFreqLabel.text = "FM %.1f" % GameState.selected_freq
	%StationNameLabel.text = GameState.selected_station_name
	
	process_mode = Node.PROCESS_MODE_ALWAYS
	pause_overlay.visible = false
	%BtnResume.pressed.connect(_resume_with_countdown)
	%BtnRetry.pressed.connect(func():
		get_tree().paused = false
		change_screen.emit("game")
	)
	%BtnQuit.pressed.connect(func():
		get_tree().paused = false
		if GameState.return_to_editor:
			GameState.return_to_editor = false
			GameState.test_chart_path = ""
			change_screen.emit("editor")
		else:
			change_screen.emit("tune")
	)

func _process(_delta: float) -> void:
	if Conductor.is_playing and Conductor.player.stream:
		var length := Conductor.player.stream.get_length()
		if length > 0:
			var pos := clampf(Conductor.song_position, 0.0, length)
			song_progress.value = (pos / length) * 100.0
			if signal_strength < 35:
				%StationFreqLabel.modulate.a = 0.7 + randf() * 0.3
			else:
				%StationFreqLabel.modulate.a = 1
			%TimeLabel.text = "%d:%02d / %d:%02d" % [int(pos) / 60, int(pos) % 60, int(length) / 60, int(length) % 60]
	elif Conductor.is_playing and chart_end_time > 0 and Conductor.song_position >= chart_end_time:
		_on_song_finished()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if get_tree().paused:
			_resume_with_countdown()
		else:
			_toggle_pause()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		get_tree().paused = false
		change_screen.emit("game")

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not get_tree().paused and Conductor.is_playing:
		_toggle_pause()

func _toggle_pause() -> void:
	var paused := not get_tree().paused
	get_tree().paused = paused
	pause_overlay.visible = paused
	if Conductor.player:
		Conductor.player.stream_paused = paused
		Conductor.lookahead_player.stream_paused = paused

func _on_song_finished() -> void:
	GameState.last_signal = signal_strength
	if GameState.return_to_editor:
		GameState.return_to_editor = false
		GameState.test_chart_path = ""
		change_screen.emit("editor")
	else:
		change_screen.emit("results")

func _on_note_judged(judgement: String, lane: int, offset_ms: float = 0) -> void:
	GameState.judgments[judgement] += 1
	total_notes_judged += 1
	weighted_sum += JUDGMENT_WEIGHT[judgement]
	var is_hard := GameState.selected_difficulty == "Hard"
	if judgement == "miss":
		combo = 0
		signal_strength = maxf(signal_strength - 10, 0)
		Conductor.play_miss_sfx()
	else:
		combo += 1
		GameState.max_combo = max(GameState.max_combo, combo)
		signal_strength = minf(signal_strength + 2, 100)
		Conductor.play_hit_sfx(lane)
	signal_bar.value = signal_strength
	_update_signal_skin()
	_push_crt_static()
	if judgement == "miss":
		var tw := create_tween()
		tw.tween_property(highway, "modulate", Color(1, 0.75, 0.755, 0.85), 0.04)
		tw.tween_property(highway, "modulate", Color.WHITE, 0.14)
	if signal_strength <= 0:
		GameState.failed = true
		_on_song_finished()
		return
	var multiplier: float = 1.0 + min(combo / 10, 4) * 0.25
	GameState.score += int(JUDGMENT_POINTS[judgement] * multiplier)
	GameState.accuracy = (weighted_sum / total_notes_judged) * 100
	var timing_tag := ""
	if judgement in ["great", "good"] and absf(offset_ms) >= 5:
		timing_tag = "\nEARLY (%dms)" % int(offset_ms) if offset_ms < 0 else "\nLATE (+%dms)" % int(offset_ms)
	judgment_label.text = judgement.to_upper() + timing_tag
	judgment_label.add_theme_color_override("font_color", JUDGMENT_COLORS.get(judgement, Color("#222536")))
	judgment_label.modulate.a = 1.0
	judgment_label.scale = Vector2(1.2, 1.2)
	if _judgment_tween:
		_judgment_tween.kill()
	_judgment_tween = create_tween().set_parallel(true)
	_judgment_tween.tween_property(judgment_label, "scale", Vector2.ONE, 0.12)
	_judgment_tween.tween_property(judgment_label, "modulate:a", 0.0, 0.35).set_delay(0.15)
	_update_hud()

func _pick_difficulty(diffs: Array, wanted: String) -> Dictionary:
	for d in diffs:
		if str(d["name"]) == wanted:
			return d
	var want_rank: int = DIFF_RANK.get(wanted, 1)
	var best: Dictionary = diffs[0]
	var best_gap := 99
	for d in diffs:
		var gap := absi(int(DIFF_RANK.get(str(d["name"]), 1)) - want_rank)
		if gap < best_gap:
			best_gap = gap
			best = d
	return best

func _on_hold_broken(_lane: int) -> void:
	combo = 0
	GameState.judgments["miss"] += 1
	total_notes_judged += 1
	GameState.accuracy = (weighted_sum / total_notes_judged) * 100
	signal_strength = maxf(signal_strength - 6, 0)
	Conductor.play_miss_sfx()
	signal_bar.value = signal_strength
	_update_signal_skin()
	_push_crt_static()
	_update_hud()
	if signal_strength <= 0:
		GameState.failed = true
		_on_song_finished()

func _update_signal_skin() -> void:
	var state := 2
	if signal_strength < 35:
		state = 0
	elif signal_strength < 60:
		state = 1
	if state == _bar_state:
		return
	_bar_state = state
	var sb := StyleBoxTexture.new()
	sb.texture = SIGNAL_BAR_TEX[state]
	sb.texture_margin_left = 7.0
	sb.texture_margin_right = 7.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	signal_bar.add_theme_stylebox_override("fill", sb)

func _update_hud() -> void:
	score_label.text = "SCORE\n%d\n\nCOMBO\n%d\n\nACCURACY\n%.2f%%" % [
		GameState.score,
		combo,
		GameState.accuracy,
	]

func _on_beat(_beat_num: int) -> void:
	if not Conductor.is_playing or Conductor.song_position < 0:
		return
	var tw := create_tween()
	%StationFreqLabel.scale = Vector2(1.06, 1.06)
	tw.tween_property(%StationFreqLabel, "scale", Vector2.ONE, 0.15)

func _resume_with_countdown() -> void:
	if _resuming or not get_tree().paused:
		return
	_resuming = true
	pause_overlay.visible = false
	for n in [3, 2, 1]:
		judgment_label.text = str(n)
		judgment_label.add_theme_color_override("font_color", Color("#d32e1a"))
		judgment_label.modulate.a = 1.0
		Conductor.play_hit_sfx(0)
		await get_tree().create_timer(0.45, true).timeout
	judgment_label.modulate.a = 0.0
	_resuming = false
	_toggle_pause()

func _push_crt_static() -> void:
	var scene := get_tree().current_scene
	if scene and scene.has_method("set_crt_static"):
		scene.set_crt_static(signal_strength)

func _exit_tree() -> void:
	var scene := get_tree().current_scene
	if scene and scene.has_method("set_crt_static"):
		scene.set_crt_static(100.0)
	if Conductor.beat.is_connected(_on_beat):
		Conductor.beat.disconnect(_on_beat)
	if Conductor.song_finished.is_connected(_on_song_finished):
		Conductor.song_finished.disconnect(_on_song_finished)
	if Conductor.live_onset.is_connected(highway.spawn_live_onset):
		Conductor.live_onset.disconnect(highway.spawn_live_onset)
	Conductor.stop_song()
