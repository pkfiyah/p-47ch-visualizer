class_name TickerLabel
extends Control

## Horizontal Ticker Label for Retro CRT / Cyberpunk Dashboards
## Smoothly scrolls overflowing text horizontally in a continuous wrap-around marquee.
## When text reaches the end, it wraps around seamlessly from the right with a clean gap.
## Text that fits inside the container width remains completely static with zero overhead.

@export var text: String = "":
	set(val):
		text = val
		if _label:
			_label.text = val
		if _label_clone:
			_label_clone.text = val
		if _is_ready:
			_update_ticker()

@export var font_color: Color = Color(0.85, 0.85, 0.85, 1.0):
	set(val):
		font_color = val
		if _label:
			_label.add_theme_color_override("font_color", val)
		if _label_clone:
			_label_clone.add_theme_color_override("font_color", val)

@export var font_size: int = 11:
	set(val):
		font_size = val
		if _label:
			_label.add_theme_font_size_override("font_size", val)
		if _label_clone:
			_label_clone.add_theme_font_size_override("font_size", val)
		if _is_ready:
			_update_ticker()

@export var scroll_speed: float = 26.0   ## Pixels per second during scroll
@export var pause_at_start: float = 1.8  ## Seconds to pause when text aligns at origin before scrolling
@export var wrap_gap: float = 40.0       ## Blank pixel gap between text end and wrapped repeat
@export var start_delay: float = 0.0     ## Initial offset stagger before first cycle

const FONT_IBM_CONV: Font = preload("res://fonts/Ac437_IBM_Conv.ttf")

var _label: Label = null
var _label_clone: Label = null
var _tween: Tween = null
var _is_ready: bool = false
var _cycle_distance: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	custom_minimum_size.y = maxf(custom_minimum_size.y, 14.0)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	
	_label = _create_or_configure_label("Label")
	_label_clone = _create_or_configure_label("LabelClone")
	_label_clone.visible = false
	
	_is_ready = true
	resized.connect(_update_ticker)
	
	_schedule_initial_ticker()

func _create_or_configure_label(lbl_name: String) -> Label:
	var lbl: Label = find_child(lbl_name, false, false) as Label
	if not lbl:
		lbl = Label.new()
		lbl.name = lbl_name
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if FONT_IBM_CONV:
			lbl.add_theme_font_override("font", FONT_IBM_CONV)
		add_child(lbl)
		
	lbl.text = text
	lbl.add_theme_color_override("font_color", font_color)
	lbl.add_theme_font_size_override("font_size", font_size)
	return lbl

func _schedule_initial_ticker() -> void:
	await get_tree().process_frame
	if start_delay > 0.0:
		await get_tree().create_timer(start_delay).timeout
	_update_ticker()

func _exit_tree() -> void:
	_kill_tween()

func _kill_tween() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
		_tween = null

func _get_text_pixel_width() -> float:
	if not _label:
		return 0.0
	var font := _label.get_theme_font("font")
	var fsize := _label.get_theme_font_size("font_size")
	if font:
		return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	return _label.get_minimum_size().x

func _set_scroll_offset(offset: float) -> void:
	if not _label or not _label_clone:
		return
	_label.position.x = -offset
	_label_clone.position.x = _cycle_distance - offset

func _update_ticker() -> void:
	if not _is_ready or not is_inside_tree() or not _label or not _label_clone:
		return
		
	_kill_tween()
	_label.position.x = 0.0
	_label_clone.position.x = 0.0
	_label_clone.visible = false
	
	var container_width: float = size.x
	if container_width <= 4.0:
		return
		
	var text_width: float = _get_text_pixel_width()
	var overflow: float = text_width - container_width
	
	if overflow <= 2.0:
		# Text fits inside container without clipping; keep static
		return
		
	# Overflowing text: configure continuous wrap-around marquee
	_cycle_distance = text_width + wrap_gap
	_label_clone.visible = true
	_set_scroll_offset(0.0)
	
	var scroll_time: float = _cycle_distance / scroll_speed
	
	_tween = create_tween().set_loops()
	if pause_at_start > 0.0:
		_tween.tween_interval(pause_at_start)
	_tween.tween_method(_set_scroll_offset, 0.0, _cycle_distance, scroll_time).set_trans(Tween.TRANS_LINEAR)
	_tween.tween_callback(func() -> void: _set_scroll_offset(0.0))
