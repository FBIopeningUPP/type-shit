extends Control

signal change_screen(screen_name: String)

const GRADE_STAMPS := {
	"SS": preload("res://assets/sprites/stamps/grade_s.png"),
	"S": preload("res://assets/sprites/stamps/grade_s.png"),
	"A": preload("res://assets/sprites/stamps/grade_a.png"),
	"B": preload("res://assets/sprites/stamps/grade_b.png"),
	"C": preload("res://assets/sprites/stamps/grade_c.png"),
	"D": preload("res://assets/sprites/stamps/grade_d.png"),
}
const GRADE_REGIONS := {
	"SS": Rect2(17, 18, 218, 220), "S": Rect2(17, 18, 218, 220),
	"A": Rect2(9, 5, 247, 249), "B": Rect2(0, 0, 256, 256),
	"C": Rect2(4, 5, 252, 249), "D": Rect2(9, 4, 243, 246),
}
const QUIPS := {
	"SS": "ok show off",
	"S": "clean as hell",
	"A": "nice groove",
	"B": "pretty solid",
	"C": "warm up run",
	"D": "we don't talk about this one",
	"FAIL": "signal flatlined lol",
}

func _stamp_atlas(key: String) -> AtlasTexture:
	var a := AtlasTexture.new()
	a.atlas = GRADE_STAMPS.get(key, GRADE_STAMPS["D"])
	a.region = GRADE_REGIONS.get(key, Rect2(0, 0, 256, 256))
	return a

func _grade_for(acc: float, misses: int) -> String:
	if acc >= 98.0 and misses == 0: return "SS"
	if acc >= 95.0: return "S"
	if acc >= 90.0: return "A"
	if acc >= 80.0: return "B"
	if acc >= 70.0: return "C"
	return "D"

func _ready() -> void:
	var acc := GameState.accuracy
	var j: Dictionary = GameState.judgments
	var grade := _grade_for(acc, int(j["miss"]))
	var quip: String = QUIPS["FAIL" if GameState.failed else grade]

	%HeaderLabel.text = "%s · FM %.1f · %s" % ["OFF AIR" if GameState.failed else "ON AIR", GameState.selected_freq, quip]
	%SongTitle.text = GameState.song_title

	%GradeStamp.visible = not GameState.failed
	%FailStamp.visible = GameState.failed
	%GradeStampDouble.visible = not GameState.failed and grade == "SS"
	if GameState.failed:
		%RecordBadge.visible = false
	else:
		GameState.save_current_score(grade)
		%GradeStamp.texture = _stamp_atlas(grade)
		%GradeStampDouble.texture = _stamp_atlas("S")
		%RecordBadge.visible = GameState.last_was_new_record

	%StatsLabel.text = "SCORE: %d\nMAX COMBO: %d\nACCURACY: %.2f%%\nSIGNAL: %d%%" % [GameState.score, GameState.max_combo, acc, int(GameState.last_signal)]
	%JudgmentsLabel.text = "MARVELOUS: %d\nPERFECT: %d\nGREAT: %d\nGOOD: %d\nMISS: %d" % [j["marvelous"], j["perfect"], j["great"], j["good"], j["miss"]]

	var stamp: Control = %FailStamp if GameState.failed else %GradeStamp
	if %GradeStampDouble.visible:
		%GradeStampDouble.pivot_offset = %GradeStampDouble.custom_minimum_size * 0.5
		%GradeStampDouble.rotation = 0.14
	stamp.pivot_offset = (stamp.custom_minimum_size if stamp.custom_minimum_size != Vector2.ZERO else Vector2(180, 90)) * 0.5
	stamp.rotation = randf_range(-0.12, 0.08)
	stamp.scale = Vector2(1.9, 1.9)
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(stamp, "scale", Vector2.ONE, 0.35)

	%BtnAgain.pressed.connect(func(): change_screen.emit("game"))
	%BtnNew.pressed.connect(func(): change_screen.emit("tune"))
