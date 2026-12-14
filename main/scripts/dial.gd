extends Control

const MIN_FREQ := 88
const MAX_FREQ := 108

@export var stations: Array[float] = [93.7, 99.1, 105.5]
@export var needle_freq: float = 93.7:
	set(value):
		needle_freq = clampf(value, MIN_FREQ, MAX_FREQ)
		queue_redraw()

var _needle_tween: Tween

func _ready() -> void:
	custom_minimum_size = Vector2(0, 90)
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
	return ((freq - MIN_FREQ) / (MAX_FREQ - MIN_FREQ)) * size.x

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 0:
		return
	
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.08, 0.1, 0.9))
	
	var font := ThemeDB.fallback_font
	for i in range(41):
		var f := MIN_FREQ + i * 0.5
		var x := (i / 40) * w
		var is_major := fmod(f, 2) == 0
		var is_mid := not is_major and is_equal_approx(f, round(f))
		
		var tick_h := 24 if is_major else(16 if is_mid else 10)
		var tick_col := Color(.85, .85, .85) if is_major else Color(.45, .45, .5)
		draw_line(Vector2(x, h - tick_h), Vector2(x, h), tick_col, 2 if is_major else 1)
		
		if is_major:
			var label := str(int(f))
			draw_string(font, Vector2(x - 10, h -32), label, HORIZONTAL_ALIGNMENT_CENTER, -1, 14, Color(0.75, .75, 0.8))
	
	for s in stations:
		var sx := _freq_to_x(needle_freq)
		draw_circle(Vector2(sx, 16), 4, Color(.95, .6, .2))
	
	var nx := _freq_to_x(needle_freq)
	draw_line(Vector2(nx, 4), Vector2(nx, h), Color(1, .25, .25), 3)
