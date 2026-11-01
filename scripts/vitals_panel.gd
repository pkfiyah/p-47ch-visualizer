class_name VitalsPanel
extends Control

@onready var hp_bar: ProgressBar = %HpBar
@onready var hp_label: Label = %HpLabel
@onready var temp_hp_label: Label = %TempHpLabel

@onready var badge_mage_armor: Label = %BadgeMageArmor
@onready var badge_concentration: Label = %BadgeConcentration
@onready var badge_overclocked: Label = %BadgeOverclocked
@onready var badge_glitched: Label = %BadgeGlitched
@onready var badge_stunned: Label = %BadgeStunned

var _current_hp: int = 32
var _max_hp: int = 32
var _temp_hp: int = 0
var _pulse_timer: float = 0.0

func _ready() -> void:
	if not Engine.is_editor_hint():
		StateManager.hp_changed.connect(_on_hp_changed)
		StateManager.condition_toggled.connect(_on_condition_toggled)
		StateManager.state_reloaded.connect(_refresh_all)
		_refresh_all()

func _process(delta: float) -> void:
	_pulse_timer += delta
	# Subtle warning pulse for critical condition or 0 HP
	if _current_hp <= 8 and _current_hp > 0:
		var alpha: float = (sin(_pulse_timer * 8.0) * 0.3) + 0.7
		hp_label.modulate.a = alpha
	else:
		hp_label.modulate.a = 1.0

func _refresh_all() -> void:
	var vitals: Dictionary = StateManager.state.get("vitals", {})
	_on_hp_changed(
		int(vitals.get("current_hp", 32)),
		int(vitals.get("max_hp", 32)),
		int(vitals.get("temp_hp", 0))
	)
	var conditions: Dictionary = StateManager.state.get("conditions", {})
	for cond in conditions.keys():
		_on_condition_toggled(StringName(cond), type_convert(conditions[cond], TYPE_BOOL))

func _on_hp_changed(current: int, max_hp: int, temp_hp: int) -> void:
	_current_hp = current
	_max_hp = max_hp
	_temp_hp = temp_hp
	
	if hp_bar:
		hp_bar.max_value = max_hp
		hp_bar.value = current
		_update_hp_bar_color(float(current) / float(maxi(1, max_hp)))
		
	if hp_label:
		hp_label.text = "%d / %d HP" % [current, max_hp]
		
	if temp_hp_label:
		if temp_hp > 0:
			temp_hp_label.text = "[+%d TEMP SHIELD]" % temp_hp
			temp_hp_label.visible = true
		else:
			temp_hp_label.visible = false

func _update_hp_bar_color(ratio: float) -> void:
	var color := Color(0.0, 0.95, 0.6, 1.0) # Healthy Green/Cyan
	if ratio <= 0.0:
		color = Color(0.4, 0.1, 0.1, 1.0) # Offline
	elif ratio <= 0.25:
		color = Color(1.0, 0.2, 0.2, 1.0) # Danger Red
	elif ratio <= 0.5:
		color = Color(1.0, 0.75, 0.1, 1.0) # Warning Amber
		
	hp_bar.modulate = color

func _on_condition_toggled(cond_name: StringName, active: bool) -> void:
	var badge: Label = null
	match cond_name:
		&"mage_armor":
			badge = badge_mage_armor
		&"concentrating":
			badge = badge_concentration
		&"overclocked":
			badge = badge_overclocked
		&"glitched":
			badge = badge_glitched
		&"stunned":
			badge = badge_stunned
			
	if badge:
		if active:
			badge.add_theme_color_override("font_color", Color(1.0, 0.9, 0.2, 1.0))
			badge.modulate.a = 1.0
		else:
			badge.add_theme_color_override("font_color", Color(0.3, 0.35, 0.4, 0.4))
			badge.modulate.a = 0.4
