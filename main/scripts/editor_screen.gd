extends Control

signal change_screen(screen_name: String)

const LANE_COUNT := 4
const LANE_COLORS := [Color("#285d92"), Color("#d32e1a"), Color("#f1be22"), Color("#42995b")]
const SNAPS := [1, 2, 3, 4, 8]

@onready var timeline: Control = %Timeline
@onready var time_label: Label = %TimeLabel
@onready var song_label: Label = %SongLabel
@onready var snap_option: OptionButton = %SnapOption
@onready var audio_picker: FileDialog = %AudioPicker

var player: AudioStreamPlayer = AudioStreamPlayer.new()
var is_playing: bool = false
var cursor_time: float = 0
var scroll_speed: float = 420
var receptor_y: float = 760

var song_id: String = "custom_chart"
var title: String = "Untitled"
var artist: String = "Unknown"
var audio_path: String = ""
var bpm: float = 120
var offset_ms: float = 0
var snap_div: int = 4
var notes: Array[NoteData] = []

var _undo_stack: Array = []
var _redo_stack: Array = []
var _pending_holds: Dictionary = {}
var _bpm_taps: Array[int] = []

func _ready() -> void:
	add_child(player)
	player.bus = &"Music"
	
	for s in SNAPS:
		snap_option.add_item("1/%d" % s, s)
	snap_option.select(3)
	snap_option.item_selected.connect(func(idx: int): snap_div = snap_option.get_item_id(idx))
	
	%BtnLoadAudio.pressed.connect(func(): audio_picker.popup_centered(Vector2i(800, 500)))
	audio_picker.file_selected.connect(_on_audio_selected)
	%PlayBtn.pressed.connect(_toggle_play)
	%BtnBack.pressed.connect(func(): change_screen.emit("tune"))
	timeline.draw.connect(_draw_timeline)
	
	%BtnSave.pressed.connect(_save_chart)
	%BtnReload.pressed.connect(_reload_chart)
	%BtnTestPlay.pressed.connect(_test_play)
	%BtnTapBpm.pressed.connect(_on_tap_bpm)
	%BtnSnapOnsets.pressed.connect(_snap_detected_onsets)
	%BpmSpin.value_changed.connect(func(v: float): bpm = v)
	%OffsetSlider.value_changed.connect(func(v: float):
		offset_ms = v
		%OffsetLabel.text = "Offset: %d ms" % int(v)	
	)
	%BtnOffsetMinus.pressed.connect(func(): %OffsetSlider.value -= 10)
	%BtnOffsetPlus.pressed.connect(func(): %OffsetSlider.value += 10)
	
	if GameState.editor_audio_path != "":
		_on_audio_selected(GameState.editor_audio_path)
		if GameState.editor_song_id != "":
			song_id = GameState.editor_song_id
			_reload_chart()
		GameState.editor_audio_path = ""
		GameState.editor_song_id = ""

func _process(delta: float) -> void:
	if is_playing:
		if player.stream != null and player.playing:
			cursor_time = player.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
		else:
			cursor_time += delta
	time_label.text = "%.2fs | BPM %.1f | Notes: %d" % [cursor_time, bpm, notes.size()]
	timeline.queue_redraw()

func _toggle_play() -> void:
	if is_playing:
		is_playing = false
		player.stop()
	else:
		is_playing = true
		if player.stream != null:
			player.play(maxf(cursor_time, 0))

func _seek(delta_sec: float) -> void:
	cursor_time = maxf(cursor_time + delta_sec, 0)
	if is_playing and player.stream != null:
		player.play(cursor_time)
	
func _on_audio_selected(path: String) -> void:
	var ext := path.get_extension().to_lower()
	var stream: AudioStream = null
	match ext:
		"mp3": stream = AudioStreamMP3.load_from_file(path)
		"ogg": stream = AudioStreamOggVorbis.load_from_file(path)
		"wav": stream = AudioStreamWAV.load_from_file(path)
	if stream == null:
		return
	player.stream = stream
	audio_path = path
	song_id = path.get_file().get_basename().to_snake_case()
	title = path.get_file().get_basename()
	song_label.text = title
	cursor_time = 0
	is_playing = false
	player.stop()
	
	var existing := ChartLoader.load_chart(song_id)
	if not existing.is_empty():
		bpm = float(existing.get("bpm", 120))
		offset_ms = float(existing.get("offset_ms", 0))
		title = str(existing.get("title", title))
		artist = str(existing.get("artist", artist))
		var diffs: Array = existing.get("difficulties", [])
		if not diffs.is_empty():
			notes = diffs[0].get("notes", []).duplicate()
	
func _draw_timeline() -> void:
	var w := timeline.size.x
	var h := timeline.size.y
	var lane_w := w / LANE_COUNT
	timeline.draw_rect(Rect2(Vector2.ZERO, timeline.size), Color("#1e2230"))
	
	var sec_per_beat := 60 / maxf(bpm, 1)
	var step_sec := sec_per_beat / float(snap_div)
	var offset_sec := offset_ms / 1000
	var min_t := cursor_time - (h - receptor_y) / scroll_speed - .5
	var max_t := cursor_time + (receptor_y / scroll_speed) + 0.5
	var first_idx := int(floor((min_t - offset_sec) / step_sec))
	var last_idx := int(ceil((max_t - offset_sec) / step_sec))
	
	for idx in range(first_idx, last_idx + 1):
		var t := offset_sec + idx * step_sec
		if t < 0:
			continue
		var y := receptor_y - (t-cursor_time) * scroll_speed
		var is_bar := idx % (snap_div * 4) == 0
		var is_beat := idx % snap_div == 0
		var col := Color(1, 1, 1, 0.4) if is_bar else (Color(1, 1, 1, 0.18) if is_beat else Color(1, 1, 1, 0.05))
		timeline.draw_line(Vector2(0, y), Vector2(w, y), col, 2 if is_bar else 1)
	
	for i in range(1, LANE_COUNT):
		timeline.draw_line(Vector2(i * lane_w, 0), Vector2(i * lane_w, h), Color(1, 1, 1, 0.15), 2)
	timeline.draw_line(Vector2(0, receptor_y), Vector2(w, receptor_y), Color("#ffcc00"), 3)
	timeline.draw_rect(Rect2(Vector2.ZERO, timeline.size), Color("#1c9fd7"), false, 3.0)
	
	for n in notes:
		var ny := receptor_y - (n.time - cursor_time) * scroll_speed
		if ny < -200 or ny > h + 200:
			continue
		var col: Color = LANE_COLORS[n.lane % 4]
		if n.duration > 0:
			var tail_h := n.duration * scroll_speed
			timeline.draw_rect(Rect2(n.lane * lane_w + lane_w * 0.3, ny - tail_h, lane_w * 0.4, tail_h), col.darkened(0.3))
		timeline.draw_rect(Rect2(n.lane * lane_w + 8, ny - 12, lane_w - 16, 24), col)


func _step_sec() -> float:
	return (60 / maxf(bpm, 1)) / float(snap_div)

func _snap_time(t: float) -> float:
	var step := _step_sec()
	var offset_sec := offset_ms / 1000
	return maxf(offset_sec + roundf((t - offset_sec) / step) * step, 0)
	
func _snapshot_notes() -> Array[NoteData]:
	var copy: Array[NoteData] = []
	for n in notes:
		copy.append(NoteData.new(n.time, n.lane, n.duration))
	return copy

func _push_undo() -> void:
	_undo_stack.append(_snapshot_notes())
	_redo_stack.clear()

func _undo() -> void:
	if _undo_stack.is_empty():
		return
	_redo_stack.append(_snapshot_notes())
	notes = _undo_stack.pop_back()

func _redo() -> void:
	if _redo_stack.is_empty():
		return
	_undo_stack.append(_snapshot_notes())
	notes = _redo_stack.pop_back()

func _insert_note(t: float, lane: int, dur: float) -> void:
	_push_undo()
	notes.append(NoteData.new(t, lane, dur))
	notes.sort_custom(func(a: NoteData, b: NoteData): return a.time < b.time)

func _remove_nearest_note(target_lane: int = -1) -> void:
	var best_idx := -1
	var best_diff := 0.1
	for i in range(notes.size()):
		if target_lane != -1 and notes[i].lane != target_lane:
			continue
		var d := absf(notes[i].time - cursor_time)
		if d <= best_diff:
			best_diff = d
			best_idx = i
	if best_idx != -1:
		_push_undo()
		notes.remove_at(best_idx)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.ctrl_pressed and event.keycode == KEY_S:
			_save_chart()
			return
		if event.ctrl_pressed and event.keycode == KEY_Z:
			_redo() if event.shift_pressed else _undo()
			return
		elif event.ctrl_pressed and event.keycode == KEY_Y:
			_redo()
			return
		match event.keycode:
			KEY_SPACE:
				_toggle_play()
				return
			KEY_LEFT:
				_seek(-2.0)
				return
			KEY_RIGHT:
				_seek(2.0)
				return
			KEY_HOME:
				_seek(-cursor_time)
				return
			KEY_BACKSPACE:
				_remove_nearest_note()
				return
			KEY_DELETE:
				if not notes.is_empty():
					_push_undo()
					notes.pop_back()
				return
	
	for lane in range(LANE_COUNT):
		if event.is_action_pressed("lane_" + str(lane)):
			var snapped := _snap_time(cursor_time)
			if Input.is_key_pressed(KEY_SHIFT):
				_pending_holds[lane] = snapped
			else:
				_insert_note(snapped, lane, 0)
		
		elif event.is_action_released("lane_" + str(lane)) and _pending_holds.has(lane):
			var start_t: float = _pending_holds[lane]
			_pending_holds.erase(lane)
			var dur := maxf(_snap_time(cursor_time) - start_t, _step_sec())
			_insert_note(start_t, lane, dur)

func _save_chart() -> String:
	DirAccess.make_dir_recursive_absolute("user://charts")
	song_id = %SongIdEdit.text.strip_edges() if not %SongIdEdit.text.strip_edges().is_empty() else song_id
	title = %TitleEdit.text.strip_edges() if not %TitleEdit.text.strip_edges().is_empty() else title
	artist = %ArtistEdit.text.strip_edges() if not %ArtistEdit.text.strip_edges().is_empty() else artist
	var raw_notes: Array = []
	for n in notes:
		raw_notes.append({"t": int(round(n.time * 1000.0)), "lane": n.lane, "len": int(round(n.duration * 1000.0))})
	var out := {
		"version": 1, "song_id": song_id, "title": title, "artist": artist,
		"audio": audio_path, "bpm": bpm, "offset_ms": offset_ms,
		"difficulties": [{"name": "Normal", "level": 3, "notes": raw_notes}],
	}
	var path := "user://charts/%s.json" % song_id
	FileAccess.open(path, FileAccess.WRITE).store_string(JSON.stringify(out, "\t"))
	song_label.text = "Saved: " + song_id
	return path
func _reload_chart() -> void:
	var loaded := ChartLoader.load_chart(song_id)
	if loaded.is_empty():
		return
	bpm = float(loaded.get("bpm", 120.0))
	offset_ms = float(loaded.get("offset_ms", 0.0))
	%BpmSpin.value = bpm
	%OffsetSlider.value = offset_ms
	var diffs: Array = loaded.get("difficulties", [])
	if not diffs.is_empty():
		notes = diffs[0].get("notes", []).duplicate()
func _test_play() -> void:
	var path := _save_chart()
	GameState.song_stream = player.stream
	GameState.song_title = title
	GameState.song_bpm = bpm
	GameState.selected_difficulty = "Normal"
	GameState.test_chart_path = path
	GameState.return_to_editor = true
	GameState.editor_audio_path = audio_path
	GameState.editor_song_id = song_id
	player.stop()
	change_screen.emit("game")
	
func _on_tap_bpm() -> void:
	var now := Time.get_ticks_msec()
	if not _bpm_taps.is_empty() and (now - _bpm_taps[-1]) > 2000:
		_bpm_taps.clear()
	_bpm_taps.append(now)
	if _bpm_taps.size() >= 8:
		var total_ms := float(_bpm_taps[-1] - _bpm_taps[0])
		var avg_beat_ms := total_ms / float(_bpm_taps.size() - 1)
		bpm = snappedf(60000.0 / avg_beat_ms, 0.5)
		%BpmSpin.value = bpm
		_bpm_taps.clear()
func _snap_detected_onsets() -> void:
	if player.stream == null:
		return
	_push_undo()
	var raw := BeatmapGenerator.generate(player.stream, GameState.sensitivity, GameState.min_gap_ms, bpm)
	notes.clear()
	for n: NoteData in raw:
		notes.append(NoteData.new(_snap_time(n.time), n.lane, n.duration))
