class_name MainApp
extends Node

@export var stream_view_scene: PackedScene = preload("res://scenes/stream_view.tscn")
@export var control_panel_scene: PackedScene = preload("res://scenes/control_panel.tscn")

var control_window: Window = null

func _ready() -> void:
	# Configure primary window (Stream Viewport)
	var main_window := get_window()
	main_window.title = "P-47CH Visualizer (Stream Display)"
	
	# Instantiate StreamView into main window
	var stream_view := stream_view_scene.instantiate() as Control
	stream_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(stream_view)
	
	# Attach microphone input monitor for voice-reactive CRT mouth
	var mic_monitor := MicInputMonitor.new()
	mic_monitor.name = "MicInputMonitor"
	add_child(mic_monitor)
	
	# Spawn secondary OS window for Control Panel
	_spawn_control_window()

func _spawn_control_window() -> void:
	control_window = Window.new()
	control_window.title = "P-47CH Control Deck"
	control_window.size = Vector2i(540, 960)
	control_window.min_size = Vector2i(460, 600)
	
	# Position to the right of the main window or next to it
	var main_win := get_window()
	var main_pos := main_win.position
	var main_size := main_win.size
	control_window.position = main_pos + Vector2i(main_size.x + 16, 0)
	
	control_window.transient = false
	control_window.exclusive = false
	control_window.unresizable = false
	
	var control_panel := control_panel_scene.instantiate() as Control
	control_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	control_window.add_child(control_panel)
	
	add_child(control_window)
	
	control_window.close_requested.connect(func() -> void:
		control_window.hide()
	)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_pressed() and not event.echo:
		match event.keycode:
			KEY_F1:
				if control_window:
					control_window.visible = not control_window.visible
			KEY_F2:
				StateManager.toggle_screen_mode()
			KEY_F3:
				StateManager.set_screen_mode(&"hyperpad")
			KEY_F4:
				StateManager.break_concentration()
			KEY_1, KEY_KP_1:
				StateManager.set_expression(&"neutral", 0.0)
			KEY_2, KEY_KP_2:
				StateManager.set_expression(&"happy", 0.0)
			KEY_3, KEY_KP_3:
				StateManager.set_expression(&"skeptical", 0.0)
			KEY_4, KEY_KP_4:
				StateManager.set_expression(&"combat", 0.0)
			KEY_5, KEY_KP_5:
				StateManager.set_expression(&"glitch", 0.0)
			KEY_6, KEY_KP_6:
				StateManager.set_expression(&"offline", 0.0)
