class_name RetroWindowFrame
extends Control

## Windows 98-style retro window frame housing tactical displays (e.g. WireframeAreaDisplay, TargetAcquisitionDisplay).
## Features authentic beveled borders, configurable titlebar with decorative
## [ _ ] [ □ ] [ ✕ ] buttons, status bar, and smooth popup / minimize animations.
## Supports sequential shape cycling when hosting a WireframeAreaDisplay.

signal window_minimized()
signal window_restored()

@export var content_scene: PackedScene = preload("res://scenes/wireframe_area_display.tscn")
@export var titlebar_color: Color = Color(0.0, 0.0, 0.5, 1.0)
@export var icon_text: String = "[#]"
@export var icon_color: Color = Color(0.2, 0.95, 1.0, 1.0)
@export var default_title: String = "RADAR.EXE - [20FT CUBE]"
@export var default_status: String = "GEO: 20-FT CUBE // ORIGIN: POINT // 5-FT GRID"

@onready var title_bar: ColorRect = %TitleBar
@onready var icon_label: Label = %IconLabel
@onready var title_label: Label = %TitleLabel
@onready var status_label: Label = %StatusLabel
@onready var content_sunken_panel: PanelContainer = %ContentSunkenPanel

var content_instance: Control = null
var wireframe_display: WireframeAreaDisplay = null
var target_display: TargetAcquisitionDisplay = null

# Visual-only window buttons (styled for classic Win98 look)
@onready var btn_min: Button = %BtnMin
@onready var btn_max: Button = %BtnMax
@onready var btn_close: Button = %BtnClose

var is_minimized: bool = false
var open_rect: Rect2 = Rect2(140, 50, 340, 260)
var dock_rect: Rect2 = Rect2(140, 360, 180, 28)

var shape_sequence: Array[String] = []
var shape_cycle_index: int = 0
var current_size_ft: int = 20
var current_origin: String = "point"

var _tween: Tween = null
var _cycle_timer_node: Timer = null
var _auto_minimize_timer_node: Timer = null

func _ready() -> void:
	_apply_window_chrome()
	_mount_content_scene()
	if not Engine.is_editor_hint():
		mouse_filter = Control.MOUSE_FILTER_PASS
		if btn_min: btn_min.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if btn_max: btn_max.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if btn_close: btn_close.mouse_filter = Control.MOUSE_FILTER_IGNORE
		
		# Dedicated child timer for shape cycling — avoids leaked SceneTreeTimer closures
		_cycle_timer_node = Timer.new()
		_cycle_timer_node.name = "ShapeCycleTimer"
		_cycle_timer_node.wait_time = 2.4
		_cycle_timer_node.one_shot = false
		_cycle_timer_node.autostart = false
		_cycle_timer_node.timeout.connect(_on_cycle_timer_timeout)
		add_child(_cycle_timer_node)
		
		# Dedicated child timer for auto-minimize
		_auto_minimize_timer_node = Timer.new()
		_auto_minimize_timer_node.name = "AutoMinimizeTimer"
		_auto_minimize_timer_node.one_shot = true
		_auto_minimize_timer_node.autostart = false
		_auto_minimize_timer_node.timeout.connect(func() -> void:
			if not is_minimized and visible:
				minimize_window()
		)
		add_child(_auto_minimize_timer_node)
		
		visibility_changed.connect(_on_visibility_changed)

func _exit_tree() -> void:
	_stop_shape_cycling()

func _on_visibility_changed() -> void:
	if not visible:
		_stop_shape_cycling()
	elif shape_sequence.size() > 1 and not is_minimized:
		_start_shape_cycling()

func _apply_window_chrome() -> void:
	if title_bar:
		title_bar.color = titlebar_color
	if icon_label:
		icon_label.text = icon_text
		icon_label.add_theme_color_override("font_color", icon_color)
	if title_label and default_title != "":
		title_label.text = default_title
	if status_label and default_status != "":
		status_label.text = default_status

func _mount_content_scene() -> void:
	if not content_sunken_panel or content_scene == null:
		return
	var inst := content_scene.instantiate() as Control
	if not inst:
		return
	content_instance = inst
	content_sunken_panel.add_child(inst)
	wireframe_display = inst as WireframeAreaDisplay
	target_display = inst as TargetAcquisitionDisplay

func set_target_data(target_text: String, range_text: String = "30ft") -> void:
	if target_display:
		target_display.set_target_data(target_text, range_text)
	var parsed: Dictionary = TargetAcquisitionDisplay.parse_target_specification(target_text, range_text)
	var count: int = int(parsed.get("count", 1))
	var is_self: bool = bool(parsed.get("is_self", false))
	var range_val: int = int(parsed.get("range_ft", 30))
	var filter_str: String = str(parsed.get("filter", "CREATURE"))
	if title_label:
		if is_self:
			title_label.text = "ACQUIRE.EXE - [SELF // HOST LINK]"
		elif count == 1:
			title_label.text = "ACQUIRE.EXE - [1 TARGET // %dFT]" % range_val
		else:
			title_label.text = "ACQUIRE.EXE - [%d TARGETS // %dFT]" % [count, range_val]
	if status_label:
		if is_self:
			status_label.text = "TARGET: INTERNAL // SYSTEM DEFENSE: ACTIVE"
		elif count == 1:
			status_label.text = "TARGET: 1 [%s] // IFF: HOSTILE // %dFT" % [filter_str, range_val]
		else:
			status_label.text = "TARGETS: %d [%s] // IFF: MULTI-LOCK // %dFT" % [count, filter_str, range_val]

func set_shape(shape_type: String, size_ft: int = 20, origin_type: String = "point") -> void:
	set_shape_sequence([shape_type], size_ft, origin_type)

func set_shape_sequence(shapes: Array[String], size_ft: int = 20, origin_type: String = "point") -> void:
	_stop_shape_cycling()
	shape_sequence.clear()
	
	# Filter and sanitize shape names
	for s in shapes:
		var s_clean := s.strip_edges().to_lower()
		if s_clean != "" and not shape_sequence.has(s_clean):
			shape_sequence.append(s_clean)
			
	if shape_sequence.is_empty():
		shape_sequence.append("cube")
		
	current_size_ft = maxi(5, size_ft)
	current_origin = origin_type.to_lower()
	shape_cycle_index = 0
	
	_render_current_cycle_shape()
	
	# If multiple options exist and window is active, start sequential cycle
	if shape_sequence.size() > 1 and visible and not is_minimized:
		_start_shape_cycling()

func _render_current_cycle_shape() -> void:
	if shape_sequence.is_empty():
		return
		
	var active_sh: String = shape_sequence[shape_cycle_index]
	var total_opts: int = shape_sequence.size()
	var is_reticle: bool = (active_sh == "reticle")
	
	if title_label:
		if is_reticle:
			title_label.text = "RADAR.EXE - [DIRECT TARGET]"
		elif total_opts > 1:
			title_label.text = "RADAR.EXE - [%d-FT %s] (%d/%d)" % [
				current_size_ft, active_sh.to_upper(), shape_cycle_index + 1, total_opts
			]
		else:
			title_label.text = "RADAR.EXE - [%d-FT %s]" % [current_size_ft, active_sh.to_upper()]
			
	if status_label:
		if is_reticle:
			status_label.text = "TARGET: DIRECT VECTOR // NO AOE DISPERSION"
		elif total_opts > 1:
			status_label.text = "OPTION %d/%d: %s // 5-FT GRID // CYCLING..." % [
				shape_cycle_index + 1, total_opts, active_sh.to_upper()
			]
		else:
			status_label.text = "GEO: %s // ORIGIN: %s // 5-FT GRID" % [
				active_sh.to_upper(), current_origin.to_upper()
			]
			
	if wireframe_display:
		wireframe_display.set_shape(active_sh, current_size_ft, current_origin)

func _on_cycle_timer_timeout() -> void:
	if shape_sequence.size() <= 1 or not visible or is_minimized:
		_stop_shape_cycling()
		return
	shape_cycle_index = (shape_cycle_index + 1) % shape_sequence.size()
	_render_current_cycle_shape()

func _start_shape_cycling() -> void:
	if shape_sequence.size() <= 1:
		return
	if _cycle_timer_node:
		_cycle_timer_node.start(2.4)

func _stop_shape_cycling() -> void:
	if _cycle_timer_node and _cycle_timer_node.is_inside_tree():
		_cycle_timer_node.stop()

func popup_window(duration: float = 4.5, target_pos: Vector2 = Vector2(-1, -1)) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	if _auto_minimize_timer_node:
		_auto_minimize_timer_node.stop()
		
	is_minimized = false
	visible = true
	
	if target_pos.x >= 0:
		open_rect.position = target_pos
		
	# Start centered/scaled down slightly, then expand with retro snap
	position = open_rect.position + open_rect.size * 0.1
	size = open_rect.size * 0.8
	modulate.a = 0.0
	
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(self, "position", open_rect.position, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "size", open_rect.size, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "modulate:a", 1.0, 0.15)
	
	if shape_sequence.size() > 1:
		_start_shape_cycling()
		
	if duration > 0.0 and _auto_minimize_timer_node:
		_auto_minimize_timer_node.start(duration)

func minimize_window(target_dock_rect: Rect2 = Rect2()) -> void:
	if target_dock_rect.size.x > 0:
		dock_rect = target_dock_rect
		
	if _tween and _tween.is_valid():
		_tween.kill()
	if _auto_minimize_timer_node:
		_auto_minimize_timer_node.stop()
		
	_stop_shape_cycling()
	is_minimized = true
	
	# Smooth squash & translate towards the bottom dock
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(self, "position", dock_rect.position, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "size", dock_rect.size, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	
	_tween.chain().tween_callback(func() -> void:
		visible = false
		window_minimized.emit()
	)

func restore_window() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	if _auto_minimize_timer_node:
		_auto_minimize_timer_node.stop()
		
	is_minimized = false
	visible = true
	
	# Emerge from the dock
	position = dock_rect.position
	size = dock_rect.size
	modulate.a = 0.0
	
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(self, "position", open_rect.position, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "size", open_rect.size, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "modulate:a", 1.0, 0.25)
	
	if shape_sequence.size() > 1:
		_start_shape_cycling()
		
	_tween.chain().tween_callback(func() -> void:
		window_restored.emit()
	)
