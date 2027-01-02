extends Control

const LABEL_FONT := preload("res://assets/third_party/kenney/ui-pack/font/Kenney Future.ttf")

const MIN_FREQ := 88
const MAX_FREQ := 108
const EDGE_PAD := 20.0

@export var stations: Array[float] = [93.7, 99.1, 105.5]
@export var needle_freq: float = 93.7:
	set(value):
		needle_freq = clampf(value, MIN_FREQ, MAX_FREQ)
		queue_redraw()

var _needle_tween: Tween

func _ready() -> void:
	queue_redraw()

func set_frequency(freq: float, animate: bool = true) -> void:
	if _needle_tween:
		_needle_tween.kill()
	if animate:
		_needle_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_needle_tween.tween_property(self, "needle_freq", freq, .35)
	else:
		needle_freq = freq

func _freq_to_x(freq: float) -> float:
	return EDGE_PAD + ((freq - MIN_FREQ) / (MAX_FREQ - MIN_FREQ)) * maxf(size.x - EDGE_PAD * 2.0, 0.0)

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 0:
		return
	
	draw_rect(Rect2(Vector2.ZERO, size), Color("#11141c"))
	
	var font := LABEL_FONT
	for i in range(41):
		var f := MIN_FREQ + i * 0.5
		var x := _freq_to_x(f)
		var is_major := fmod(f, 2) == 0
		var is_mid := not is_major and is_equal_approx(f, round(f))
		
		var tick_h := 20 if is_major else (12 if is_mid else 7)
		var tick_col := Color("#9aa3ba") if is_major else Color("#4a5268")
		draw_line(Vector2(x, h - tick_h), Vector2(x, h), tick_col, 2.0 if is_major else 1.0)
		
		if is_major:
			var label := str(int(f))
			draw_string(font, Vector2(x - 18, h - 26), label, HORIZONTAL_ALIGNMENT_CENTER, 36, 12, Color("#cfd6e6"))
			
	for s in stations:
		var sx := _freq_to_x(s)
		draw_circle(Vector2(sx, 12.0), 4.5, Color("#ffcc00"))
	
	var nx := _freq_to_x(needle_freq)
	draw_line(Vector2(nx, 3), Vector2(nx, h - 3), Color("#ee2747"), 3.5)
	
	draw_rect(Rect2(Vector2.ZERO, size), Color("#3c4358"), false, 2.5)
