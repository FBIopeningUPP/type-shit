extends Control

@export var ink: Color = Color("#222536")

func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	draw_arc(c, r * 0.54, 0.0, TAU, 32, ink, r * 0.36)
	for i in range(8):
		var a := TAU * float(i) / 8.0
		var dir := Vector2(cos(a), sin(a))
		draw_line(c + dir * r * 0.62, c + dir * r * 0.96, ink, r * 0.28)
