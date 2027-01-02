extends Control

const LABEL_FONT := preload("res://assets/third_party/kenney/ui-pack/font/Kenney Future.ttf")

signal note_judged(judgement: String, lane: int, offset_ms: float)
signal hold_tick
signal hold_broken(lane: int)

const HIT_WINDOWS := {"marvelous": 0.025, "perfect": 0.050, "great": 0.090, "good": 0.135}
const MISS_WINDOW := 0.15
const NOTE_SCENE := preload("res://scenes/gameplay/note.tscn")
const LANE_COUNT := 4
const KEYCAP_TEX := [
	preload("res://assets/third_party/kenney/ui-pack/png/blue/double/button_square_depth_flat.png"),
	preload("res://assets/third_party/kenney/ui-pack/png/red/double/button_square_depth_flat.png"),
	preload("res://assets/third_party/kenney/ui-pack/png/yellow/double/button_square_depth_flat.png"),
	preload("res://assets/third_party/kenney/ui-pack/png/green/double/button_square_depth_flat.png"),
]
const KEYCAP_FLAT_TEX := [
	preload("res://assets/third_party/kenney/ui-pack/png/blue/double/button_square_flat.png"),
	preload("res://assets/third_party/kenney/ui-pack/png/red/double/button_square_flat.png"),
	preload("res://assets/third_party/kenney/ui-pack/png/yellow/double/button_square_flat.png"),
	preload("res://assets/third_party/kenney/ui-pack/png/green/double/button_square_flat.png"),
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
const LANE_COLORS := [Color("#1c9fd7"), Color("#ee2747"), Color("#ffcc00"), Color("#16bb77")]
const INK := Color(0.93, 0.95, 0.98, 1)
const BURST_COLOR := {"marvelous": Color("#ffcc00"), "perfect": Color("#1c9fd7"), "great": Color("#16bb77"), "good": Color("#9aa3ba")}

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
	_next_hold_tick.clear()
	_live_state = {"lane": 0, "dir": 1, "mode": 0, "count": 0}

func _process(delta: float) -> void:
	if not Conductor.is_playing:
		return
	var song_time := Conductor.song_position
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
		if not note.hit and not note.missed and song_time - note.target_time > MISS_WINDOW:
			note.missed = true
			_miss_shake[note.lane] = 1
			note_judged.emit("miss", note.lane, 0)
		elif note.hit and not note.missed and note.duration > 0:
			if _next_hold_tick.has(note) and song_time >= _next_hold_tick[note] and song_time < note.target_time + note.duration:
				hold_tick.emit()
				_next_hold_tick[note] += Conductor.sec_per_beat * 0.5
			if song_time > note.target_time + note.duration + MISS_WINDOW:
				_break_hold(note, note.lane)
				continue
		if song_time - (note.target_time + note.duration) > 0.35:
			active_notes.remove_at(i)
			note.queue_free()
	for i in range(LANE_COUNT):
		lane_alpha[i] = 0.28 if Input.is_action_pressed("lane_" + str(i)) else maxf(lane_alpha[i] - delta * 2.5, 0)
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
	draw_rect(Rect2(Vector2.ZERO, size), Color("#181b25"))
	_draw_spectreum()
	_draw_grid()
	_draw_receptors()
	for b in _bursts:
		var t: float = b["age"] / 0.22
		var cx: float = float(b["lane"]) * lane_width + lane_width * 0.5
		var col: Color = b["color"]
		col.a = 1 - t
		draw_arc(Vector2(cx, receptor_y),14 + t * 44, 0, TAU, 24, col, 4 * (1 - t))
	if Conductor.is_playing and Conductor.song_position < 0:
		var prompt_keys: Array = KEY_PROMPT_TEX.get(GameState.keybind_preset, KEY_PROMPT_TEX["DFJK"])
		var key := 50
		var gap := 12
		var x0 := (size.x - (key * prompt_keys.size() + gap * (prompt_keys.size() - 1))) * 0.5
		for i in range(prompt_keys.size()):
			draw_texture_rect(prompt_keys[i], Rect2(x0 + i * (key + gap), receptor_y * 0.26, key, key), false, INK)
		draw_string(LABEL_FONT, Vector2(0, receptor_y * 0.42), str(int(ceil(-Conductor.song_position))), HORIZONTAL_ALIGNMENT_CENTER, size.x, 56, Color("#ffcc00"))
	draw_rect(Rect2(Vector2.ZERO, size), Color("#3c4358"), false, 4)

func _draw_spectreum() -> void:
	if not (Conductor._spectrum and Conductor.is_playing):
		return 
	var bar_w := size.x / 12
	for b in range(12):
		var mag := clampf(Conductor._spectrum.get_magnitude_for_frequency_range(40 + b * 320, 360 + b * 320).length() * 6, 0, 1)
		var bar_h := mag * 90
		draw_rect(Rect2(b * bar_w + 4, size.y - bar_h, bar_w - 8, bar_h), Color(0.11, 0.62, 0.85, 0.22))

func _draw_grid() -> void:
	for i in range(1, LANE_COUNT):
		draw_line(Vector2(i * lane_width, 0), Vector2(i * lane_width, size.y), Color(1, 1, 1, 0.09), 2)
	draw_line(Vector2(0, receptor_y), Vector2(size.x, receptor_y), Color("#f0f3fa"), 3.5)
	if Conductor.is_playing and Conductor.sec_per_beat > 0:
		var t := Conductor.song_position
		var first := int(floor(t / Conductor.sec_per_beat))
		for b in range(first, first + 12):
			var by := receptor_y - ((b * Conductor.sec_per_beat - t) * scroll_speed)
			if by >= 0 and by <= size.y:
				draw_line(Vector2(0, by), Vector2(size.x, by), Color(1, 1, 1, 0.16 if b % 4 == 0 else 0.05), 2 if b % 4 == 0 else 1)

func _draw_receptors() -> void:
	for i in range(LANE_COUNT):
		var pressed := Input.is_action_pressed("lane_" + str(i))
		var x_shake := sin(_miss_shake[i] * PI * 6.0) * 6.0 * _miss_shake[i] if _miss_shake[i] > 0.0 else 0.0
		var pad_w := lane_width - 22.0
		var pad_rect := Rect2(i * lane_width + (lane_width - pad_w) * 0.5 + x_shake, receptor_y + 12.0 + (4 if pressed else 0), pad_w, pad_w)
		draw_texture_rect(KEYCAP_FLAT_TEX[i] if pressed else KEYCAP_TEX[i], pad_rect, false, Color(1, 1, 1, 1 if pressed else 0.9))
		if _hit_flash[i] > 0.0:
			draw_rect(Rect2(i * lane_width + 10, receptor_y - 16, lane_width - 20, 32), Color(1.0, 0.85, 0.35, _hit_flash[i] * 0.6))
		if _miss_shake[i] > 0.0:
			draw_rect(Rect2(i * lane_width, 0, lane_width, size.y), Color(0.93, 0.15, 0.28, _miss_shake[i] * 0.22))
		if lane_alpha[i] > 0:
			var lc: Color = LANE_COLORS[i]
			lc.a = lane_alpha[i] * 0.35
			draw_rect(Rect2(i * lane_width, 0, lane_width, size.y), lc)
			
func _unhandled_input(event: InputEvent) -> void:
	if not Conductor.is_playing:
		return
	for lane in range(LANE_COUNT):
		if event.is_action_pressed("lane_" + str(lane)):
			_try_hit_lane(lane)
		elif event.is_action_released("lane_" + str(lane)):
			_try_release_lane(lane)

func _try_hit_lane(lane: int) -> void:
	var t := Conductor.song_position
	var best = null
	var best_diff := INF
	for note in active_notes:
		if not is_instance_valid(note) or note.hit or note.missed or note.lane != lane:
			continue
		var diff := absf(note.target_time - t)
		if diff <= HIT_WINDOWS["good"] and diff < best_diff:
			best_diff = diff
			best = note
	if best == null:
		return
	best.hit = true
	var j := "marvelous" if best_diff <= HIT_WINDOWS["marvelous"] else ("perfect" if best_diff <= HIT_WINDOWS["perfect"] else ("great" if best_diff <= HIT_WINDOWS["great"] else "good"))
	_hit_flash[lane] = 1
	_bursts.append({"lane": lane, "age": 0.0, "color": BURST_COLOR.get(j, Color.WHITE)})
	note_judged.emit(j, lane, (t - best.target_time) * 1000)
	if best.duration <= 0:
		active_notes.erase(best)
		best.queue_free()
	else:
		_next_hold_tick[best] = t + Conductor.sec_per_beat * 0.5

func _try_release_lane(lane: int) -> void:
	var t := Conductor.song_position
	for note in active_notes:
		if not is_instance_valid(note) or note.lane != lane:
			continue
		if note.hit and not note.missed and note.duration > 0:
			_next_hold_tick.erase(note)
			if t < note.target_time + note.duration - MISS_WINDOW:
				_break_hold(note, lane)
			else:
				_hit_flash[lane] = 1
	
func _break_hold(note, lane: int) -> void:
	_next_hold_tick.erase(note)
	note.missed = true
	note.set_broken()
	_miss_shake[lane] = 1
	hold_broken.emit(lane)
