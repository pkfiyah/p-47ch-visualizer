class_name VitalsPanel
extends Control

## Reusable CRT HUD overlay displaying core HP/Temp HP, concentration beacon,
## attuned magic item badges, and subsystem condition flags.

const CONDITION_LABELS: Dictionary = {
	&"mage_armor": "[MAGE ARM]",
	&"concentrating": "[CONC]",
	&"overclocked": "[OVERCLOCK]",
	&"glitched": "[GLITCHED]",
	&"stunned": "[STUNNED]"
}

@onready var hp_bar: ProgressBar = %HpBar
@onready var hp_label: Label = %HpLabel
@onready var temp_hp_label: Label = %TempHpLabel
@onready var flags_container: HBoxContainer = %BottomRightFlags
@onready var bottom_left_attuned: HBoxContainer = %BottomLeftAttuned
@onready var concentration_beacon: Control = %ConcentrationBeacon
@onready var conc_led: ColorRect = %ConcLed
@onready var conc_label: Label = %ConcLabel

var _current_hp: int = 32
var _pulse_timer: float = 0.0
var _is_concentrating: bool = false
var _conc_pulse_time: float = 0.0
var _condition_badges: Dictionary = {}

func _ready() -> void:
	_build_condition_badges()
	if not Engine.is_editor_hint():
		StateManager.hp_changed.connect(_on_hp_changed)
		StateManager.condition_toggled.connect(_on_condition_toggled)
		StateManager.concentration_changed.connect(_on_concentration_changed)
		StateManager.attuned_items_changed.connect(_refresh_attuned_badges)
		StateManager.state_reloaded.connect(_refresh_all)
		_refresh_all()

func _process(delta: float) -> void:
	_pulse_timer += delta
	if hp_label:
		if _current_hp <= 8 and _current_hp > 0:
			hp_label.modulate.a = (sin(_pulse_timer * 8.0) * 0.3) + 0.7
		else:
			hp_label.modulate.a = 1.0

	if _is_concentrating and concentration_beacon and concentration_beacon.visible:
		_conc_pulse_time += delta * 4.5
		var pulse_val: float = (sin(_conc_pulse_time) + 1.0) * 0.5
		if conc_led:
			conc_led.color = Color(1.0, 0.2 + pulse_val * 0.6, 0.4 + pulse_val * 0.5, 1.0)
		if conc_label:
			conc_label.modulate.a = 0.8 + pulse_val * 0.2

func _build_condition_badges() -> void:
	if not flags_container:
		return
	for child in flags_container.get_children():
		child.queue_free()
	_condition_badges.clear()
	for cond_key: StringName in CONDITION_LABELS.keys():
		var lbl := Label.new()
		lbl.text = str(CONDITION_LABELS[cond_key])
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", Color(0.3, 0.35, 0.4, 0.4))
		lbl.modulate.a = 0.35
		flags_container.add_child(lbl)
		_condition_badges[cond_key] = lbl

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
	_on_concentration_changed(bool(conditions.get("concentrating", false)), StateManager.active_concentration_spell)
	_refresh_attuned_badges()

func _on_hp_changed(current: int, max_hp: int, temp_hp: int) -> void:
	_current_hp = current
	if hp_bar:
		hp_bar.max_value = max_hp
		hp_bar.value = current
		_update_hp_bar_color(float(current) / float(maxi(1, max_hp)))
	if hp_label:
		hp_label.text = "CORE: %d / %d HP" % [current, max_hp]
	if temp_hp_label:
		if temp_hp > 0:
			temp_hp_label.text = "[+%d SHIELD]" % temp_hp
			temp_hp_label.visible = true
		else:
			temp_hp_label.visible = false

func _update_hp_bar_color(ratio: float) -> void:
	var color := Color(0.0, 0.95, 0.6, 1.0)
	if ratio <= 0.0:
		color = Color(0.4, 0.1, 0.1, 1.0)
	elif ratio <= 0.25:
		color = Color(1.0, 0.2, 0.2, 1.0)
	elif ratio <= 0.5:
		color = Color(1.0, 0.75, 0.1, 1.0)
	hp_bar.modulate = color

func _on_condition_toggled(cond_name: StringName, active: bool) -> void:
	var badge: Label = _condition_badges.get(cond_name) as Label
	if not badge:
		return
	if active:
		badge.add_theme_color_override("font_color", Color(1.0, 0.9, 0.2, 1.0))
		badge.modulate.a = 1.0
	else:
		badge.add_theme_color_override("font_color", Color(0.3, 0.35, 0.4, 0.4))
		badge.modulate.a = 0.35

func _on_concentration_changed(active: bool, spell_name: String) -> void:
	_is_concentrating = active
	if not concentration_beacon or not conc_label:
		return
	if active:
		concentration_beacon.visible = true
		var name_str := spell_name if spell_name != "" else "ACTIVE"
		conc_label.text = "(( • )) LINK LOCKED // [CONC: %s]" % name_str.to_upper()
		conc_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2, 1.0))
		if conc_led:
			conc_led.color = Color(1.0, 0.35, 0.65, 1.0)
	else:
		if concentration_beacon.visible:
			conc_label.text = "(( X )) SIGNAL LOST // CONCENTRATION SEVERED"
			conc_label.add_theme_color_override("font_color", Color(1.0, 0.2, 0.2, 1.0))
			if conc_led:
				conc_led.color = Color(1.0, 0.1, 0.1, 1.0)
			var tw := create_tween()
			tw.tween_interval(1.4)
			tw.tween_callback(func() -> void:
				if not _is_concentrating and concentration_beacon:
					concentration_beacon.visible = false
			)
		else:
			concentration_beacon.visible = false

func _refresh_attuned_badges() -> void:
	if not bottom_left_attuned:
		return
	for child in bottom_left_attuned.get_children():
		child.queue_free()
	for item_res: MagicItemData in StateManager.get_item_resources():
		var lbl := Label.new()
		lbl.text = item_res.short_label
		lbl.tooltip_text = "%s: %s" % [item_res.name, item_res.summary]
		lbl.add_theme_font_size_override("font_size", 13)
		if item_res.attuned:
			var active_col := Color(0.0, 0.95, 1.0, 1.0) if item_res.id == "arcane_grimoire" else Color(1.0, 0.78, 0.2, 1.0)
			lbl.add_theme_color_override("font_color", active_col)
			lbl.modulate.a = 1.0
		else:
			lbl.add_theme_color_override("font_color", Color(0.3, 0.35, 0.4, 0.4))
			lbl.modulate.a = 0.35
		bottom_left_attuned.add_child(lbl)
