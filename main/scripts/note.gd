extends Control

const LANE_COLORS := [
	Color("#f59e0b"),
	Color("#ff3b3b"),
	Color("#ff3b3b"),
	Color("#f59e0b")
]

var target_time: float = 0
var lane: int = 0
var duration: float = 0
var hit: bool = false
var missed: bool = false

@onready var body: ColorRect = $Body
@onready var hold_tail: ColorRect = $HoldTail

func setup(p_time: float ,p_lane: int, p_duration: float, lane_width: float, scroll_speed: float) -> void:
	target_time = p_time
	lane = p_lane
	duration = p_duration
	hit = false
	missed = false
	
	var col: Color = LANE_COLORS[lane % 4]
	body.color = col
	hold_tail.color = col.darkened(0.25)
	
	custom_minimum_size = Vector2(lane_width - 12, 28)
	size = custom_minimum_size
	position.x = lane * lane_width + 6
	
	if duration > 0:
		var tail_height := duration * scroll_speed
		hold_tail.visible = true
		hold_tail.size = Vector2(size.x * .4, tail_height)
		hold_tail.position = Vector2(size.x * .3, -tail_height)
	else:
		hold_tail.visible = false

func update_position(song_time: float, receptor_y: float, scroll_speed: float) -> void:
	if hit and duration > 0:
		var remaining := maxf((target_time + duration) - song_time, 0)
		var tail_h := remaining * scroll_speed
		position.y = receptor_y - (size.y * 0.5)
		hold_tail.size.y = tail_h
		hold_tail.position.y = -tail_h
		return
	var time_diff := target_time - song_time
	position.y = receptor_y - (time_diff * scroll_speed) - (size.y * 0.5)
