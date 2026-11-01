class_name ControlPanel
extends Control

@onready var hp_label: Label = %HpLabel
@onready var temp_hp_spin: SpinBox = %TempHpSpin
@onready var damage_spin: SpinBox = %DamageSpin
@onready var heal_spin: SpinBox = %HealSpin

@onready var slot1_label: Label = %Slot1Label
@onready var slot2_label: Label = %Slot2Label
@onready var slot3_label: Label = %Slot3Label

@onready var hotfix_label: Label = %HotfixLabel
@onready var log_input: LineEdit = %LogInput

@onready var cond_mage_armor: CheckBox = %CondMageArmor
@onready var cond_concentrating: CheckBox = %CondConcentrating
@onready var cond_overclocked: CheckBox = %CondOverclocked
@onready var cond_glitched: CheckBox = %CondGlitched
@onready var cond_stunned: CheckBox = %CondStunned

# Hyperpad & Screen Mode Controls
@onready var spell_option_btn: OptionButton = %SpellOptionBtn
@onready var active_conc_label: Label = %ActiveConcLabel

var _spell_ids_in_dropdown: Array[String] = []

func _ready() -> void:
	if not Engine.is_editor_hint():
		_connect_state_signals()
		_populate_spell_dropdown()
		_refresh_ui_from_state()
		if log_input:
			log_input.text_submitted.connect(func(_txt: String) -> void: _on_send_log_pressed())

func _connect_state_signals() -> void:
	StateManager.hp_changed.connect(_on_hp_changed)
	StateManager.spell_slot_changed.connect(_on_spell_slot_changed)
	StateManager.condition_toggled.connect(_on_condition_toggled)
	StateManager.concentration_changed.connect(_on_concentration_changed)
	StateManager.state_reloaded.connect(func() -> void:
		_populate_spell_dropdown()
		_refresh_ui_from_state()
	)

func _refresh_ui_from_state() -> void:
	var vitals: Dictionary = StateManager.state.get("vitals", {})
	_on_hp_changed(
		int(vitals.get("current_hp", 32)),
		int(vitals.get("max_hp", 32)),
		int(vitals.get("temp_hp", 0))
	)
	
	var slots: Dictionary = StateManager.state.get("spell_slots", {})
	for lvl: String in slots.keys():
		var info: Dictionary = slots[lvl]
		_on_spell_slot_changed(int(lvl), int(info.get("current", 0)), int(info.get("max", 0)))
		
	var conditions: Dictionary = StateManager.state.get("conditions", {})
	if cond_mage_armor: cond_mage_armor.set_pressed_no_signal(bool(conditions.get("mage_armor", false)))
	if cond_concentrating: cond_concentrating.set_pressed_no_signal(bool(conditions.get("concentrating", false)))
	if cond_overclocked: cond_overclocked.set_pressed_no_signal(bool(conditions.get("overclocked", false)))
	if cond_glitched: cond_glitched.set_pressed_no_signal(bool(conditions.get("glitched", false)))
	if cond_stunned: cond_stunned.set_pressed_no_signal(bool(conditions.get("stunned", false)))
	
	var resources: Dictionary = StateManager.state.get("resources", {})
	if hotfix_label and resources.has("hotfix"):
		hotfix_label.text = "Hotfix: %d/%d" % [int(resources["hotfix"].get("current", 5)), int(resources["hotfix"].get("max", 5))]

func _on_hp_changed(current: int, max_hp: int, temp_hp: int) -> void:
	if hp_label:
		if temp_hp > 0:
			hp_label.text = "HP: %d / %d (+%d Temp)" % [current, max_hp, temp_hp]
		else:
			hp_label.text = "HP: %d / %d" % [current, max_hp]
	if temp_hp_spin:
		temp_hp_spin.value = temp_hp

func _on_spell_slot_changed(level: int, current: int, max_slots: int) -> void:
	match level:
		1:
			if slot1_label: slot1_label.text = "Lvl 1 Slots: %d / %d" % [current, max_slots]
		2:
			if slot2_label: slot2_label.text = "Lvl 2 Slots: %d / %d" % [current, max_slots]
		3:
			if slot3_label: slot3_label.text = "Lvl 3 Slots: %d / %d" % [current, max_slots]

func _on_condition_toggled(cond_name: StringName, active: bool) -> void:
	match cond_name:
		&"mage_armor":
			if cond_mage_armor: cond_mage_armor.set_pressed_no_signal(active)
		&"concentrating":
			if cond_concentrating: cond_concentrating.set_pressed_no_signal(active)
		&"overclocked":
			if cond_overclocked: cond_overclocked.set_pressed_no_signal(active)
		&"glitched":
			if cond_glitched: cond_glitched.set_pressed_no_signal(active)
		&"stunned":
			if cond_stunned: cond_stunned.set_pressed_no_signal(active)

# --- Button Handlers ---

func _on_damage_button_pressed() -> void:
	var amt := int(damage_spin.value)
	StateManager.apply_damage(amt)

func _on_heal_button_pressed() -> void:
	var amt := int(heal_spin.value)
	StateManager.apply_healing(amt)

func _on_set_temp_hp_pressed() -> void:
	StateManager.set_temp_hp(int(temp_hp_spin.value))

func _on_use_slot_pressed(level: int) -> void:
	StateManager.use_spell_slot(level)

func _on_restore_slot_pressed(level: int) -> void:
	StateManager.restore_spell_slot(level)

func _on_long_rest_pressed() -> void:
	StateManager.long_rest()

func _on_cache_refresh_pressed() -> void:
	# Default wizard Arcane Recovery at level 6: recover up to 3 slot levels (e.g., one lvl 3 or lvl 2+lvl 1)
	StateManager.restore_spell_slot(3)

func _on_expression_button_pressed(expr_name: String) -> void:
	StateManager.set_expression(StringName(expr_name), 0.0)

func _on_toggle_terminal_pressed() -> void:
	StateManager.toggle_terminal_mode()

func _on_send_log_pressed() -> void:
	if log_input and log_input.text.strip_edges() != "":
		StateManager.add_terminal_log(log_input.text.strip_edges())
		log_input.text = ""

func _on_clear_terminal_pressed() -> void:
	StateManager.clear_terminal()

func _on_reset_boot_pressed() -> void:
	StateManager.reset_terminal_boot()

func _on_inject_jargon_pressed() -> void:
	StateManager.inject_terminal_jargon(1)

func _on_condition_checkbox_toggled(active: bool, cond_name: String) -> void:
	StateManager.set_condition(StringName(cond_name), active)

# --- Hyperpad & Spell Controls ---

func _populate_spell_dropdown() -> void:
	if not spell_option_btn:
		return
	spell_option_btn.clear()
	_spell_ids_in_dropdown.clear()
	
	for sp in StateManager.spells:
		if sp is Dictionary:
			var sp_id: String = str(sp.get("id", ""))
			var sp_name: String = str(sp.get("name", ""))
			var lvl: int = int(sp.get("level", 0))
			var is_prep: bool = bool(sp.get("is_prepared", false))
			var tag := " [PREP]" if is_prep else ""
			var lvl_str := "C" if lvl == 0 else str(lvl)
			
			spell_option_btn.add_item("[L%s] %s%s" % [lvl_str, sp_name, tag])
			_spell_ids_in_dropdown.append(sp_id)
			
	if not _spell_ids_in_dropdown.is_empty():
		spell_option_btn.select(0)
		StateManager.select_spell(_spell_ids_in_dropdown[0])

func _on_spell_option_selected(index: int) -> void:
	if index >= 0 and index < _spell_ids_in_dropdown.size():
		var sp_id := _spell_ids_in_dropdown[index]
		StateManager.select_spell(sp_id)

func _on_show_face_pressed() -> void:
	StateManager.set_screen_mode(&"face")

func _on_show_terminal_pressed() -> void:
	StateManager.set_screen_mode(&"terminal")

func _on_show_hyperpad_pressed() -> void:
	StateManager.set_screen_mode(&"hyperpad")

func _on_inspect_spell_pressed() -> void:
	var idx := spell_option_btn.selected
	if idx >= 0 and idx < _spell_ids_in_dropdown.size():
		StateManager.select_spell(_spell_ids_in_dropdown[idx])
		StateManager.set_screen_mode(&"hyperpad")

func _on_cast_spell_pressed() -> void:
	var idx := spell_option_btn.selected
	if idx >= 0 and idx < _spell_ids_in_dropdown.size():
		StateManager.cast_spell(_spell_ids_in_dropdown[idx])

func _on_break_conc_pressed() -> void:
	StateManager.break_concentration()

func _on_concentration_changed(active: bool, spell_name: String) -> void:
	if active_conc_label:
		if active:
			var name_str := spell_name if spell_name != "" else "ACTIVE"
			active_conc_label.text = "Concentration: %s" % name_str.to_upper()
			active_conc_label.add_theme_color_override("font_color", Color(1.0, 0.8, 0.2, 1.0))
		else:
			active_conc_label.text = "Concentration: INACTIVE"
			active_conc_label.add_theme_color_override("font_color", Color(0.6, 0.65, 0.7, 1.0))
