class_name ChartLoader
extends RefCounted

const MIN_SAME_LANE_GAP_SEC := 0.09

static func resolve_chart_path(song_id_or_path: String) -> String:
	if song_id_or_path.begins_with("res://") or song_id_or_path.begins_with("user://"):
		if song_id_or_path.begins_with("res://charts/"):
			var file_name := song_id_or_path.get_file()
			var user_override := "user://charts/" + file_name
			if FileAccess.file_exists(user_override):
				return user_override
		return song_id_or_path
	var user_path := "user://charts/%s.json" % song_id_or_path
	if FileAccess.file_exists(user_path):
		return user_path
	return "res://charts/%s.json" % song_id_or_path

static func load_chart(song_id_or_path: String) -> Dictionary:
	var path := resolve_chart_path(song_id_or_path)
	if not FileAccess.file_exists(path):
		push_error("Chart file not found: " + path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Invalid chart JSON: " + path)
		return {}
	var raw: Dictionary = parsed
	var chart := {
		"version": int(raw.get("version", 1)),
		"song_id": str(raw.get("song_id", path.get_file().get_basename())),
		"title": str(raw.get("title", "Untitled")),
		"artist": str(raw.get("artist", "Unknown")),
		"audio": str(raw.get("audio", "")),
		"bpm": float(raw.get("bpm", 120)),
		"offset_ms": float(raw.get("offset_ms", 0)),
		"auto": bool(raw.get("auto", false)),
		"difficulties": [],
		"source_path": path,
	}
	
	if raw.has("difficulties") and raw["difficulties"] is Array:
		for diff_raw in raw["difficulties"]:
			if typeof(diff_raw) != TYPE_DICTIONARY:
				continue
			var notes := _parse_and_validate_notes(diff_raw.get("notes", []), path, str(diff_raw.get("name", "Normal")))
			chart["difficulties"].append({
				"name": str(diff_raw.get("name", "Normal")),
				"level": int(diff_raw.get("level", 1)),
				"notes": notes,
			})
	elif raw.has("notes") and raw["notes"] is Array:
		var notes := _parse_and_validate_notes(raw["notes"], path, "Normal")
		chart["difficulties"].append({
			"name": "Normal",
			"level": 1,
			"notes": notes,
		})
	
	return chart

static func _parse_and_validate_notes(raw_notes: Array, path: String, diff_name: String) -> Array[NoteData]:
	var notes: Array[NoteData] = []
	var was_unsorted := false
	var prev_time := -1.0
	for item in raw_notes:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var t_sec := float(item["t"]) / 1000 if item.has("t") else float(item.get("time", 0))
		var dur_sec := float(item.get("len", 0.0)) / 1000.0 if item.has("len") or item.has("t") else float(item.get("duration", 0.0))
		var lane := int(item.get("lane", 0))
		if lane < 0 or lane > 3:
			push_warning("[%s - %s] Invalid lane %d at %.3fs (clamped to 0..3)" % [path, diff_name, lane, t_sec])
			lane = clampi(lane, 0, 3)
		if dur_sec < 0:
			push_warning("[%s - %s] Negative hold length %.3fs at %.3fs (reset to 0)" % [path, diff_name, dur_sec, t_sec])
			dur_sec = 0
		if t_sec < prev_time:
			was_unsorted = true
		prev_time = t_sec
		notes.append(NoteData.new(t_sec, lane, dur_sec))
	if was_unsorted:
		push_warning("[%s - %s] Notes were unsorted; sorting by time" % [path, diff_name])
		notes.sort_custom(func(a: NoteData, b: NoteData): return a.time < b.time)
	
	var last_lane_time := [-1, -1, -1, -1]
	for n in notes:
		if last_lane_time[n.lane] >= 0 and (n.time - last_lane_time[n.lane]) < MIN_SAME_LANE_GAP_SEC:
			push_warning("[%s - %s] Lane %d notes too close (%.0fms < 90ms) at %.3fs" % [
				path, diff_name, n.lane, (n.time - last_lane_time[n.lane]) * 1000, n.time
			])
		last_lane_time[n.lane] = n.time
	return notes
	
	
