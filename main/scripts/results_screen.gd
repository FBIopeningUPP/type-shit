extends Control

signal change_screen(screen_name: String)

@onready var stats_label: Label = %StatsLabel
@onready var grade_label: Label = %GradeLabel
@onready var btn_again: Button = %BtnAgain
@onready var btn_new: Button = %BtnNew

func _ready() -> void:
	var acc := GameState.accuracy
	var grade := "D"
	if acc >= 98.0 and int(GameState.judgments["miss"]) == 0: grade = "SS"
	elif acc >= 95: grade = "S"
	elif acc >= 90: grade = "A"
	elif acc >= 80: grade = "B"
	elif acc >= 70: grade = "C"
	
	if GameState.failed:
		grade_label.text = "FAILED"
		grade_label.modulate = Color("#ff3b3b")
	else:
		GameState.save_current_score(grade)
		grade_label.text = grade
		grade_label.modulate = Color.WHITE
	
	var j: Dictionary = GameState.judgments
	stats_label.text = (
		"SCORE: %d\nMAX COMBO: %d\nACCURACY: %.2f%%\n\n"
		+ "MARVELOUS: %d\nPERFECT: %d\nGREAT: %d\nGOOD: %d\nMISS: %d"
	) % [
		GameState.score,
		GameState.max_combo,
		acc,
		j["marvelous"],
		j["perfect"],
		j["great"],
		j["good"],
		j["miss"],
	]
	
	btn_again.pressed.connect(func(): change_screen.emit("game"))
	btn_new.pressed.connect(func(): change_screen.emit("tune"))
