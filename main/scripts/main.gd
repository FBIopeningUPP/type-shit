extends Control

const SCREENS := {
	"tune": preload("res://scenes/screens/tune_screen.tscn"),
	"game": preload("res://scenes/screens/game_screen.tscn"),
	"results": preload("res://scenes/screens/result_screen.tscn"),
	"editor": preload("res://scenes/editor/editor_screen.tscn")
}

@onready var screen_container: Control = %ScreenContainer
var current_screen: Control = null

func _ready() -> void:
	show_screen("tune")
	%TopBar.settings_pressed.connect(func(): %SettingsModal.toggle())

func show_screen(screen_name: String) -> void:
	if not SCREENS.has(screen_name):
		push_error("unknown screen: " + screen_name)
		return
	
	if current_screen:
		screen_container.remove_child(current_screen)
		current_screen.queue_free()
	
	current_screen = SCREENS[screen_name].instantiate()
	screen_container.add_child(current_screen)
	%TopBar.set_frequency(GameState.selected_freq)
	%TopBar.set_status("OFF AIR" if screen_name == "results" else "ON AIR")
	
	if current_screen.has_signal("change_screen"):
		current_screen.change_screen.connect(show_screen)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: show_screen("tune")
			KEY_2: show_screen("game")
			KEY_F1: show_screen("editor")
			KEY_3: show_screen("results")

func set_crt_static(signal_pct: float) -> void:
	var mat := %CrtRect.material as ShaderMaterial
	if mat:
		var alpha = lerpf(0.22, 0.06, clampf(signal_pct / 100, 0, 1))
		mat.set_shader_parameter("scanline_alpha", alpha)
	if %TopBar.has_method("set_signal_pct"):
		%TopBar.set_signal_pct(int(signal_pct))
