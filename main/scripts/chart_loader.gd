class_name ChartLoader
extends RefCounted

static func load_chart(json_path: String) -> Dictionary:
	if not FileAccess.file_exists(json_path):
		push_error("chart file not found: " + json_path)
		return {}
	var file := FileAccess.open(json_path, FileAccess.READ)
	var text := file.get_as_text()
	var parsed: Variant = JSON.parse_string(text)
	
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Invalid chart JSON: " + json_path)
		return {}
	
	var chart: Dictionary = parsed
	if chart.has("notes") and chart["notes"] is Array:
		chart["notes"].sort_custom(func(a, b): return a["time"] < b["time"])
	return chart
