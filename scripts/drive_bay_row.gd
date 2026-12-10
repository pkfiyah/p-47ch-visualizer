class_name DriveBayRow
extends ColorRect

## Reusable mechanical drive bay row representing a spell slot level or resource pool.

const COLOR_OFF: Color = Color(0.12, 0.15, 0.18, 0.5)
const RW_IDLE_COLOR: Color = Color(0.1, 0.15, 0.15, 0.5)

@onready var drive_label: Label = %DriveLabel
@onready var sub_label: Label = %SubLabel
@onready var rw_led: ColorRect = %RwLed
@onready var leds_container: HBoxContainer = %LedsContainer
@onready var count_label: Label = %CountLabel

var active_color: Color = Color(0.0, 0.95, 1.0, 1.0)
var _flicker_timer: float = 0.0

func _process(delta: float) -> void:
	if not rw_led:
		return
	if _flicker_timer > 0.0:
		_flicker_timer -= delta
		rw_led.color = Color(1.0, 1.0, 1.0, 1.0) if randf() > 0.3 else Color(0.1, 0.1, 0.1, 0.5)
	else:
		rw_led.color = RW_IDLE_COLOR

func configure(title_text: String, subtitle_text: String, p_active_color: Color) -> void:
	active_color = p_active_color
	if drive_label:
		drive_label.text = title_text
		drive_label.add_theme_color_override("font_color", active_color)
	if sub_label:
		sub_label.text = subtitle_text

func update_slots(current: int, max_slots: int) -> void:
	if count_label:
		count_label.text = "%d / %d" % [current, max_slots]
	if not leds_container:
		return
	while leds_container.get_child_count() < max_slots:
		var led := ColorRect.new()
		led.custom_minimum_size = Vector2(22, 22)
		leds_container.add_child(led)
	for i in range(leds_container.get_child_count()):
		var led := leds_container.get_child(i) as ColorRect
		if not led:
			continue
		if i < max_slots:
			led.visible = true
			led.color = active_color if i < current else COLOR_OFF
		else:
			led.visible = false

func trigger_rw_flicker(duration: float = 0.6) -> void:
	_flicker_timer = duration
