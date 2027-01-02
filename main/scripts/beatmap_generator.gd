class_name BeatmapGenerator
extends RefCounted

static func generate(stream: AudioStream, sensitivity: float, min_gap_ms: float, bpm: float = 120) -> Array[NoteData]:
	if stream is AudioStreamWAV and stream.format == AudioStreamWAV.FORMAT_16_BITS:
		return _generate_from_wav_16(stream as AudioStreamWAV, sensitivity, min_gap_ms)
	return _generate_beat_grid(stream.get_length(), sensitivity, min_gap_ms, bpm)

static func _generate_from_wav_16(wav: AudioStreamWAV, sensitivity: float, min_gap_ms: float) -> Array[NoteData]:
	var notes: Array[NoteData] = []
	var env: Array[float] = []
	var history: Array[float] = []
	var data := wav.data
	var sr := float(wav.mix_rate)
	var step_bytes := 2 * (2 if wav.stereo else 1)
	var win := int(sr * 0.02)
	var total := data.size() / step_bytes
	var min_gap := min_gap_ms / 1000
	var thresh := lerpf(2.2, 1.25, sensitivity / 100)
	var last_t := -1
	var state := {"lane": 0, "dir": 1, "mode": 0, "count": 0}
	
	var frame := 0
	while frame + win < total:
		var energy := 0
		for i in range(0, win , 4):
			energy += absf(data.decode_s16((frame + i) * step_bytes) / 32768)
		energy /= float(win / 4)
		env.append(energy)
		
		var sum := 0
		for h in history:
			sum += h
		var avg := maxf(sum / maxf(history.size(), 1), 0.005)
		var t := float(frame) / sr
		
		if t >= 0.05 and energy > avg * thresh and t - last_t >= min_gap:
			_append_musical_notes(notes, t, energy > avg * thresh * 1.45, state)
			last_t = t
		
		history.append(energy)
		if history.size() > 20:
			history.pop_front()
		frame += win
	GameState.song_bpm = _estimate_bpm(env, 0.02)
	return notes
	
static func _generate_beat_grid(length: float, sensitivity: float, min_gap_ms: float, bpm: float) -> Array[NoteData]:
	var notes: Array[NoteData] = []
	var step := maxf((60 / bpm) * (0.5 if sensitivity > 65 else 1), min_gap_ms / 1000)
	var state := {"lane": 0, "dir": 1, "mode": 0, "count": 0}
	var t := 1
	var beat := 0
	while t < length - 0.5:
		_append_musical_notes(notes, t, beat % 8 == 0, state)
		t += step
		beat += 1
	return notes

static func _append_musical_notes(notes: Array, time: float, is_heavy: bool, state: Dictionary) -> void:
	if state["count"] % 8 == 0:
		state["mode"] = randi_range(0, 1)
	var lane: int = state["lane"]
	if state["node"] == 0:
		lane += state["dir"]
		if lane >= 3 or lane <= 0:
			lane = clampi(lane, 0, 3)
			state["dir"] = -state["dir"]
	else:
		lane = 2 if lane == 1 else 1
	state["lane"] = lane
	state["count"] += 1
	notes.append(NoteData.new(time, lane, 0))
	if is_heavy:
		notes.append(NoteData.new(time, 3 - lane, 0))

static func _estimate_bpm(env: Array[float], step_sec: float) -> float:
	if env.size() < 100:
		return 120.0
	var best_bpm := 120
	var best_score := -1
	var min_lag := int((60/180)/step_sec)
	var max_lag := int((60/60)/step_sec)
	for lag in range(min_lag, mini(max_lag + 1, env.size() / 2)):
		var score := 0
		for i in range(env.size() - lag):
			score += env[i] * env[i + lag]
		if score > best_score:
			best_score = score
			best_bpm = 60 / (float(lag) * step_sec)
	return snappedf(best_bpm, 1)
