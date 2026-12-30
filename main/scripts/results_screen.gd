extends Control

signal change_screen(screen_name: String)

@onready var header_label: Label = %HeaderLabel
@onready var song_title: Label = %SongTitle
@onready var record_badge: PanelContainer = %RecordBadge
@onready var grade_stamp: TextureRect = %GradeStamp
@onready var grade_stamp_double: TextureRect = %GradeStampDouble
@onready var fail_stamp: PanelContainer = %FailStamp
@onready var stats_label: Label = %StatsLabel
@onready var judgments_label: Label = %JudgmentsLabel
@onready var btn_again: Button = %BtnAgain
@onready var btn_new: Button = %BtnNew

const GRADE_STAMPS := {
	"SS": preload("res://assets/sprites/stamps/grade_s.png"),
	"S": preload("res://assets/sprites/stamps/grade_s.png"),
	"A": preload("res://assets/sprites/stamps/grade_a.png"),
	"B": preload("res://assets/sprites/stamps/grade_b.png"),
	"C": preload("res://assets/sprites/stamps/grade_c.png"),
	"D": preload("res://assets/sprites/stamps/grade_d.png"),
}

const GRADE_REGIONS := {
	"SS": Rect2(17, 18, 218, 220),
	"S": Rect2(17, 18, 218, 220),
	"A": Rect2(9, 5, 247, 249),
	"B": Rect2(0, 0, 256, 256),
	"C": Rect2(4, 5, 252, 249),
	"D": Rect2(9, 4, 243, 246),
}

func _stamp_atlas(grade_key: String) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = GRADE_STAMPS.get(grade_key, GRADE_STAMPS["D"])
	atlas.region = GRADE_REGIONS.get(grade_key, Rect2(0, 0, 256, 256))
	return atlas

func _ready() -> void:
	var acc := GameState.accuracy
	var grade := "D"
	if acc >= 98.0 and int(GameState.judgments["miss"]) == 0: grade = "SS"
	elif acc >= 95: grade = "S"
	elif acc >= 90: grade = "A"
	elif acc >= 80: grade = "B"
	elif acc >= 70: grade = "C"

	header_label.text = "%s · FM %.1f" % ["OFF AIR" if GameState.failed else "ON AIR", GameState.selected_freq]
	song_title.text = GameState.song_title

	if GameState.failed:
		grade_stamp.visible = false
		grade_stamp_double.visible = false
		fail_stamp.visible = true
		record_badge.visible = false
	else:
		GameState.save_current_score(grade)
		grade_stamp.texture = _stamp_atlas(grade)
		grade_stamp.visible = true
		grade_stamp_double.texture = _stamp_atlas("S")
		grade_stamp_double.visible = grade == "SS"
		fail_stamp.visible = false
		record_badge.visible = GameState.last_was_new_record

	var j: Dictionary = GameState.judgments
	stats_label.text = "SCORE: %d\nMAX COMBO: %d\nACCURACY: %.2f%%\nSIGNAL: %s%%" % [
		GameState.score,
		GameState.max_combo,
		acc,
		int(GameState.last_signal),
	]
	judgments_label.text = "MARVELOUS: %d\nPERFECT: %d\nGREAT: %d\nGOOD: %d\nMISS: %d" % [
		j["marvelous"],
		j["perfect"],
		j["great"],
		j["good"],
		j["miss"],
	]

	var stamp_target: Control = fail_stamp if GameState.failed else grade_stamp
	if not GameState.failed and grade == "SS":
		grade_stamp_double.pivot_offset = grade_stamp_double.custom_minimum_size * 0.5
		grade_stamp_double.rotation = 0.14
	stamp_target.pivot_offset = (stamp_target.custom_minimum_size if stamp_target.custom_minimum_size != Vector2.ZERO else Vector2(180, 90)) * 0.5
	stamp_target.rotation = randf_range(-0.12, 0.08)
	stamp_target.scale = Vector2(1.9, 1.9)
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(stamp_target, "scale", Vector2.ONE, 0.35)

	btn_again.pressed.connect(func(): change_screen.emit("game"))
	btn_new.pressed.connect(func(): change_screen.emit("tune"))
