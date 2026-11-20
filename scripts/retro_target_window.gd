class_name RetroTargetWindow
extends Control

## Windows 98-style retro window frame housing the 2D Tactical Target Acquisition Radar.
## Features authentic beveled borders, classic navy titlebar with decorative
## [ _ ] [ □ ] [ ✕ ] buttons, status bar, and smooth popup / minimize animations.

signal window_minimized()
signal window_restored()

@onready var title_label: Label = %TitleLabel
@onready var status_label: Label = %StatusLabel
@onready var target_display: TargetAcquisitionDisplay = %TargetAcquisitionDisplay

# Visual-only window buttons (styled for classic Win98 look)
@onready var btn_min: Button = %BtnMin
@onready var btn_max: Button = %BtnMax
@onready var btn_close: Button = %BtnClose

var is_minimized: bool = false
var open_rect: Rect2 = Rect2(20, 20, 340, 260)
var dock_rect: Rect2 = Rect2(20, 360, 180, 28)

var current_target_str: String = ""
var current_range_str: String = ""

var _tween: Tween = null
var _auto_minimize_timer_node: Timer = null

func _ready() -> void:
	if not Engine.is_editor_hint():
		mouse_filter = Control.MOUSE_FILTER_PASS
		if btn_min: btn_min.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if btn_max: btn_max.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if btn_close: btn_close.mouse_filter = Control.MOUSE_FILTER_IGNORE
		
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

func set_target_data(target_text: String, range_text: String = "30ft") -> void:
	current_target_str = target_text
	current_range_str = range_text
	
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
	
	if duration > 0.0 and _auto_minimize_timer_node:
		_auto_minimize_timer_node.start(duration)

func minimize_window(target_dock_rect: Rect2 = Rect2()) -> void:
	if target_dock_rect.size.x > 0:
		dock_rect = target_dock_rect
		
	if _tween and _tween.is_valid():
		_tween.kill()
	if _auto_minimize_timer_node:
		_auto_minimize_timer_node.stop()
		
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
	
	_tween.chain().tween_callback(func() -> void:
		window_restored.emit()
	)
