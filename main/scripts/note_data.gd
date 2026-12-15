class_name  NoteData
extends Resource

@export var time: float = 0
@export var lane: int = 0
@export var duration: float = 0

func _init(p_time: float = 0, p_lane: int = 0, p_duration: float = 0) -> void:
	time = p_time
	lane = p_lane
	duration = p_duration
