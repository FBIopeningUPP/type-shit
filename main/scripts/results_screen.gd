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
	
	var header := "OFF AIR — SIGNAL LOST" if GameState.failed else "BROADCAST COMPLETE"
	if GameState.failed:
		grade_label.text = "FAILED"
		grade_label.modulate = Color("#ff3b3b")
	else:
		GameState.save_current_score(grade)
		grade_label.text = grade
		grade_label.modulate = Color("#f59e0b") if grade in ["SS", "S"] else Color("#f4ebd9")
	
	var record_tag := "NEW RECORD!" if GameState.last_was_new_record and not GameState.failed else ""
	var j: Dictionary = GameState.judgments
	stats_label.text = (
		"%s%s\n%s\n\n"
		+ "SCORE: %d\nMAX COMBO: %d\nACCURACY: %.2f%%\nSIGNAL: %s%%\n\n"
		+ "MARVELOUS: %d\nPERFECT: %d\nGREAT: %d\nGOOD: %d\nMISS: %d"
	) % [
		header, record_tag, GameState.song_title,
		GameState.score,
		GameState.max_combo,
		acc,
		int(GameState.last_signal),
		j["marvelous"],
		j["perfect"],
		j["great"],
		j["good"],
		j["miss"],
	]
	
	grade_label.pivot_offset = grade_label.size * 0.5
	grade_label.scale = Vector2(1.7, 1.7)
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(grade_label, "scale", Vector2.ONE, 0.35)
	
	btn_again.pressed.connect(func(): change_screen.emit("game"))
	btn_new.pressed.connect(func(): change_screen.emit("tune"))
