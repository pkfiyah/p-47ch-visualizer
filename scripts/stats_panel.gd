class_name StatsPanel
extends Control

const COLOR_ORANGE: Color = Color(1.0, 0.58, 0.12, 1.0) # Vintage Orange Phosphor / LED
const COLOR_YELLOW: Color = Color(1.0, 0.80, 0.20, 1.0) # Warm Amber / Gold
const COLOR_UNLIT: Color = Color(0.18, 0.14, 0.12, 0.8)  # Dim unlit LED

@onready var str_box: Control = %StrBox
@onready var dex_box: Control = %DexBox
@onready var con_box: Control = %ConBox
@onready var int_box: Control = %IntBox
@onready var wis_box: Control = %WisBox
@onready var cha_box: Control = %ChaBox

@onready var ac_val_label: Label = %AcValLabel
@onready var prof_val_label: Label = %ProfValLabel
@onready var pass_val_label: Label = %PassValLabel
@onready var hd_val_label: Label = %HdValLabel

@onready var ac_vbox: Control = %AcVBox
@onready var prof_vbox: Control = %ProfVBox
@onready var pass_vbox: Control = %PassVBox
@onready var hd_vbox: Control = %HdVBox

func _ready() -> void:
	if not Engine.is_editor_hint():
		StateManager.state_reloaded.connect(refresh_stats)
		StateManager.condition_toggled.connect(_on_condition_toggled)
		StateManager.attuned_items_changed.connect(refresh_stats)
		_setup_footer_clicks()
		refresh_stats()

func refresh_stats() -> void:
	var abilities: Dictionary = StateManager.state.get("abilities", {})
	var vitals: Dictionary = StateManager.state.get("vitals", {})
	var prof_bonus: int = int(vitals.get("proficiency_bonus", 3))
	
	_setup_stat_box(str_box, "STR", "CH-01: STR", abilities.get("STR", {}), prof_bonus)
	_setup_stat_box(dex_box, "DEX", "CH-02: DEX", abilities.get("DEX", {}), prof_bonus)
	_setup_stat_box(con_box, "CON", "CH-03: CON", abilities.get("CON", {}), prof_bonus)
	_setup_stat_box(int_box, "INT", "CH-04: INT [PRI]", abilities.get("INT", {}), prof_bonus, true)
	_setup_stat_box(wis_box, "WIS", "CH-05: WIS", abilities.get("WIS", {}), prof_bonus)
	_setup_stat_box(cha_box, "CHA", "CH-06: CHA", abilities.get("CHA", {}), prof_bonus)
	
	_refresh_footer_vitals(vitals, abilities)

func _setup_stat_box(box: Control, stat_key: String, channel_label: String, data: Dictionary, prof_bonus: int, is_primary: bool = false) -> void:
	if not box:
		return
	var base_score: int = int(data.get("base", data.get("score", 10)))
	var bonus: int = int(data.get("bonus", 0))
	var bonus_source: String = String(data.get("bonus_source", ""))
	var total_score: int = int(data.get("score", base_score + bonus))
	var mod: int = int(data.get("modifier", 0))
	var is_save_prof: bool = bool(data.get("save_proficient", false))
	var item_save_bonus: int = StateManager.get_attuned_modifier_total("saving_throws")
	var save_val: int = mod + (prof_bonus if is_save_prof else 0) + item_save_bonus
	
	# Suggestion 3: Live dynamic data binding
	var stat_name: Label = box.find_child("StatName", true, false) as Label
	if stat_name:
		stat_name.text = channel_label
		
	var mod_val: Label = box.find_child("ModVal", true, false) as Label
	if mod_val:
		mod_val.text = "%+d" % mod
		if is_primary:
			mod_val.add_theme_color_override("font_color", Color(0.2, 0.95, 1.0, 1.0))
		else:
			mod_val.add_theme_color_override("font_color", COLOR_YELLOW if mod > 0 else Color(0.85, 0.85, 0.8, 1.0))
			
	var score_val: Label = box.find_child("ScoreVal", true, false) as Label
	if score_val:
		score_val.text = str(total_score)
		
	var save_led: ColorRect = box.find_child("SaveLed", true, false) as ColorRect
	if save_led:
		save_led.color = COLOR_ORANGE if is_save_prof else COLOR_UNLIT
		
	var save_bonus_val: Label = box.find_child("SaveBonusVal", true, false) as Label
	if save_bonus_val:
		save_bonus_val.text = "%+d" % save_val
		save_bonus_val.add_theme_color_override("font_color", COLOR_ORANGE if is_save_prof else Color(0.65, 0.7, 0.75, 1.0))
		
	var save_badge: Label = box.find_child("SaveBadge", true, false) as Label
	if save_badge:
		save_badge.text = "[PROF]" if is_save_prof else ""
		save_badge.add_theme_color_override("font_color", COLOR_ORANGE)
			
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	
	# Store metadata for click telemetry
	box.set_meta("stat_key", stat_key)
	box.set_meta("base", base_score)
	box.set_meta("bonus", bonus)
	box.set_meta("source", bonus_source)
	box.set_meta("total", total_score)
	box.set_meta("mod", mod)
	box.set_meta("save", save_val)
	box.set_meta("is_prof", is_save_prof)
	box.set_meta("item_save_bonus", item_save_bonus)
	
	if not box.is_connected("gui_input", _on_stat_box_clicked.bind(box)):
		box.gui_input.connect(_on_stat_box_clicked.bind(box))

func _on_stat_box_clicked(event: InputEvent, target_box: Control) -> void:
	if event is InputEventMouseButton and event.is_pressed() and event.button_index == MOUSE_BUTTON_LEFT:
		var stat_key: String = str(target_box.get_meta("stat_key", "STAT"))
		var base: int = int(target_box.get_meta("base", 10))
		var bonus: int = int(target_box.get_meta("bonus", 0))
		var source: String = str(target_box.get_meta("source", ""))
		var total: int = int(target_box.get_meta("total", 10))
		var mod: int = int(target_box.get_meta("mod", 0))
		var save: int = int(target_box.get_meta("save", 0))
		var is_prof: bool = bool(target_box.get_meta("is_prof", false))
		var item_save_bonus: int = int(target_box.get_meta("item_save_bonus", 0))
		
		var bonus_str := (" + %d (%s)" % [bonus, source]) if bonus > 0 else ""
		var prof_str := "PROFICIENT" if is_prof else "STANDARD"
		var gear_sources: Array[String] = StateManager.get_attuned_modifier_sources("saving_throws")
		var gear_str := (" [GEAR: %s]" % ", ".join(gear_sources)) if (item_save_bonus != 0 and not gear_sources.is_empty()) else ""
		var log_msg := "TELEMETRY // %s CORE: Base %d%s = %d | MOD: %+d | SAVE: %+d [%s]%s" % [
			stat_key, base, bonus_str, total, mod, save, prof_str, gear_str
		]
		StateManager.add_terminal_log(log_msg)

func _refresh_footer_vitals(vitals: Dictionary, abilities: Dictionary) -> void:
	var conditions: Dictionary = StateManager.state.get("conditions", {})
	var dex_mod: int = int(abilities.get("DEX", {}).get("modifier", 3))
	var has_mage_armor: bool = bool(conditions.get("mage_armor", false))
	var base_ac: int = 13 if has_mage_armor else 10
	var gear_ac: int = StateManager.get_attuned_modifier_total("ac")
	
	var final_ac: int = base_ac + dex_mod + gear_ac
	if ac_val_label:
		var gear_suffix: String = ("+%d" % gear_ac) if gear_ac > 0 else ""
		ac_val_label.text = "%d [%d+%d%s]" % [final_ac, base_ac, dex_mod, gear_suffix]
		ac_val_label.add_theme_color_override("font_color", COLOR_ORANGE if has_mage_armor else COLOR_YELLOW)
		
	var prof_bonus: int = int(vitals.get("proficiency_bonus", 3))
	if prof_val_label:
		prof_val_label.text = "+%d" % prof_bonus
		prof_val_label.add_theme_color_override("font_color", COLOR_ORANGE)
		
	var wis_mod: int = int(abilities.get("WIS", {}).get("modifier", 4))
	var pass_perc: int = 10 + wis_mod + prof_bonus
	if pass_val_label:
		pass_val_label.text = "%d [14+3]" % pass_perc
		pass_val_label.add_theme_color_override("font_color", COLOR_YELLOW)
		
	var hd_cur: int = int(vitals.get("hit_dice_current", 6))
	var hd_tot: int = int(vitals.get("hit_dice_total", 6))
	if hd_val_label:
		hd_val_label.text = "%d/%dd6" % [hd_cur, hd_tot]
		hd_val_label.add_theme_color_override("font_color", COLOR_YELLOW)

func _setup_footer_clicks() -> void:
	for box in [ac_vbox, prof_vbox, pass_vbox, hd_vbox]:
		if box:
			box.mouse_filter = Control.MOUSE_FILTER_STOP
			box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			
	if ac_vbox and not ac_vbox.is_connected("gui_input", _on_ac_clicked):
		ac_vbox.gui_input.connect(_on_ac_clicked)
	if prof_vbox and not prof_vbox.is_connected("gui_input", _on_prof_clicked):
		prof_vbox.gui_input.connect(_on_prof_clicked)
	if pass_vbox and not pass_vbox.is_connected("gui_input", _on_pass_clicked):
		pass_vbox.gui_input.connect(_on_pass_clicked)
	if hd_vbox and not hd_vbox.is_connected("gui_input", _on_hd_clicked):
		hd_vbox.gui_input.connect(_on_hd_clicked)

func _on_ac_clicked(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.is_pressed() and event.button_index == MOUSE_BUTTON_LEFT:
		var conditions: Dictionary = StateManager.state.get("conditions", {})
		var dex_mod: int = int(StateManager.state.get("abilities", {}).get("DEX", {}).get("modifier", 3))
		var has_ma: bool = bool(conditions.get("mage_armor", false))
		var gear_ac: int = StateManager.get_attuned_modifier_total("ac")
		var gear_sources: Array[String] = StateManager.get_attuned_modifier_sources("ac")
		var total: int = (13 if has_ma else 10) + dex_mod + gear_ac
		var source := "13 (Mage Armor Matrix)" if has_ma else "10 (Chassis Base)"
		var gear_str := (" + %s" % " + ".join(gear_sources)) if not gear_sources.is_empty() else ""
		StateManager.add_terminal_log("DIAG // ARMOR CLASS: %s + %d (Dex Servos)%s = %d AC" % [source, dex_mod, gear_str, total])

func _on_prof_clicked(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.is_pressed() and event.button_index == MOUSE_BUTTON_LEFT:
		var prof: int = int(StateManager.state.get("vitals", {}).get("proficiency_bonus", 3))
		StateManager.add_terminal_log("DIAG // PROFICIENCY: +%d (Level 6 Gridrunner)" % prof)

func _on_pass_clicked(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.is_pressed() and event.button_index == MOUSE_BUTTON_LEFT:
		var wis_mod: int = int(StateManager.state.get("abilities", {}).get("WIS", {}).get("modifier", 4))
		var prof: int = int(StateManager.state.get("vitals", {}).get("proficiency_bonus", 3))
		StateManager.add_terminal_log("DIAG // PASSIVE PERCEPTION: 10 (Base) + %d (Wis Sensor) + %d (Proficiency) = %d" % [wis_mod, prof, 10 + wis_mod + prof])

func _on_hd_clicked(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.is_pressed() and event.button_index == MOUSE_BUTTON_LEFT:
		var vitals: Dictionary = StateManager.state.get("vitals", {})
		StateManager.add_terminal_log("DIAG // HIT DICE POOL: %d/%dd6 Available (Gridrunner)" % [
			int(vitals.get("hit_dice_current", 6)), int(vitals.get("hit_dice_total", 6))
		])

func _on_condition_toggled(cond_name: StringName, _active: bool) -> void:
	if cond_name == &"mage_armor":
		refresh_stats()
