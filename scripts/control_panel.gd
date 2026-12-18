class_name ControlPanel
extends Control

@onready var hp_label: Label = %HpLabel
@onready var temp_hp_spin: SpinBox = %TempHpSpin
@onready var damage_spin: SpinBox = %DamageSpin
@onready var heal_spin: SpinBox = %HealSpin

# Combat & Action Economy Controls
@onready var combat_toggle_btn: Button = %CombatToggleBtn
@onready var initiative_spin: SpinBox = %InitiativeSpin
@onready var action_check: CheckBox = %ActionCheck
@onready var bonus_action_check: CheckBox = %BonusActionCheck
@onready var reaction_check: CheckBox = %ReactionCheck
@onready var new_turn_btn: Button = %NewTurnBtn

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
@onready var gear_summary_label: Label = %GearSummaryLabel
@onready var attuned_items_vbox: VBoxContainer = %AttunedItemsVBox

# Hyperpad & Screen Mode Controls
@onready var spell_option_btn: OptionButton = %SpellOptionBtn
@onready var active_conc_label: Label = %ActiveConcLabel

# Advanced Casting & Hotfix Sub-deck Controls
@onready var cast_level_option_btn: OptionButton = %CastLevelOptionBtn
@onready var hotfix_panel: PanelContainer = %HotfixPanel
@onready var hotfix_uses_label: Label = %HotfixUsesLabel
@onready var hotfix_toggle_check: CheckBox = %HotfixToggleCheck
@onready var hotfix_controls_vbox: VBoxContainer = %HotfixControlsVBox
@onready var decrypt_check: CheckBox = %DecryptCheck
@onready var decrypt_type_option: OptionButton = %DecryptTypeOption
@onready var refactor_check: CheckBox = %RefactorCheck
@onready var refactor_shape_option: OptionButton = %RefactorShapeOption
@onready var refactor_range_option: OptionButton = %RefactorRangeOption
@onready var cast_spell_btn: Button = %CastSpellBtn
@onready var dismiss_buff_btn: Button = %DismissBuffBtn

# Mic / Voice Controls
@onready var mic_enabled_check: CheckBox = %MicEnabledCheck
@onready var mic_level_bar: ProgressBar = %MicLevelBar
@onready var mic_gain_slider: HSlider = %MicGainSlider
@onready var mic_gain_value_lbl: Label = %MicGainValueLbl
@onready var mic_gate_slider: HSlider = %MicGateSlider
@onready var mic_gate_value_lbl: Label = %MicGateValueLbl

# Grid Spiking Controls
@onready var spike_status_label: Label = %SpikeStatusLabel
@onready var cancel_spike_btn: Button = %CancelSpikeBtn

const DAMAGE_TYPES: Array[String] = [
	"Force", "Lightning", "Thunder", "Cold", "Fire", "Acid", "Poison", "Psychic", "Necrotic", "Radiant"
]
const SHAPE_TYPES: Array[String] = [
	"Cube", "Sphere", "Cone", "Cylinder", "Line"
]
const RANGE_TYPES: Array[String] = [
	"Default Range", "30-ft Range", "60-ft Range", "90-ft Range"
]

var _spell_ids_in_dropdown: Array[String] = []

func _ready() -> void:
	if not Engine.is_editor_hint():
		_connect_state_signals()
		_init_hotfix_options()
		_populate_spell_dropdown()
		_refresh_ui_from_state()
		if log_input:
			log_input.text_submitted.connect(func(_txt: String) -> void: _on_send_log_pressed())

func _init_hotfix_options() -> void:
	if decrypt_type_option:
		decrypt_type_option.clear()
		for dt in DAMAGE_TYPES:
			decrypt_type_option.add_item(dt)
		decrypt_type_option.disabled = true
			
	if refactor_shape_option:
		refactor_shape_option.clear()
		for sh in SHAPE_TYPES:
			refactor_shape_option.add_item(sh)
		refactor_shape_option.disabled = true
			
	if refactor_range_option:
		refactor_range_option.clear()
		for rg in RANGE_TYPES:
			refactor_range_option.add_item(rg)
		refactor_range_option.disabled = true
			
	if hotfix_controls_vbox:
		hotfix_controls_vbox.visible = false

func _connect_state_signals() -> void:
	StateManager.hp_changed.connect(_on_hp_changed)
	StateManager.spell_slot_changed.connect(_on_spell_slot_changed)
	StateManager.condition_toggled.connect(_on_condition_toggled)
	StateManager.concentration_changed.connect(_on_concentration_changed)
	StateManager.resources_changed.connect(_on_resources_changed)
	StateManager.attuned_items_changed.connect(_refresh_attuned_gear_ui)
	StateManager.voice_level_changed.connect(_on_voice_level_changed)
	StateManager.grid_spike_started.connect(_refresh_grid_spike_ui)
	StateManager.grid_spike_resolved.connect(func(_success: bool) -> void: _refresh_grid_spike_ui())
	StateManager.grid_spike_cancelled.connect(_refresh_grid_spike_ui)
	StateManager.combat_mode_changed.connect(_on_combat_mode_changed)
	StateManager.initiative_changed.connect(_on_state_initiative_changed)
	StateManager.action_economy_changed.connect(_on_action_economy_changed)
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
	if resources.has("hotfix"):
		var cur: int = int(resources["hotfix"].get("current", 5))
		var max_s: int = int(resources["hotfix"].get("max", 5))
		_on_resources_changed(&"hotfix", cur, max_s)
		
	var idx := spell_option_btn.selected if spell_option_btn else 0
	if idx >= 0 and idx < _spell_ids_in_dropdown.size():
		_update_casting_ui_for_spell(_spell_ids_in_dropdown[idx])
	_refresh_attuned_gear_ui()
	_refresh_mic_ui()
	_refresh_grid_spike_ui()
	_on_combat_mode_changed(StateManager.in_combat)
	_on_state_initiative_changed(StateManager.initiative)
	var econ: Dictionary = StateManager.get_action_economy()
	_on_action_economy_changed(
		bool(econ.get("action_available", true)),
		bool(econ.get("bonus_action_available", true)),
		bool(econ.get("reaction_available", true))
	)

func _refresh_attuned_gear_ui() -> void:
	if gear_summary_label:
		var ac: int = StateManager.get_armor_class()
		var save_mod: int = StateManager.get_attuned_modifier_total("saving_throws")
		var dc: int = StateManager.get_spell_save_dc()
		var atk: int = StateManager.get_spell_attack_bonus()
		gear_summary_label.text = "AC: %d | SAVE BONUS: %+d | SPELL DC: %d | SPELL ATK: +%d" % [ac, save_mod, dc, atk]
	if not attuned_items_vbox:
		return
	for child in attuned_items_vbox.get_children():
		child.queue_free()
	for item_res: MagicItemData in StateManager.get_item_resources():
		var item_id: String = item_res.id
		var item_row := HBoxContainer.new()
		item_row.add_theme_constant_override("separation", 6)

		var cb := CheckBox.new()
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.text = "%s (%s)" % [item_res.name, item_res.summary]
		cb.button_pressed = item_res.attuned
		cb.toggled.connect(func(pressed: bool) -> void:
			StateManager.set_item_attuned(item_id, pressed)
		)
		item_row.add_child(cb)

		if item_res.has_charges():
			var chg_lbl := Label.new()
			var recharge_tag: String = (" [%s]" % item_res.recharge_condition) if item_res.recharge_condition != "" else ""
			chg_lbl.text = "%d/%d%s" % [item_res.charges_current, item_res.charges_max, recharge_tag]
			item_row.add_child(chg_lbl)

			var use_btn := Button.new()
			use_btn.text = "-1"
			use_btn.disabled = (item_res.charges_current <= 0)
			use_btn.pressed.connect(func() -> void: StateManager.use_item_charge(item_id, 1))
			item_row.add_child(use_btn)

			var add_btn := Button.new()
			add_btn.text = "+1"
			add_btn.disabled = (item_res.charges_current >= item_res.charges_max)
			add_btn.pressed.connect(func() -> void: StateManager.restore_item_charge(item_id, 1))
			item_row.add_child(add_btn)

		attuned_items_vbox.add_child(item_row)

func _on_resources_changed(resource_name: StringName, current: Variant, max_val: Variant) -> void:
	if resource_name == &"hotfix":
		if hotfix_label:
			hotfix_label.text = "Hotfix: %d/%d" % [int(current), int(max_val)]
		if hotfix_uses_label:
			hotfix_uses_label.text = "HOTFIX REGISTERS (%d/%d USES)" % [int(current), int(max_val)]
		if hotfix_toggle_check:
			hotfix_toggle_check.disabled = (int(current) <= 0)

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
			
	var idx := spell_option_btn.selected if spell_option_btn else 0
	if idx >= 0 and idx < _spell_ids_in_dropdown.size():
		_update_casting_ui_for_spell(_spell_ids_in_dropdown[idx])

func _on_condition_toggled(cond_name: StringName, active: bool) -> void:
	match cond_name:
		&"mage_armor":
			if cond_mage_armor: cond_mage_armor.set_pressed_no_signal(active)
			if dismiss_buff_btn and _get_selected_spell_id() == "mage_armour":
				dismiss_buff_btn.visible = active
			_refresh_attuned_gear_ui()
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
	StateManager.short_rest_cache_refresh([3])

func _on_expression_button_pressed(expr_name: String) -> void:
	StateManager.set_expression(StringName(expr_name), 0.0)

func _on_boot_sequence_pressed() -> void:
	StateManager.trigger_boot_sequence()

func _on_toggle_terminal_pressed() -> void:
	var next_mode: StringName = &"face" if StateManager.current_screen_mode == &"terminal" else &"terminal"
	StateManager.set_screen_mode(next_mode)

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

# --- Hyperpad, Spell & Casting Controls ---

func _populate_spell_dropdown() -> void:
	if not spell_option_btn:
		return
	spell_option_btn.clear()
	_spell_ids_in_dropdown.clear()
	
	for sp: SpellData in StateManager.spell_resources:
		var tag := " [PREP]" if sp.is_prepared else ""
		var lvl_str := "C" if sp.level == 0 else str(sp.level)
		spell_option_btn.add_item("[L%s] %s%s" % [lvl_str, sp.name, tag])
		_spell_ids_in_dropdown.append(sp.id)
			
	if not _spell_ids_in_dropdown.is_empty():
		spell_option_btn.select(0)
		_on_spell_option_selected(0)

func _get_selected_spell_id() -> String:
	if not spell_option_btn:
		return ""
	var idx := spell_option_btn.selected
	if idx >= 0 and idx < _spell_ids_in_dropdown.size():
		return _spell_ids_in_dropdown[idx]
	return ""

func _on_spell_option_selected(index: int) -> void:
	if index >= 0 and index < _spell_ids_in_dropdown.size():
		var sp_id := _spell_ids_in_dropdown[index]
		StateManager.select_spell(sp_id)
		_update_casting_ui_for_spell(sp_id)

func _update_casting_ui_for_spell(spell_id: String) -> void:
	var spell: SpellData = StateManager.get_spell_resource(spell_id)
	if spell == null:
		return
		
	var base_lvl: int = spell.level
	var slots: Dictionary = StateManager.state.get("spell_slots", {})
	
	# 1. Update Slot / Upcast Selector
	if cast_level_option_btn:
		cast_level_option_btn.clear()
		if base_lvl == 0:
			cast_level_option_btn.add_item("[Cantrip] Free (Unlimited)", 0)
			cast_level_option_btn.set_item_metadata(0, 0)
		else:
			var max_slot_lvl: int = base_lvl
			for lvl_key: String in slots.keys():
				max_slot_lvl = maxi(max_slot_lvl, int(lvl_key))
			var item_idx: int = 0
			for lvl in range(base_lvl, max_slot_lvl + 1):
				var info: Dictionary = slots.get(str(lvl), {})
				var cur_slots: int = int(info.get("current", 0))
				var max_slots: int = int(info.get("max", 0))
				var prefix := "[Base]" if lvl == base_lvl else "[Upcast]"
				cast_level_option_btn.add_item("%s Lvl %d Slot (%d/%d)" % [prefix, lvl, cur_slots, max_slots], lvl)
				cast_level_option_btn.set_item_metadata(item_idx, lvl)
				item_idx += 1
		cast_level_option_btn.select(0)
		
	# 2. Update Hotfix Compatibility
	var hotfix_info: Dictionary = spell.hotfix_compatible
	var can_dec: bool = bool(hotfix_info.get("allow_decrypt", false))
	var can_ref: bool = bool(hotfix_info.get("allow_refactor", false))
	var dt_raw: Variant = hotfix_info.get("decrypt_types")
	var spell_decrypt_types: Array = dt_raw if dt_raw is Array else []
	var rs_raw: Variant = hotfix_info.get("allowed_refactor_shapes")
	var spell_refactor_shapes: Array = rs_raw if rs_raw is Array else []
		
	if decrypt_check:
		decrypt_check.disabled = not can_dec
		if not can_dec: decrypt_check.set_pressed_no_signal(false)
	if decrypt_type_option:
		decrypt_type_option.clear()
		var dec_list: Array = spell_decrypt_types if not spell_decrypt_types.is_empty() else DAMAGE_TYPES
		for dt in dec_list:
			decrypt_type_option.add_item(str(dt).capitalize())
		decrypt_type_option.disabled = not (can_dec and decrypt_check.is_pressed())
		
	if refactor_check:
		refactor_check.disabled = not can_ref
		if not can_ref: refactor_check.set_pressed_no_signal(false)
	if refactor_shape_option:
		refactor_shape_option.clear()
		var shape_list: Array = spell_refactor_shapes if not spell_refactor_shapes.is_empty() else SHAPE_TYPES
		for sh in shape_list:
			refactor_shape_option.add_item(str(sh).capitalize())
		refactor_shape_option.disabled = not (can_ref and refactor_check.is_pressed())
	if refactor_range_option:
		refactor_range_option.disabled = not (can_ref and refactor_check.is_pressed())
		
	# 3. Update Dismiss Buff Button
	if dismiss_buff_btn:
		var has_ma: bool = bool(StateManager.state.get("conditions", {}).get("mage_armor", false))
		if spell_id == "mage_armour" and has_ma:
			dismiss_buff_btn.visible = true
			dismiss_buff_btn.text = "Dismiss Mage Armour"
		else:
			dismiss_buff_btn.visible = false

func _on_hotfix_toggle_toggled(toggled_on: bool) -> void:
	if hotfix_controls_vbox:
		hotfix_controls_vbox.visible = toggled_on

func _on_decrypt_check_toggled(toggled_on: bool) -> void:
	if decrypt_type_option:
		decrypt_type_option.disabled = not toggled_on

func _on_refactor_check_toggled(toggled_on: bool) -> void:
	if refactor_shape_option:
		refactor_shape_option.disabled = not toggled_on
	if refactor_range_option:
		refactor_range_option.disabled = not toggled_on

func _on_show_face_pressed() -> void:
	StateManager.set_screen_mode(&"face")

func _on_show_terminal_pressed() -> void:
	StateManager.set_screen_mode(&"terminal")

func _on_show_hyperpad_pressed() -> void:
	StateManager.set_screen_mode(&"hyperpad")

func _on_show_radar_pressed() -> void:
	StateManager.set_screen_mode(&"tactical")

func _on_inspect_spell_pressed() -> void:
	var sp_id := _get_selected_spell_id()
	if sp_id != "":
		StateManager.select_spell(sp_id)
		StateManager.set_screen_mode(&"hyperpad")

func _on_cast_spell_pressed() -> void:
	var sp_id := _get_selected_spell_id()
	if sp_id == "":
		return
		
	var cast_lvl: int = -1
	if cast_level_option_btn and cast_level_option_btn.selected >= 0:
		var meta: Variant = cast_level_option_btn.get_item_metadata(cast_level_option_btn.selected)
		if meta != null:
			cast_lvl = int(meta)
			
	var is_hf: bool = hotfix_toggle_check.is_pressed() if hotfix_toggle_check else false
	var decrypt_val: String = ""
	var refactor_sh: String = ""
	var refactor_rg: String = ""
	
	if is_hf:
		if decrypt_check and decrypt_check.is_pressed() and decrypt_type_option:
			decrypt_val = decrypt_type_option.get_item_text(decrypt_type_option.selected)
		if refactor_check and refactor_check.is_pressed():
			if refactor_shape_option:
				refactor_sh = refactor_shape_option.get_item_text(refactor_shape_option.selected).to_lower()
			if refactor_range_option:
				refactor_rg = refactor_range_option.get_item_text(refactor_range_option.selected)
				
	var hotfix_params: Dictionary = {
		"active": is_hf,
		"decrypt_type": decrypt_val,
		"refactor_shape": refactor_sh,
		"refactor_range": refactor_rg
	}
	
	StateManager.cast_spell(sp_id, cast_lvl, hotfix_params)
	_update_casting_ui_for_spell(sp_id)

func _on_test_cast_fx_pressed() -> void:
	StateManager.test_cast_fx()

func _on_dismiss_buff_pressed() -> void:
	var sp_id := _get_selected_spell_id()
	if sp_id == "mage_armour":
		StateManager.set_condition(&"mage_armor", false)
		StateManager.add_terminal_log("MAGE ARMOUR DE-SYNCHRONIZED // FIELD DISMISSED")
		if dismiss_buff_btn:
			dismiss_buff_btn.visible = false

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

func _refresh_mic_ui() -> void:
	var cfg: Dictionary = StateManager.get_mic_settings()
	var enabled: bool = bool(cfg.get("mic_enabled", false))
	var gain: float = float(cfg.get("mic_gain", 2.5))
	var gate: float = float(cfg.get("mic_gate", 0.03))
	if mic_enabled_check:
		mic_enabled_check.set_pressed_no_signal(enabled)
	if mic_gain_slider:
		mic_gain_slider.set_value_no_signal(gain)
	if mic_gain_value_lbl:
		mic_gain_value_lbl.text = "%.1fx" % gain
	if mic_gate_slider:
		mic_gate_slider.set_value_no_signal(gate)
	if mic_gate_value_lbl:
		mic_gate_value_lbl.text = "%.3f" % gate
	_on_voice_level_changed(StateManager.current_voice_level)

func _on_voice_level_changed(level: float) -> void:
	if mic_level_bar:
		mic_level_bar.value = level * 100.0

func _on_mic_enabled_toggled(toggled_on: bool) -> void:
	var gain: float = mic_gain_slider.value if mic_gain_slider else 2.5
	var gate: float = mic_gate_slider.value if mic_gate_slider else 0.03
	StateManager.set_mic_settings(toggled_on, gain, gate)

func _on_mic_gain_changed(val: float) -> void:
	if mic_gain_value_lbl:
		mic_gain_value_lbl.text = "%.1fx" % val
	var enabled: bool = mic_enabled_check.is_pressed() if mic_enabled_check else false
	var gate: float = mic_gate_slider.value if mic_gate_slider else 0.03
	StateManager.set_mic_settings(enabled, val, gate)

func _on_mic_gate_changed(val: float) -> void:
	if mic_gate_value_lbl:
		mic_gate_value_lbl.text = "%.3f" % val
	var enabled: bool = mic_enabled_check.is_pressed() if mic_enabled_check else false
	var gain: float = mic_gain_slider.value if mic_gain_slider else 2.5
	StateManager.set_mic_settings(enabled, gain, val)

func _on_test_voice_pressed() -> void:
	StateManager.trigger_voice_test()

func _refresh_grid_spike_ui() -> void:
	var active: bool = StateManager.is_grid_spiking
	if spike_status_label:
		if active:
			spike_status_label.text = "Status: SPIKING IN PROGRESS (Awaiting Roll)"
			spike_status_label.add_theme_color_override("font_color", Color(0.0, 0.95, 1.0, 1.0))
		else:
			spike_status_label.text = "Status: IDLE"
			spike_status_label.add_theme_color_override("font_color", Color(0.6, 0.65, 0.7, 1.0))
	if cancel_spike_btn:
		cancel_spike_btn.disabled = not active

func _on_start_spike_pressed() -> void:
	StateManager.start_grid_spike()

func _on_spike_success_pressed() -> void:
	StateManager.resolve_grid_spike(true)

func _on_spike_fail_pressed() -> void:
	StateManager.resolve_grid_spike(false)

func _on_cancel_spike_pressed() -> void:
	StateManager.cancel_grid_spike()

# --- Combat, Initiative & Action Economy Handlers ---

func _on_combat_mode_changed(active: bool) -> void:
	if combat_toggle_btn:
		combat_toggle_btn.set_pressed_no_signal(active)
		combat_toggle_btn.text = "COMBAT MODE: ENGAGED" if active else "COMBAT MODE: STANDBY"
		combat_toggle_btn.modulate = Color(1.0, 0.72, 0.25, 1.0) if active else Color(1.0, 1.0, 1.0, 1.0)
	if action_check: action_check.disabled = not active
	if bonus_action_check: bonus_action_check.disabled = not active
	if reaction_check: reaction_check.disabled = not active
	if new_turn_btn: new_turn_btn.disabled = not active

func _on_state_initiative_changed(value: int) -> void:
	if initiative_spin:
		initiative_spin.set_value_no_signal(float(value))

func _on_action_economy_changed(action_avail: bool, bonus_avail: bool, reaction_avail: bool) -> void:
	if action_check: action_check.set_pressed_no_signal(action_avail)
	if bonus_action_check: bonus_action_check.set_pressed_no_signal(bonus_avail)
	if reaction_check: reaction_check.set_pressed_no_signal(reaction_avail)

func _on_combat_toggle_toggled(toggled_on: bool) -> void:
	StateManager.set_combat_mode(toggled_on)

func _on_initiative_changed(value: float) -> void:
	StateManager.set_initiative(int(value))

func _on_action_econ_toggled(toggled_on: bool, action_key: String) -> void:
	StateManager.set_action_available(StringName(action_key), toggled_on)

func _on_new_turn_pressed() -> void:
	StateManager.start_new_turn()
