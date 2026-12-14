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
	var threshold := lerpf(0.45, 0.08, sensitivity / 100)
	
	var last_note_time: float = -1.0
	var last_lane: int = 0
	var prev_energy: float = 0.0
	
	var frame := 0
	while frame + window_frames < total_frames:
		var energy: float = 0.0
		for i in range(0, window_frames, 4):
			var idx := (frame + i) * bytes_per_frame
			var sample := data.decode_s16(idx) / 32768.0
			energy += absf(sample)
		energy /= float(window_frames / 4)
		var time := float(frame) / sample_rate
		if energy - prev_energy > threshold and (time - last_note_time) >= min_gap_sec:
			last_lane = (last_lane + randi_range(1, 3)) % 4
			notes.append({"time": time, "lane": last_lane, "duration": 0})
			last_note_time = time
		prev_energy = energy
		frame += window_frames
	return notes

static func _generate_beat_grid(length: float, sensitivity: float, min_gap_ms: float, bpm: float) -> Array:
	var notes: Array = []
	var sec_per_beat := 60 / bpm
	var step: float = sec_per_beat * (0.5 if sensitivity > 65.0 else 1.0)
	step = maxf(step, min_gap_ms / 1000)
	
	var t: float = 1.0
	var lane := 0
	while t < length - 0.5:
		lane = (lane + randi_range(1, 3)) % 4
		notes.append({"time": t, "lane": lane, "duration": 0.0})
		t += step
	return notes
