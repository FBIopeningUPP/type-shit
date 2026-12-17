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

func set_status(text: String, color: Color = Color("#ff3b3b")) -> void:
	status_label.text = text
	status_badge.modulate = color

func set_signal_pct(pct: int) -> void:
	signal_label.text = "SIGNAL %d%%  *  STEREO" % pct
