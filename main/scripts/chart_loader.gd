class_name ChartLoader
extends RefCounted

const MIN_LANE_GAP := 0.09

static func resolve_path(id_or_path: String) -> String:
	var file := id_or_path.get_file() if id_or_path.begins_with("res://charts/") else id_or_path + ".json"
	var user_path := "user://charts/" + file
	if FileAccess.file_exists(user_path):
		return user_path
	if id_or_path.begins_with("res://") or id_or_path.begins_with("user://"):
		return id_or_path
	return "res://charts/" + file

static func load_chart(id_or_path: String) -> Dictionary:
	var path := resolve_path(id_or_path)
	if not FileAccess.file_exists(path):
		push_warning("Missing chart: " + path)
		return {}
	var raw = JSON.parse_string(FileAccess.open(path, FileAccess.READ).get_as_text())
	if typeof(raw) != TYPE_DICTIONARY:
		push_warning("Bad chart JSON: " + path)
		return {}
	
	var diffs: Array = []
	for d in raw.get("difficulties", []):
		if typeof(d) != TYPE_DICTIONARY:
			continue
		var label := str(d.get("name", "Normal"))
		diffs.append({
			"name": label,
			"level": int(d.get("level", 1)),
			"notes": _read_notes(d.get("notes", []), path, label),
		})
	return {
		"version": int(raw.get("version", 1)),
		"song_id": str(raw.get("song_id", path.get_file().get_basename())),
		"title": str(raw.get("title", "Untitled")),
		"artist": str(raw.get("artist", "Unknown")),
		"audio": str(raw.get("audio", "")),
		"bpm": float(raw.get("bpm", 120.0)),
		"offset_ms": float(raw.get("offset_ms", 0.0)),
		"auto": bool(raw.get("auto", false)),
		"difficulties": diffs,
		"source_path": path,
	}

static func _read_notes(raw_notes: Array, path: String, label: String) -> Array[NoteData]:
	var notes: Array[NoteData] = []
	var prev_t := -1.0
	var needs_sort := false
	for item in raw_notes:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var t := float(item.get("t", 0.0)) / 1000.0
		var dur := maxf(float(item.get("len", 0.0)) / 1000.0, 0.0)
		var lane := clampi(int(item.get("lane", 0)), 0, 3)
		if t < prev_t:
			needs_sort = true
		prev_t = t
		notes.append(NoteData.new(t, lane, dur))
	if needs_sort:
		notes.sort_custom(func(a: NoteData, b: NoteData): return a.time < b.time)
	var last_by_lane := [-1.0, -1.0, -1.0, -1.0]
	for n in notes:
		if last_by_lane[n.lane] >= 0.0 and n.time - last_by_lane[n.lane] < MIN_LANE_GAP:
			push_warning("[%s / %s] lane %d doubled at %.2fs" % [path.get_file(), label, n.lane, n.time])
		last_by_lane[n.lane] = n.time
	return notes
