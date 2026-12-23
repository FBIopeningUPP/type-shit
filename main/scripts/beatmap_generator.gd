class_name BeatmapGenerator
extends RefCounted

static func generate(stream: AudioStream, sensitivity: float, min_gap_ms: float, bpm: float = 120) -> Array:
	if stream is AudioStreamWAV and stream.format == AudioStreamWAV.FORMAT_16_BITS:
		return _generate_from_wav_16(stream as AudioStreamWAV, sensitivity, min_gap_ms)
	return _generate_beat_grid(stream.get_length(), sensitivity, min_gap_ms, bpm)

static func _generate_from_wav_16(wav: AudioStreamWAV, sensitivity: float, min_gap_ms: float) -> Array:
	var notes: Array = []
	var data: PackedByteArray = wav.data
	var channels := 2 if wav.stereo else 1
	var sample_rate := float(wav.mix_rate)
	var bytes_per_frame := 2 * channels
	var total_frames := data.size() / bytes_per_frame
	
	var window_frames := int(sample_rate * 0.02)
	var min_gap_sec := min_gap_ms / 1000
	var ratio_thresh := lerpf(2.2, 1.25, sensitivity / 100.0)
	
	var history: Array[float] = []
	var last_node_time := -1.0
	var state := {"lane": 0, "dir": 1, "mode": 0, "count": 0}
	
	var frame := 0
	var env: Array[float] = []
	while frame + window_frames < total_frames:
		var energy := 0.0
		for i in range(0, window_frames, 4):
			var idx := (frame + i) * bytes_per_frame
			energy += absf(data.decode_s16(idx) / 32768.0)
		energy /= float(window_frames / 4)
		var avg := 0.001
		if not history.is_empty():
			var s := 0.0
			for h in history:
				s += h
			avg = maxf(s / history.size(), 0.005)
		var time := float(frame) / sample_rate
		if time >= 0.06 and energy > avg * ratio_thresh and (time - last_node_time) >= min_gap_sec:
			var is_big_drop := energy > avg * (ratio_thresh * 1.45)
			_append_musical_notes(notes, time, is_big_drop, state)
			last_node_time = time
		history.append(energy)
		if history.size() > 20:
			history.pop_front()
		frame += window_frames
	GameState.song_bpm = _estimate_bpm_from_envelope(env, 0.02)
	return notes

static func _generate_beat_grid(length: float, sensitivity: float, min_gap_ms: float, bpm: float) -> Array:
	var notes: Array = []
	var sec_per_beat := 60 / bpm
	var step := sec_per_beat * (0.5 if sensitivity > 65.0 else 1.0)
	step = maxf(step, min_gap_ms / 1000)
	
	var state := {"lane": 0, "dir": 1, "mode": 0, "count": 0}
	var t := 1.0
	var beat_idx := 0
	while t < length - 0.5:
		var is_bar_start := (beat_idx % 8 == 0)
		_append_musical_notes(notes, t, is_bar_start, state)
		t += step
		beat_idx += 1
	return notes

static func _append_musical_notes(notes: Array, time: float, is_heavy: bool, state: Dictionary) -> void:
	if state["count"] % 8 == 0:
		state["mode"] = randi_range(0, 1)
	var lane: int = state["lane"]
	match state["mode"]:
		0:
			lane += state["dir"]
			if lane >= 3:
				lane = 3
				state["dir"] = -1
			elif lane <= 0:
				lane = 0
				state["dir"] = 1
		1:
			lane = 2 if lane == 1 else 1
		_:
			lane = (lane + 2) % 4
	state["lane"] = lane
	state["count"] += 1
	notes.append(NoteData.new(time, lane, 0))
	
	if is_heavy:
		var pair_lane := 3 -lane
		notes.append(NoteData.new(time, pair_lane, 0))

static func _estimate_bpm_from_envelope(env: Array[float], step_sec: float) -> float:
	if env.size() < 100:
		return 120.0
	var best_bpm := 120
	var best_score := -1
	var min_lag := int((60 / 180) / step_sec)
	var max_lag := int((60 / 60) / step_sec)
	for lag in range(min_lag, min(max_lag + 1, env.size() / 2)):
		var score := 0
		for i in range(env.size() - lag):
			score += env[i] * env[i + lag]
		if score > best_score:
			best_score = score
			best_bpm = 60 / (float(lag) * step_sec)
	return snappedf(best_bpm, 1)
