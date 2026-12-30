extends PanelContainer

signal settings_pressed

@onready var dial: Control = %Dial
@onready var status_badge: PanelContainer = %StatusBadge
@onready var status_label: Label = %StatusBadge/Label
@onready var signal_label: Label = %SignalLabel

func _ready() -> void:
	%BtnSettings.pressed.connect(func(): settings_pressed.emit())
	set_frequency(GameState.selected_freq, false)

func set_frequency(freq: float, animate: bool = true) -> void:
	dial.set_frequency(freq, animate)

func set_status(text: String, _color: Color = Color.WHITE) -> void:
	status_label.text = text
	status_badge.modulate = Color.WHITE if text == "ON AIR" else Color(0.66, 0.62, 0.56, 0.95)

func set_signal_pct(pct: int) -> void:
	signal_label.text = "SIGNAL %d%% · STEREO" % clampi(pct, 0, 100)
