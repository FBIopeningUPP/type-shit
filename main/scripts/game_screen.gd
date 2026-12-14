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

@onready var score_label: Label = $ScoreLabel
@onready var highway: Control = $Highway
@onready var song_progress: ProgressBar = $SongProgress
@onready var judgment_label: Label = $JudgmentLabel
var _judgment_tween: Tween
var combo: int = 0
var total_notes_judged: int = 0
var weighted_sum: float = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.reset_results()
	if chart.is_empty():
		return
	highway.load_notes(chart.get("notes", []))
	highway.note_judged.connect(_on_note_judged)
	_update_hud()
	Conductor.play_song(GameState.song_stream, bpm, offset_ms)
	Conductor.song_finished.connect(_on_song_finished)
	
	var notes: Array = []
	var bpm := GameState.song_bpm
	var offset_ms := GameState.audio_offset_ms
	if GameState.song_stream != null:
		notes = BeatmapGenerator.generate(
			GameState.song_stream,
			GameState.senstivity,
			GameState.min_gap_ms,
			bpm
		)
	else:
		var chart := ChartLoader.laod_chart("res://charts/demo_track.json")
		if chart.is_empty():
			return
		notes = chart.get("notes", [])
		bpm = float(chart.get("bpm", 120))
		offset_ms += float(chart.get("offset_ms", 0))
	highway.load_notes(notes)		

func _process(_delta: float) -> void:
	if Conductor.is_playing and GameState.song_stream:
		var length := GameState.song_stream.get_length()
		if length > 0:
			song_progress.value = (Conductor.song_position / length) * 100

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		var paused := not get_tree().paused
		get_tree().paused = paused
		if Conductor.player:
			Conductor.player.stream_paused = paused

func _on_song_finished() -> void:
	change_screen.emit("results")

func _on_note_judged(judgement: String, _lane: int) -> void:
	GameState.judgements[judgement] += 1
	total_notes_judged += 1
	weighted_sum += JUDGMENT_WEIGHT[judgement]
	if judgement == "miss":
		combo = 0
	else:
		combo += 1
		GameState.max_combo = max(GameState.max_combo, combo)
	var multiplier: float = 1.0 + min(combo / 10, 4) * 0.25
	GameState.score += int(JUDGMENT_POINTS[judgement] * multiplier)
	GameState.accuracy = (weighted_sum / total_notes_judged) * 100
	
	judgment_label.text = judgement.to_upper()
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
