extends Control

const LABEL_FONT := preload("res://assets/fonts/EBGaramond-Bold.ttf")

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
var _bursts: Array = []
const KEYCAP_TEX := [
	preload("res://assets/sprites/notes/note_0.png"),
	preload("res://assets/sprites/notes/note_1.png"),
	preload("res://assets/sprites/notes/note_2.png"),
	preload("res://assets/sprites/notes/note_3.png"),
]
const KEY_PROMPT_TEX := {
	"DFJK": [
		preload("res://assets/third_party/kenney/input-prompts/keyboard-and-mouse/double/keyboard_d_outline.png"),
		preload("res://assets/third_party/kenney/input-prompts/keyboard-and-mouse/double/keyboard_f_outline.png"),
		preload("res://assets/third_party/kenney/input-prompts/keyboard-and-mouse/double/keyboard_j_outline.png"),
		preload("res://assets/third_party/kenney/input-prompts/keyboard-and-mouse/double/keyboard_k_outline.png"),
	],
	"AS;'": [
		preload("res://assets/third_party/kenney/input-prompts/keyboard-and-mouse/double/keyboard_a_outline.png"),
		preload("res://assets/third_party/kenney/input-prompts/keyboard-and-mouse/double/keyboard_s_outline.png"),
		preload("res://assets/third_party/kenney/input-prompts/keyboard-and-mouse/double/keyboard_semicolon_outline.png"),
		preload("res://assets/third_party/kenney/input-prompts/keyboard-and-mouse/double/keyboard_apostrophe_outline.png"),
	],
	"ZX,.": [
		preload("res://assets/third_party/kenney/input-prompts/keyboard-and-mouse/double/keyboard_z_outline.png"),
		preload("res://assets/third_party/kenney/input-prompts/keyboard-and-mouse/double/keyboard_x_outline.png"),
		preload("res://assets/third_party/kenney/input-prompts/keyboard-and-mouse/double/keyboard_comma_outline.png"),
		preload("res://assets/third_party/kenney/input-prompts/keyboard-and-mouse/double/keyboard_period_outline.png"),
	],
}
const LANE_COLORS := [
	Color("#285d92"),
	Color("#d32e1a"),
	Color("#f1be22"),
	Color("#42995b"),
]
const INK := Color(0.10196078, 0.09411765, 0.08627451, 1)
const BURST_COLOR := {
	"marvelous": Color("#d32e1a"),
	"perfect": Color("#f1be22"),
	"great": Color("#42995b"),
	"good": Color("#285d92"),
}
func _ready() -> void:
	scroll_speed = GameState.scroll_speed
	lane_width = size.x / LANE_COUNT
	queue_redraw()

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
	draw_rect(Rect2(Vector2.ZERO, size), Color("#f4f5fa"))
	if Conductor._spectrum and Conductor.is_playing:
		var bar_count := 12
		var bar_w := size.x / float(bar_count)
		for b in range(bar_count):
			var f_low := 40 + b * 320
			var f_high := f_low + 320
			var mag := clampf(Conductor._spectrum.get_magnitude_for_frequency_range(f_low, f_high).length() * 6, 0, 1)
			var bar_h := mag * 90
			var bar_rect := Rect2(b * bar_w + 4, size.y - bar_h, bar_w - 8, bar_h)
			draw_rect(bar_rect, Color(0.11, 0.62, 0.84, 0.25))
	for i in range(1, LANE_COUNT):
		var x := i * lane_width
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color(0.596, 0.604, 0.686, 0.45), 2)
	
	draw_line(Vector2(0, receptor_y), Vector2(size.x, receptor_y), Color("#222536"), 3.5)
	if Conductor.is_playing and Conductor.sec_per_beat > 0:
		var song_time := _draw_time()
		var first_beat := int(floor(song_time / Conductor.sec_per_beat))
		for b in range(first_beat, first_beat + 12):
			var beat_time := b * Conductor.sec_per_beat
			var by := receptor_y - ((beat_time - song_time) * scroll_speed)
			if by >= 0 and by <= size.y:
				var col := Color(0.133, 0.145, 0.212, 0.22) if b % 4 == 0 else Color(0.133, 0.145, 0.212, 0.08)
				draw_line(Vector2(0, by), Vector2(size.x, by), col, 2 if b % 4 == 0 else 1)
	
	var font := LABEL_FONT
	for i in range(LANE_COUNT):
		var pressed := Input.is_action_pressed("lane_" + str(i))
		var y_off := 4 if pressed else 0
		var x_shake := sin(_miss_shake[i] * PI * 6.0) * 6.0 * _miss_shake[i] if _miss_shake[i] > 0.0 else 0.0
		var pad_w := lane_width - 22.0
		var pad_h := pad_w
		var pad_rect := Rect2(i * lane_width + (lane_width - pad_w) * 0.5 + x_shake, receptor_y + 10.0 + y_off, pad_w, pad_h)
		var pad_tint := Color(1, 1, 1, 1) if pressed else Color(1, 1, 1, 0.85)
		draw_texture_rect(KEYCAP_TEX[i % KEYCAP_TEX.size()], pad_rect, false, pad_tint)
		if _hit_flash[i] > 0.0:
			var flash_rect := Rect2(i * lane_width + 10, receptor_y - 16, lane_width - 20, 32)
			draw_rect(flash_rect, Color(1.0, 0.82, 0.35, _hit_flash[i] * 0.55))
		if _miss_shake[i] > 0.0:
			var miss_rect := Rect2(i * lane_width, 0, lane_width, size.y)
			draw_rect(miss_rect, Color(0.91, 0.35, 0.31, _miss_shake[i] * 0.18))
	
	for i in range(LANE_COUNT):
		if lane_alpha[i] > 0:
			var lc: Color = LANE_COLORS[i]
			lc.a = lane_alpha[i] * 0.45
			var rect := Rect2(i * lane_width, 0, lane_width, size.y)
			draw_rect(rect, lc)
	
	for b in _bursts:
		var t: float = b["age"] / 0.22
		var cx: float = float(b["lane"]) * lane_width + lane_width * 0.5
		var col: Color = b["color"]
		col.a = 1 - t
		draw_arc(Vector2(cx, receptor_y), 14 + t * 44, 0, TAU, 24, col, 4 * (1 - t))
	
	var prompt_keys: Array = KEY_PROMPT_TEX.get(GameState.keybind_preset, KEY_PROMPT_TEX["DFJK"])
	if Conductor.is_playing and _judge_time() < 0.0:
		var key := 50.0
		var gap := 12.0
		var x0 := (size.x - (key * prompt_keys.size() + gap * (prompt_keys.size() - 1))) * 0.5
		for i in range(prompt_keys.size()):
			draw_texture_rect(prompt_keys[i], Rect2(x0 + i * (key + gap), receptor_y * 0.26, key, key), false, INK)
	
	if Conductor.is_playing and Conductor.song_position < 0:
		var secs_left := int(ceil(-Conductor.song_position))
		draw_string(font, Vector2(0, receptor_y * 0.42), str(secs_left), HORIZONTAL_ALIGNMENT_CENTER, size.x, 56, Color("#d32e1a"))
	draw_rect(Rect2(Vector2.ZERO, size), Color("#989aaf"), false, 4.0)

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
