extends PanelContainer

const CLICK_GAP := 0.5

var _calibrating := false
var _taps: Array[float] = []
var _cal_start_ms := 0
var _offset_ms := 0.0

func open() -> void:
	%ScrollSpeedSlider.value = GameState.scroll_speed
	%MusicVolSlider.value = GameState.music_volume
	%SfxVolSlider.value = GameState.sfx_volume
	_offset_ms = GameState.audio_offset_ms
	_sync_labels()
	visible = true

func toggle() -> void:
	close() if visible else open()

func close() -> void:
	visible = false
	_calibrating = false

func _ready() -> void:
	%BtnClose.pressed.connect(close)
	%BtnApply.pressed.connect(func():
		GameState.audio_offset_ms = _offset_ms
		GameState.save_settings()
		close()
	)
	%BtnReset.pressed.connect(func():
		GameState.scroll_speed = 650.0
		GameState.music_volume = 85.0
		GameState.sfx_volume = 85.0
		GameState.audio_offset_ms = 0.0
		GameState.apply_keybinds("DFJK")
		GameState.apply_audio_volume()
		open()
	)
	%ScrollSpeedSlider.value_changed.connect(func(v: float): GameState.scroll_speed = v; _sync_labels())
	%MusicVolSlider.value_changed.connect(func(v: float): GameState.music_volume = v; GameState.apply_audio_volume(); _sync_labels())
	%SfxVolSlider.value_changed.connect(func(v: float): GameState.sfx_volume = v; GameState.apply_audio_volume(); _sync_labels())

	var presets := {%BtnPresetDFJK: "DFJK", %BtnPresetAS: "AS;'", %BtnPresetZX: "ZX,."}
	for btn: Button in presets.keys():
		var code: String = presets[btn]
		btn.pressed.connect(func(): GameState.apply_keybinds(code))
	%BtnCalTap.pressed.connect(_start_cal)

func _sync_labels() -> void:
	%ScrollSpeedValue.text = "%d px/s" % int(GameState.scroll_speed)
	%MusicVolValue.text = "%d%%" % int(GameState.music_volume)
	%SfxVolValue.text = "%d%%" % int(GameState.sfx_volume)
	%CalOffsetLabel.text = "OFFSET %+d ms" % int(_offset_ms)

func _start_cal() -> void:
	_calibrating = true
	_taps.clear()
	_cal_start_ms = Time.get_ticks_msec()
	%BtnCalTap.text = "TAP (0/8)"
	for i in range(8):
		get_tree().create_timer(i * CLICK_GAP).timeout.connect(func():
			if _calibrating:
				Conductor.play_hit_sfx(0)
		)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		close()

func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _calibrating or not event.is_action_pressed("lane_0"):
		return
	var tap_t := (Time.get_ticks_msec() - _cal_start_ms) / 1000.0
	_taps.append((tap_t - roundf(tap_t / CLICK_GAP) * CLICK_GAP) * 1000.0)
	%BtnCalTap.text = "TAP (%d/8)" % _taps.size()
	if _taps.size() >= 8:
		var total := 0.0
		for i in range(2, 8):
			total += _taps[i]
		_offset_ms = snappedf(clampf(total / 6.0, -200.0, 200.0), 5.0)
		_calibrating = false
		%BtnCalTap.text = "TEST"
		_sync_labels()
		Conductor.play_hit_sfx(2)
