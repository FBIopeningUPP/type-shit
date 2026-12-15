extends Control

const JUDGMENT_POINTS := {
	"marvelous": 300,
	"perfect": 300,
	"great": 200,
	"good": 100,
	"miss": 0,
}

const JUDGMENT_WEIGHT := {
	"marvelous": 1,
	"perfect": 1,
	"great": 0.6667,
	"good": 0.3333,
	"miss": 0,
}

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

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.reset_results()
	highway.note_judged.connect(_on_note_judged)
	_update_hud()
	Conductor.song_finished.connect(_on_song_finished)
	
	var notes: Array = []
	var bpm := GameState.song_bpm
	var offset_ms := GameState.audio_offset_ms
	if GameState.song_stream != null:
		if GameState.song_stream is AudioStreamWAV:
			notes = BeatmapGenerator.generate(
				GameState.song_stream,
				GameState.sensitivity,
				GameState.min_gap_ms,
				bpm
			)
		else:
			Conductor.live_onset.connect(highway.spawn_live_onset)
	else:
		var chart := ChartLoader.load_chart("res://charts/demo_track.json")
		if chart.is_empty():
			return
		var diffs: Array = chart.get("difficulties", [])
		if diffs.is_empty():
			return
		var chosen: Dictionary = diffs[0]
		for d in diffs:
			if d["name"] == GameState.selected_difficulty:
				chosen = d
				break
		notes = chosen.get("notes", [])
		bpm = float(chart.get("bpm", 120))
		offset_ms += float(chart.get("offset_ms", 0))
	
	highway.load_notes(notes)
	if not notes.is_empty():
		var last: NoteData = notes[-1]
		chart_end_time = last.time + last.duration + 1.5
	
	highway.load_notes(notes)
	if not notes.is_empty():
		var last: Dictionary = notes[-1]
		chart_end_time = float(last["time"]) + float(last.get("duration", 0)) + 1.5
	Conductor.play_song(GameState.song_stream, bpm, offset_ms)
	
	%StationFreqLabel.text = "FM %.1f" % GameState.selected_freq
	%StationNameLabel.text = GameState.selected_station_name
	%SongTitleLabel.text = GameState.song_title
	
	process_mode = Node.PROCESS_MODE_ALWAYS
	pause_overlay.visible = false
	%BtnResume.pressed.connect(_toggle_pause)
	%BtnRetry.pressed.connect(func():
		get_tree().paused = false
		change_screen.emit("game")
	)
	%BtnQuit.pressed.connect(func():
		get_tree().paused = false
		change_screen.emit("tune")	
	)

func _process(_delta: float) -> void:
	if Conductor.is_playing and GameState.song_stream:
		var length := GameState.song_stream.get_length()
		if length > 0:
			var pos := clampf(Conductor.song_position, 0.0, length)
			song_progress.value = (pos / length) * 100.0
			%TimeLabel.text = "%d:%02d / %d:%02d" % [int(pos) / 60, int(pos) % 60, int(length) / 60, int(length) % 60]
	elif Conductor.is_playing and chart_end_time > 0 and Conductor.song_position >= chart_end_time:
		_on_song_finished()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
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
	change_screen.emit("results")

func _on_note_judged(judgement: String, _lane: int, offset_ms: float = 0) -> void:
	GameState.judgments[judgement] += 1
	total_notes_judged += 1
	weighted_sum += JUDGMENT_WEIGHT[judgement]
	if judgement == "miss":
		combo = 0
		signal_strength = maxf(signal_strength - 12, 0)
	else:
		combo += 1
		GameState.max_combo = max(GameState.max_combo, combo)
		signal_strength = minf(signal_strength + 3, 100)
		Conductor.play_hit_sfx()
	signal_bar.value = signal_strength
	if signal_strength <= 0:
		_on_song_finished()
	var multiplier: float = 1.0 + min(combo / 10, 4) * 0.25
	GameState.score += int(JUDGMENT_POINTS[judgement] * multiplier)
	GameState.accuracy = (weighted_sum / total_notes_judged) * 100
	var timing_tag := ""
	if judgement != "miss" and absf(offset_ms) >= 5:
		timing_tag = "\nFAST (%dms)" % int(offset_ms) if offset_ms < 0 else "\nSLOW (+%dms)" % int(offset_ms)
	judgment_label.text = judgement.to_upper() + timing_tag
	judgment_label.modulate.a = 1.0
	judgment_label.scale = Vector2(1.2, 1.2)
	if _judgment_tween:
		_judgment_tween.kill()
	_judgment_tween = create_tween().set_parallel(true)
	_judgment_tween.tween_property(judgment_label, "scale", Vector2.ONE, 0.12)
	_judgment_tween.tween_property(judgment_label, "modulate:a", 0.0, 0.35).set_delay(0.15)
	_update_hud()

func _update_hud() -> void:
	score_label.text = "SCORE: %d\nCOMBO: %d\nACC: %.2f%%" % [
		GameState.score,
		combo,
		GameState.accuracy,
	]

func _exit_tree() -> void:
	Conductor.stop_song()
