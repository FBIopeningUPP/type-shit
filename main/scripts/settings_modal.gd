extends PanelContainer
const CLICK_INTERVAL := 0.5

var _calibrating: bool = false
var _cal_taps: Array[float] = []
var _cal_start_ms: int = 0
var _measured_offset_ms: float = 0

func open() -> void:
	%ScrollSpeedSlider.value = GameState.scroll_speed
	%MusicVolSlider.value = GameState.music_volume
	%SfxVolSlider.value = GameState.sfx_volume
	_measured_offset_ms = GameState.audio_offset_ms
	_update_labels()
	visible = true

func toggle() -> void:
	if visible:
		close()
	else:
		open()

func close() -> void:
	visible = false
	_calibrating = false

func _ready() -> void:
	%BtnClose.pressed.connect(close)
	%BtnApply.pressed.connect(func():
		GameState.audio_offset_ms = _measured_offset_ms
		GameState.save_settings()
		_calibrating = false
		visible = false
	)
	%BtnReset.pressed.connect(func():
		GameState.scroll_speed = 650
		GameState.music_volume = 85
		GameState.sfx_volume = 85
		GameState.audio_offset_ms = 0
		GameState.apply_keybinds("DFJK")
		GameState.apply_audio_volume()
		open()
	)
	%ScrollSpeedSlider.value_changed.connect(func(v: float): GameState.scroll_speed = v; _update_labels())
	%MusicVolSlider.value_changed.connect(func(v: float): GameState.music_volume = v; GameState.apply_audio_volume(); _update_labels())
	%SfxVolSlider.value_changed.connect(func(v: float): GameState.sfx_volume = v; GameState.apply_audio_volume(); _update_labels())
	%BtnPresetDFJK.pressed.connect(func(): GameState.apply_keybinds("DFJK"))
	%BtnPresetAS.pressed.connect(func(): GameState.apply_keybinds("AS;'"))
	%BtnPresetZX.pressed.connect(func(): GameState.apply_keybinds("ZX,."))
	%BtnCalTap.pressed.connect(_start_calibration)

func _update_labels() -> void:
	%ScrollSpeedValue.text = "%d px/s" % int(GameState.scroll_speed)
	%MusicVolValue.text = "%d%%" % int(GameState.music_volume)
	%SfxVolValue.text = "%d%%" % int(GameState.sfx_volume)
	%CalOffsetLabel.text = "OFFSET %+d ms" % int(_measured_offset_ms)

func _start_calibration() -> void:
	_calibrating = true
	_cal_taps.clear()
	_cal_start_ms = Time.get_ticks_msec()
	%BtnCalTap.text = "TAP (0/8)"
	for i in range(8):
		get_tree().create_timer(i * CLICK_INTERVAL).timeout.connect(func():
			if _calibrating:
				Conductor.play_hit_sfx(0)
		)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		close()

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _calibrating:
		return
	if event.is_action_pressed("lane_0"):
		var tap_t := (Time.get_ticks_msec() - _cal_start_ms) / 1000.0
		var nearest := roundf(tap_t / CLICK_INTERVAL) * CLICK_INTERVAL
		_cal_taps.append((tap_t - nearest) * 1000.0)
		%BtnCalTap.text = "TAP (%d/8)" % _cal_taps.size()
		if _cal_taps.size() >= 8:
			var sum := 0.0
			for i in range(2, 8):
				sum += _cal_taps[i]
			_measured_offset_ms = snappedf(clampf(sum / 6.0, -200, 200), 5)
			_calibrating = false
			%BtnCalTap.text = "TEST"
			_update_labels()
			Conductor.play_hit_sfx(2)
