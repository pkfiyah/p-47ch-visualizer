class_name VitalsPanel
extends Control

## Combat-only CRT HUD overlay displaying framed HP/Temp HP + Initiative sub-panel
## and the Concentration Beacon. Remains hidden in Idle/Out-of-Combat mode.

@onready var combat_hud_root: Control = %CombatHudRoot
@onready var hp_sub_panel: PanelContainer = %HpSubPanel
@onready var hp_bar: ProgressBar = %HpBar
@onready var hp_label: Label = %HpLabel
@onready var temp_hp_label: Label = %TempHpLabel
@onready var init_badge_label: Label = %InitBadgeLabel
@onready var concentration_beacon: PanelContainer = %ConcentrationBeacon
@onready var conc_led: ColorRect = %ConcLed
@onready var conc_label: Label = %ConcLabel

var _current_hp: int = 32
var _max_hp: int = 32
var _pulse_timer: float = 0.0
var _is_concentrating: bool = false
var _conc_pulse_time: float = 0.0
var _hud_fade_tween: Tween = null

func _ready() -> void:
	if not Engine.is_editor_hint():
		StateManager.hp_changed.connect(_on_hp_changed)
		StateManager.concentration_changed.connect(_on_concentration_changed)
		StateManager.combat_mode_changed.connect(_on_combat_mode_changed)
		StateManager.initiative_changed.connect(_on_initiative_changed)
		StateManager.state_reloaded.connect(_refresh_all)
		_refresh_all()

func _process(delta: float) -> void:
	if not combat_hud_root or not combat_hud_root.visible:
		return
	_pulse_timer += delta
	if hp_label:
		if _current_hp <= maxi(1, int(_max_hp * 0.25)) and _current_hp > 0:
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

func _refresh_all() -> void:
	var vitals: Dictionary = StateManager.state.get("vitals", {})
	_on_hp_changed(
		int(vitals.get("current_hp", 32)),
		int(vitals.get("max_hp", 32)),
		int(vitals.get("temp_hp", 0))
	)
	var conditions: Dictionary = StateManager.state.get("conditions", {})
	_on_concentration_changed(bool(conditions.get("concentrating", false)), StateManager.active_concentration_spell)
	_on_initiative_changed(StateManager.initiative)
	_apply_combat_visibility(StateManager.in_combat, false)

func _on_combat_mode_changed(active: bool) -> void:
	_apply_combat_visibility(active, true)

func _apply_combat_visibility(active: bool, animate: bool) -> void:
	if not combat_hud_root:
		return
	if _hud_fade_tween and _hud_fade_tween.is_valid():
		_hud_fade_tween.kill()
	if not animate:
		combat_hud_root.visible = active
		combat_hud_root.modulate.a = 1.0 if active else 0.0
		return
	_hud_fade_tween = create_tween()
	if active:
		combat_hud_root.visible = true
		combat_hud_root.modulate.a = 0.0
		_hud_fade_tween.tween_interval(0.18)
		_hud_fade_tween.tween_property(combat_hud_root, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		_hud_fade_tween.tween_property(combat_hud_root, "modulate:a", 0.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_hud_fade_tween.tween_callback(func() -> void:
			if combat_hud_root:
				combat_hud_root.visible = false
		)

func _on_initiative_changed(value: int) -> void:
	if init_badge_label:
		init_badge_label.text = "[INIT: %d]" % value

func _on_hp_changed(current: int, max_hp: int, temp_hp: int) -> void:
	_current_hp = current
	_max_hp = maxi(1, max_hp)
	if hp_bar:
		hp_bar.max_value = _max_hp
		hp_bar.value = current
		_update_hp_bar_color(float(current) / float(_max_hp))
	if hp_label:
		hp_label.text = "CORE: %d/%d HP" % [current, max_hp]
	if temp_hp_label:
		if temp_hp > 0:
			temp_hp_label.text = "[+%d SHD]" % temp_hp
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

func _on_concentration_changed(active: bool, spell_name: String) -> void:
	_is_concentrating = active
	if not concentration_beacon or not conc_label:
		return
	if active:
		concentration_beacon.visible = true
		var name_str := spell_name if spell_name != "" else "ACTIVE"
		conc_label.text = "LINK LOCKED // [CONC: %s]" % name_str.to_upper()
		conc_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2, 1.0))
		if conc_led:
			conc_led.color = Color(1.0, 0.35, 0.65, 1.0)
	else:
		if concentration_beacon.visible:
			conc_label.text = "SIGNAL LOST // CONC SEVERED"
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
