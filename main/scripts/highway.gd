extends Control

signal note_judged(judgment: String, lane: int, offset_ms: float)
signal hold_tick
signal hold_broken(lane: int)

const HIT_WINDOWS := {
	"marvelous": 0.025,
	"perfect": 0.050,
	"great": 0.090,
	"good": 0.135,
}
const MISS_WINDOW := 0.15

const NOTE_SCENE := preload("res://scenes/gameplay/note.tscn")
const LANE_COUNT := 4

@export var scroll_speed: float = 650
@export var receptor_y: float = 840
@export var spawn_lead_time: float = 2

@onready var notes_container: Control = $NotesContainer

var lane_alpha: Array[float] = [0, 0, 0, 0]
var lane_width: float = 120
var chart_notes: Array = []
var next_node_idx: int = 0
var active_notes: Array = []
var _live_state := {"lane": 0, "dir": 1, "mode": 0, "count": 0}
var _hit_flash: Array[float] = [0, 0, 0, 0]
var _miss_shake: Array[float] = [0, 0, 0, 0]
var _next_hold_tick: Dictionary = {}
var _key_labels: Array[String] = ["D", "F", "J", "K"]
var _bursts: Array = []
const BURST_COLOR := {
	"marvelous": Color("#f559e0"),
	"perfect": Color("#f4ebd9"),
	"great": Color("#14b8a6"),
	"good": Color("#3b82f6"),
}
func _ready() -> void:
	scroll_speed = GameState.scroll_speed
	lane_width = size.x / LANE_COUNT
	for i in range(LANE_COUNT):
		_key_labels[i] = _key_label_for("lane_" + str(i))
	queue_redraw()

func _key_label_for(action: String) -> String:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var code: int = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
			if code >= 32 and code < 127:
				return String.chr(code).to_upper()
			var label := OS.get_keycode_string(code)
			return label if label.length() <= 3 else label.substr(0, 3)
	return "?"

func load_notes(notes: Array) -> void:
	clear_notes()
	chart_notes = notes
	next_node_idx = 0

func clear_notes() -> void:
	for n in active_notes:
		if is_instance_valid(n):
			n.queue_free()
	active_notes.clear()
	_live_state = {"lane": 0, "dir": 1, "mode": 0, "count": 0}

func _judge_time() -> float:
	return Conductor.song_position

func _draw_time() -> float:
	return Conductor.song_position

func _process(delta: float) -> void:
	if not Conductor.is_playing:
		return
	
	var song_time := _draw_time()
	
	while next_node_idx < chart_notes.size():
		var data: NoteData = chart_notes[next_node_idx]
		if data.time - song_time > spawn_lead_time:
			break
		_spawn_note(data)
		next_node_idx += 1
		
	for i in range(active_notes.size() - 1, -1, -1):
		var note = active_notes[i]
		if not is_instance_valid(note):
			active_notes.remove_at(i)
			continue
		note.update_position(song_time, receptor_y, scroll_speed)
		if not note.hit and not note.missed and (_judge_time() - note.target_time) > MISS_WINDOW:
			note.missed = true
			_miss_shake[note.lane] = 1.0
			note_judged.emit("miss", note.lane, 0.0)
		if note.hit and not note.missed and note.duration > 0 and _next_hold_tick.has(note):
			if song_time >= _next_hold_tick[note] and song_time < note.target_time + note.duration:
				hold_tick.emit()
				_next_hold_tick[note] += Conductor.sec_per_beat * 0.5
		if note.hit and not note.missed and note.duration > 0 and song_time > note.target_time + note.duration + MISS_WINDOW:
			_next_hold_tick.erase(note)
			note.missed = true
			note.set_broken()
			_miss_shake[note.lane] = 1
			hold_broken.emit(note.lane)
			continue
		if song_time - (note.target_time + note.duration) > 0.35:
			active_notes.remove_at(i)
			note.queue_free()
	
	for i in range(LANE_COUNT):
		if Input.is_action_pressed("lane_" + str(i)):
			lane_alpha[i] = .28
		else:
			lane_alpha[i] = maxf(lane_alpha[i] - delta * 2.5, 0)
		_hit_flash[i] = maxf(_hit_flash[i] - delta * 6.0, 0.0)
		_miss_shake[i] = maxf(_miss_shake[i] - delta * 5.0, 0.0)
	
	for i in range(_bursts.size() - 1, -1, -1):
		_bursts[i]["age"] += delta
		if _bursts[i]["age"] >= 0.22:
			_bursts.remove_at(i)
	
	queue_redraw()

func _spawn_note(data: NoteData) -> void:
	var note = NOTE_SCENE.instantiate()
	notes_container.add_child(note)
	note.setup(data.time, data.lane, data.duration, lane_width, scroll_speed)
	active_notes.append(note)

func spawn_live_onset(target_time: float, is_heavy: bool) -> void:
	var generated: Array = []
	BeatmapGenerator._append_musical_notes(generated, target_time, is_heavy, _live_state)
	for n: NoteData in generated:
		_spawn_note(n)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.06, 0.08, 0.92))
	if Conductor._spectrum and Conductor.is_playing:
		var bar_count := 12
		var bar_w := size.x / float(bar_count)
		for b in range(bar_count):
			var f_low := 40 + b * 320
			var f_high := f_low + 320
			var mag := clampf(Conductor._spectrum.get_magnitude_for_frequency_range(f_low, f_high).length() * 6, 0, 1)
			var bar_h := mag * 90
			var bar_rect := Rect2(b * bar_w + 4, size.y - bar_h, bar_w - 8, bar_h)
			draw_rect(bar_rect, Color(0.96, 0.62, 0.04, 0.25))
	for i in range(1, LANE_COUNT):
		var x := i * lane_width
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color(1, 1, 1, 0.12), 2)
	
	draw_line(Vector2(0, receptor_y), Vector2(size.x, receptor_y), Color(1, 1, 1, 0.75), 3)
	if Conductor.is_playing and Conductor.sec_per_beat > 0:
		var song_time := _draw_time()
		var first_beat := int(floor(song_time / Conductor.sec_per_beat))
		for b in range(first_beat, first_beat + 12):
			var beat_time := b * Conductor.sec_per_beat
			var by := receptor_y - ((beat_time - song_time) * scroll_speed)
			if by >= 0 and by <= size.y:
				var col := Color(1, 1, 1, 0.22) if b % 4 == 0 else Color(1, 1, 1, 0.07)
				draw_line(Vector2(0, by), Vector2(size.x, by), col, 2 if b % 4 == 0 else 1)
	
	var font := ThemeDB.fallback_font
	for i in range(LANE_COUNT):
		var pressed := Input.is_action_pressed("lane_" + str(i))
		var y_off := 4 if pressed else 0
		var x_shake := sin(_miss_shake[i] * PI * 6.0) * 6.0 * _miss_shake[i] if _miss_shake[i] > 0.0 else 0.0
		var pad_rect := Rect2(i * lane_width + 10 + x_shake, receptor_y + 18 + y_off, lane_width - 20, 56)
		var pad_col := Color(0.96, 0.62, 0.04, 0.9) if pressed else Color(0.14, 0.14, 0.18, 0.95)
		draw_rect(pad_rect, pad_col)
		draw_rect(pad_rect, Color(1, 1, 1, 0.35), false, 2)
		draw_string(font, pad_rect.position + Vector2(pad_rect.size.x * 0.5 - 9, 36), _key_labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
		if _hit_flash[i] > 0.0:
			var flash_rect := Rect2(i * lane_width + 6, receptor_y - 14, lane_width - 12, 28)
			draw_rect(flash_rect, Color(1.0, 0.9, 0.5, _hit_flash[i] * 0.65))
		if _miss_shake[i] > 0.0:
			var miss_rect := Rect2(i * lane_width, 0, lane_width, size.y)
			draw_rect(miss_rect, Color(1.0, 0.15, 0.15, _miss_shake[i] * 0.25))
	
	for i in range(LANE_COUNT):
		if lane_alpha[i] > 0:
			var rect := Rect2(i * lane_width, 0, lane_width, size.y)
			draw_rect(rect, Color(1, .35, .35, lane_alpha[i]))
	
	for b in _bursts:
		var t: float = b["age"] / 0.22
		var cx: float = float(b["lane"]) * lane_width + lane_width * 0.5
		var col: Color = b["color"]
		col.a = 1 - t
		draw_arc(Vector2(cx, receptor_y), 14 + t * 334, 0, TAU, 24, col, 3 * (1 - t))
	
	if Conductor.is_playing and _judge_time() < 0.0:
		draw_string(font, Vector2(0, receptor_y * 0.45), "TUNING...", HORIZONTAL_ALIGNMENT_CENTER, size.x, 32, Color(0.96, 0.62, 0.04, 0.9))
	
	if Conductor.is_playing and Conductor.song_position < 0:
		var secs_left := int(ceil(-Conductor.song_position))
		draw_string(font, Vector2(size.x * 0.5 - 12, receptor_y * 0.42), str(secs_left), HORIZONTAL_ALIGNMENT_LEFT, -1, 48, Color("#f59e0b"))
		draw_string(font, Vector2(size.x * 0.5 - 88, receptor_y * 0.50), "KEYS: D F J K", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("#f4ebd9"))
func _unhandled_input(event: InputEvent) -> void:
	if not Conductor.is_playing:
		return
	for lane in range(LANE_COUNT):
		if event.is_action_pressed("lane_" + str(lane)):
			_try_hit_lane(lane)
		elif event.is_action_released("lane_" + str(lane)):
			_try_release_lane(lane)

func _try_hit_lane(lane: int) -> void:
	var song_time := _judge_time()
	var best_note = null
	var best_diff := INF
	
	for note in active_notes:
		if not is_instance_valid(note) or note.hit or note.missed:
			continue
		if note.lane != lane:
			continue
		var diff := absf(note.target_time - song_time)
		if diff <= HIT_WINDOWS["good"] and diff < best_diff:
			best_diff = diff
			best_note = note
	
	if best_note == null:
		return
	var signed_ms: float = (song_time - best_note.target_time) * 1000.0
	best_note.hit = true
	var judgment := "good"
	if best_diff <= HIT_WINDOWS["marvelous"]:
		judgment = "marvelous"
	elif best_diff <= HIT_WINDOWS["perfect"]:
		judgment = "perfect"
	elif best_diff <= HIT_WINDOWS["great"]:
		judgment = "great"
	
	_hit_flash[lane] = 1.0
	_bursts.append({ "lane": lane, "age": 0.0, "color": BURST_COLOR.get(judgment, Color.WHITE) })
	note_judged.emit(judgment, lane, signed_ms)
	if best_note.duration <= 0.0:
		active_notes.erase(best_note)
		best_note.queue_free()
	else:
		_next_hold_tick[best_note] = Conductor.song_position + (Conductor.sec_per_beat * 0.5)

func _try_release_lane(lane: int) -> void:
	var song_time := _judge_time()
	for i in range(active_notes.size() - 1, -1, -1):
		var note = active_notes[i]
		if not is_instance_valid(note) or note.lane != lane:
			continue
		if note.hit and not note.missed and note.duration > 0.0:
			_next_hold_tick.erase(note)
			if song_time < note.target_time + note.duration - MISS_WINDOW:
				note.missed = true
				note.set_broken()
				_miss_shake[lane] = 1.0
				hold_broken.emit(lane)
			else:
				_hit_flash[lane] = 1.0
				note_judged.emit("marvelous", lane, 0.0)
				active_notes.remove_at(i)
				note.queue_free()
			return
			continue
