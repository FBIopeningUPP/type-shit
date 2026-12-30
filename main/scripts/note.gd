extends Control

const LANE_COLORS := [
	Color("#285d92"),
	Color("#d32e1a"),
	Color("#f1be22"),
	Color("#42995b"),
]
const NOTE_TEX := [
	preload("res://assets/sprites/notes/note_0.png"),
	preload("res://assets/sprites/notes/note_1.png"),
	preload("res://assets/sprites/notes/note_2.png"),
	preload("res://assets/sprites/notes/note_3.png"),
]

var target_time: float = 0
var lane: int = 0
var duration: float = 0
var hit: bool = false
var missed: bool = false
var broken: bool = false

@onready var body: TextureRect = $Body
@onready var hold_tail: ColorRect = $HoldTail

func setup(p_time: float ,p_lane: int, p_duration: float, lane_width: float, scroll_speed: float) -> void:
	target_time = p_time
	lane = p_lane
	duration = p_duration
	hit = false
	missed = false
	broken = false
	modulate.a = 1.0
	
	var col: Color = LANE_COLORS[lane % 4]
	body.texture = NOTE_TEX[lane % 4]
	body.modulate = Color(1, 1, 1, 1)
	hold_tail.color = Color(col.r, col.g, col.b, 0.55)
	
	var note_w := lane_width - 20.0
	var note_h := note_w
	custom_minimum_size = Vector2(note_w, note_h)
	size = custom_minimum_size
	position.x = lane * lane_width + (lane_width - note_w) * 0.5
	
	if duration > 0:
		var tail_height := duration * scroll_speed
		hold_tail.visible = true
		hold_tail.size = Vector2(size.x * .34, tail_height)
		hold_tail.position = Vector2(size.x * .33, -tail_height)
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
	if missed:
		modulate.a = clampf(1 - ((song_time - target_time) / 0.35), 0, 1)

func set_broken() -> void:
	broken = true
	body.modulate = Color(0.55, 0.52, 0.5, 0.85)
	hold_tail.color = Color(0.5, 0.47, 0.44, 0.5)
