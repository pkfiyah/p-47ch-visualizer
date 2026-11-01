class_name HardDriveArray
extends Control

@onready var bay1_leds: HBoxContainer = %Bay1Leds
@onready var bay2_leds: HBoxContainer = %Bay2Leds
@onready var bay3_leds: HBoxContainer = %Bay3Leds

@onready var bay1_rw_led: ColorRect = %Bay1RwLed
@onready var bay2_rw_led: ColorRect = %Bay2RwLed
@onready var bay3_rw_led: ColorRect = %Bay3RwLed

@onready var bay1_count_label: Label = %Bay1CountLabel
@onready var bay2_count_label: Label = %Bay2CountLabel
@onready var bay3_count_label: Label = %Bay3CountLabel

# Palette for drive slot levels
const COLOR_LVL1: Color = Color(0.0, 0.95, 1.0, 1.0) # Cyan
const COLOR_LVL2: Color = Color(1.0, 0.75, 0.1, 1.0) # Amber
const COLOR_LVL3: Color = Color(1.0, 0.05, 0.55, 1.0) # Magenta/Neon Pink
const COLOR_OFF: Color = Color(0.12, 0.15, 0.18, 0.5)

var _flicker_timers: Dictionary = { 1: 0.0, 2: 0.0, 3: 0.0 }

func _ready() -> void:
	if not Engine.is_editor_hint():
		StateManager.spell_slot_changed.connect(_on_spell_slot_changed)
		StateManager.state_reloaded.connect(refresh_all_bays)
		refresh_all_bays()

func _process(delta: float) -> void:
	# Update R/W activity LED flickers
	for lvl in [1, 2, 3]:
		if _flicker_timers[lvl] > 0.0:
			_flicker_timers[lvl] -= delta
			var led: ColorRect = _get_rw_led(lvl)
			if led:
				led.color = Color(1.0, 1.0, 1.0, 1.0) if randf() > 0.3 else Color(0.1, 0.1, 0.1, 0.5)
		else:
			var led: ColorRect = _get_rw_led(lvl)
			if led:
				led.color = Color(0.1, 0.15, 0.15, 0.5)

func refresh_all_bays() -> void:
	var slots: Dictionary = StateManager.state.get("spell_slots", {})
	for lvl_key in ["1", "2", "3"]:
		var info: Dictionary = slots.get(lvl_key, {})
		var lvl: int = int(lvl_key)
		var cur: int = int(info.get("current", 0))
		var max_s: int = int(info.get("max", 0))
		_update_bay(lvl, cur, max_s)

func _on_spell_slot_changed(level: int, current: int, max_slots: int) -> void:
	_update_bay(level, current, max_slots)
	# Trigger R/W activity flicker
	_flicker_timers[level] = 0.6

func _update_bay(level: int, current: int, max_slots: int) -> void:
	var container := _get_led_container(level)
	var count_label := _get_count_label(level)
	var active_color := _get_color_for_level(level)
	
	if count_label:
		count_label.text = "%d / %d" % [current, max_slots]
		
	if container:
		# Ensure correct number of LED indicators exist
		while container.get_child_count() < max_slots:
			var led := ColorRect.new()
			led.custom_minimum_size = Vector2(22, 22)
			container.add_child(led)
			
		for i in range(container.get_child_count()):
			var led := container.get_child(i) as ColorRect
			if i < max_slots:
				led.visible = true
				if i < current:
					led.color = active_color
				else:
					led.color = COLOR_OFF
			else:
				led.visible = false

func _get_led_container(level: int) -> HBoxContainer:
	match level:
		1: return bay1_leds
		2: return bay2_leds
		3: return bay3_leds
	return null

func _get_rw_led(level: int) -> ColorRect:
	match level:
		1: return bay1_rw_led
		2: return bay2_rw_led
		3: return bay3_rw_led
	return null

func _get_count_label(level: int) -> Label:
	match level:
		1: return bay1_count_label
		2: return bay2_count_label
		3: return bay3_count_label
	return null

func _get_color_for_level(level: int) -> Color:
	match level:
		1: return COLOR_LVL1
		2: return COLOR_LVL2
		3: return COLOR_LVL3
	return COLOR_LVL1
