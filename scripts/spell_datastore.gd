class_name SpellDatastore
extends Control

## UI component displaying P-47CH's Hyperpad Spell Matrix and detailed spell rules cards.
## 4-quadrant layout: header + telemetry / full-width description / tactical matrix + radar.

# --- Spell list & card header nodes ---
@onready var spell_list_vbox: VBoxContainer = %SpellListVBox
@onready var spell_title: Label = %SpellTitle
@onready var level_badge: Label = %LevelBadge
@onready var prep_badge: Label = %PrepBadge
@onready var conc_badge: Label = %ConcBadge
@onready var ritual_badge: Label = %RitualBadge

# --- Telemetry row ---
@onready var meta_action: Label = %MetaAction
@onready var meta_range: Label = %MetaRange
@onready var meta_duration: Label = %MetaDuration
@onready var meta_components: Label = %MetaComponents
@onready var meta_target: Label = %MetaTarget

# --- Description panel (top quadrant, full width) ---
@onready var desc_label: RichTextLabel = %DescLabel

# --- Tactical Compilation Matrix (bottom-left quadrant) ---
@onready var tactical_archetype: Label = %TacticalArchetype
@onready var tactical_calc: Label = %TacticalCalc
@onready var tactical_decrypt: Label = %TacticalDecrypt
@onready var tactical_decrypt_types: Label = %TacticalDecryptTypes
@onready var tactical_refactor: Label = %TacticalRefactor
@onready var tactical_refactor_shapes: Label = %TacticalRefactorShapes
@onready var tactical_buffs: Label = %TacticalBuffs

# --- Radar & Target Lock (bottom-right quadrant) ---
@onready var card_radar_window: RetroWindowFrame = %CardRadarWindow
@onready var card_target_window: RetroTargetWindow = %CardTargetWindow
@onready var radar_slot_tabs: HBoxContainer = %RadarSlotTabs
@onready var btn_tab_radar: Button = %BtnTabRadar
@onready var btn_tab_target: Button = %BtnTabTarget

var current_radar_tab: String = "radar"

# --- Footer ---
@onready var cast_button: Button = %CastButton
@onready var cast_status: Label = %CastStatus

# --- Filter buttons ---
@onready var btn_filter_all: Button = %FilterAll
@onready var btn_filter_prep: Button = %FilterPrep
@onready var btn_filter_c: Button = %FilterCantrips
@onready var btn_filter_1: Button = %FilterLvl1
@onready var btn_filter_2: Button = %FilterLvl2
@onready var btn_filter_3: Button = %FilterLvl3

var current_filter: String = "all"
var current_spell_id: String = "debug"

func _ready() -> void:
	if not Engine.is_editor_hint():
		StateManager.state_reloaded.connect(_on_state_reloaded)
		StateManager.attuned_items_changed.connect(_on_state_reloaded)
		StateManager.spell_selected.connect(_on_spell_selected)
		StateManager.spell_slot_changed.connect(func(_l: int, _c: int, _m: int) -> void: _update_cast_button_state())
		StateManager.concentration_changed.connect(func(_a: bool, _s: String) -> void: _update_cast_button_state())
		
		_setup_filter_buttons()
		if btn_tab_radar:
			btn_tab_radar.pressed.connect(_on_tab_radar_pressed)
		if btn_tab_target:
			btn_tab_target.pressed.connect(_on_tab_target_pressed)
		if cast_button:
			cast_button.pressed.connect(_on_cast_button_pressed)
			
		_refresh_spell_list()
		display_spell(StateManager.selected_spell_id)

func _setup_filter_buttons() -> void:
	if btn_filter_all: btn_filter_all.pressed.connect(func() -> void: _set_filter("all"))
	if btn_filter_prep: btn_filter_prep.pressed.connect(func() -> void: _set_filter("prep"))
	if btn_filter_c: btn_filter_c.pressed.connect(func() -> void: _set_filter("0"))
	if btn_filter_1: btn_filter_1.pressed.connect(func() -> void: _set_filter("1"))
	if btn_filter_2: btn_filter_2.pressed.connect(func() -> void: _set_filter("2"))
	if btn_filter_3: btn_filter_3.pressed.connect(func() -> void: _set_filter("3"))

func _set_filter(filter_key: String) -> void:
	current_filter = filter_key
	_refresh_spell_list()

func _on_state_reloaded() -> void:
	_refresh_spell_list()
	display_spell(current_spell_id)

func _on_spell_selected(spell_id: String) -> void:
	current_spell_id = spell_id
	display_spell(spell_id)

func _refresh_spell_list() -> void:
	if not spell_list_vbox:
		return
		
	# Clear existing list items
	for child in spell_list_vbox.get_children():
		child.queue_free()
		
	var spells: Array = StateManager.spells
	for sp in spells:
		if not (sp is Dictionary):
			continue
			
		var sp_dict: Dictionary = sp
		var lvl: int = int(sp_dict.get("level", 0))
		var is_prep: bool = bool(sp_dict.get("is_prepared", false))
		
		# Apply filter
		if current_filter == "prep" and not is_prep:
			continue
		elif current_filter == "0" and lvl != 0:
			continue
		elif current_filter == "1" and lvl != 1:
			continue
		elif current_filter == "2" and lvl != 2:
			continue
		elif current_filter == "3" and lvl != 3:
			continue
			
		_create_spell_list_button(sp_dict)

func _get_level_color(lvl: int) -> Color:
	match lvl:
		1:
			return Color(0.0, 0.94, 1.0, 1.0)  # Cyan (#00f0ff)
		2:
			return Color(1.0, 0.72, 0.0, 1.0)  # Amber (#ffb700)
		3:
			return Color(1.0, 0.0, 0.5, 1.0)   # Magenta (#ff007f)
		_:
			return Color(0.9, 0.9, 0.86, 1.0)  # Off-white for Cantrips

func _create_spell_list_button(spell: Dictionary) -> void:
	var btn := Button.new()
	var sp_id: String = str(spell.get("id", ""))
	var sp_name: String = str(spell.get("name", "Unknown"))
	var lvl: int = int(spell.get("level", 0))
	var is_prep: bool = bool(spell.get("is_prepared", false))
	var is_conc: bool = bool(spell.get("is_concentration", false))
	
	var prefix: String = "[C]" if lvl == 0 else ("L%d" % lvl)
	var prep_tag: String = " *" if is_prep else ""
	var conc_tag: String = " (C)" if is_conc else ""
	
	btn.text = "%-4s %-20s%s%s" % [prefix, sp_name, prep_tag, conc_tag]
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.custom_minimum_size = Vector2(0, 34)
	
	var row_col: Color = _get_level_color(lvl)
	btn.add_theme_color_override("font_color", row_col)
	btn.add_theme_color_override("font_focus_color", row_col)
	btn.add_theme_color_override("font_hover_color", row_col.lightened(0.2))
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	
	btn.pressed.connect(func() -> void:
		StateManager.select_spell(sp_id)
	)
	
	spell_list_vbox.add_child(btn)

func display_spell(spell_id: String) -> void:
	var spell := StateManager.get_spell_by_id(spell_id)
	if spell.is_empty():
		return
		
	current_spell_id = spell_id
	var lvl: int = int(spell.get("level", 0))
	var is_prep: bool = bool(spell.get("is_prepared", false))
	var is_conc: bool = bool(spell.get("is_concentration", false))
	var is_rit: bool = bool(spell.get("is_ritual", false))
	
	# --- Header badges ---
	if spell_title:
		spell_title.text = str(spell.get("name", "")).to_upper()
		
	if level_badge:
		level_badge.text = "[CANTRIP]" if lvl == 0 else ("[LEVEL %d]" % lvl)
		level_badge.modulate = _get_level_color(lvl)
			
	if prep_badge: prep_badge.visible = is_prep
	if conc_badge: conc_badge.visible = is_conc
	if ritual_badge: ritual_badge.visible = is_rit
		
	# --- Telemetry row ---
	if meta_action: meta_action.text = "ACTION: " + str(spell.get("action_type", "-"))
	if meta_range: meta_range.text = "RANGE: " + str(spell.get("range", "-"))
	if meta_duration: meta_duration.text = "DURATION: " + str(spell.get("duration", "-"))
	if meta_components: meta_components.text = "COMP: " + str(spell.get("components", "-"))
	if meta_target: meta_target.text = "TARGET: " + str(spell.get("target", "-"))
	
	# --- Description label (top full-width quadrant) ---
	if desc_label:
		var effect_text: String = str(spell.get("effect", ""))
		var upcast_text: String = str(spell.get("upcast", ""))
		var archetype: String = str(spell.get("archetype", "utility_diagnostic")).to_upper()
		var school: String = str(spell.get("school", "")).to_upper()
		
		var full_bbcode := "[color=#00f0ff]// PROGRAM LOGIC & COMPILED PAYLOAD:[/color]\n"
		full_bbcode += "[color=#88aacc]ARCHETYPE: %s  |  SCHOOL: %s[/color]\n\n" % [archetype, school]
		
		var damage_info: Variant = spell.get("damage")
		if damage_info is Dictionary:
			full_bbcode += "[color=#ff5533]// DAMAGE VECTOR: %s %s (SAVE/CHECK: %s)[/color]\n\n" % [
				damage_info.get("dice", "-"),
				damage_info.get("type", "-"),
				damage_info.get("save", "-")
			]
			
		var area_info: Variant = spell.get("area")
		if area_info is Dictionary:
			full_bbcode += "[color=#ffaa00]// AREA GEOMETRY: %d-FT %s (ORIGIN: %s)[/color]\n\n" % [
				int(area_info.get("size_ft", 0)),
				str(area_info.get("shape", "-")).to_upper(),
				str(area_info.get("origin", "-")).to_upper()
			]
			
		full_bbcode += effect_text
		if upcast_text != "":
			full_bbcode += "\n\n[color=#ffaa00]// UPCAST REGISTER ALLOCATION:[/color]\n" + upcast_text
			
		desc_label.text = full_bbcode
	
	# --- Tactical Compilation Matrix (bottom-left quadrant) ---
	_update_tactical_matrix(spell)
	
	# --- Radar (bottom-right quadrant) ---
	_update_radar(spell)
	
	_update_cast_button_state()

func _update_tactical_matrix(spell: Dictionary) -> void:
	var archetype: String = str(spell.get("archetype", "utility_diagnostic")).replace("_", " ").to_upper()
	var hotfix_info: Variant = spell.get("hotfix_compatible")
	var side_effects: Variant = spell.get("side_effects")
	
	if tactical_archetype:
		tactical_archetype.text = "ARCHETYPE: " + archetype
	
	if tactical_calc:
		var save_dc: int = StateManager.get_spell_save_dc()
		var atk_bonus: int = StateManager.get_spell_attack_bonus()
		var damage_info: Variant = spell.get("damage")
		if damage_info is Dictionary:
			var save_type: String = str(damage_info.get("save", "")).to_upper()
			if save_type != "" and save_type != "-":
				tactical_calc.text = "SAVE DC: %d  //  ATK BONUS: +%d  //  SAVE: %s" % [save_dc, atk_bonus, save_type]
			else:
				tactical_calc.text = "SAVE DC: %d  //  ATK BONUS: +%d" % [save_dc, atk_bonus]
		else:
			tactical_calc.text = "SAVE DC: %d  //  ATK BONUS: +%d" % [save_dc, atk_bonus]
	
	# --- Decrypt module ---
	var can_dec: bool = false
	var decrypt_types: Array = []
	if hotfix_info is Dictionary:
		can_dec = bool(hotfix_info.get("allow_decrypt", false))
		var dt: Variant = hotfix_info.get("decrypt_types")
		if dt is Array:
			for t in dt:
				decrypt_types.append(str(t).to_upper())
	
	if tactical_decrypt:
		if can_dec:
			tactical_decrypt.text = "DECRYPT: [ARMED] — Elemental Transformation available"
			tactical_decrypt.modulate = Color(0.2, 1.0, 0.5, 1.0)
		else:
			tactical_decrypt.text = "DECRYPT: [LOCKED] — Not applicable to this routine"
			tactical_decrypt.modulate = Color(0.5, 0.5, 0.5, 1.0)
	
	if tactical_decrypt_types:
		if can_dec and not decrypt_types.is_empty():
			tactical_decrypt_types.text = "  TYPES: " + " / ".join(decrypt_types)
			tactical_decrypt_types.visible = true
		else:
			tactical_decrypt_types.text = ""
			tactical_decrypt_types.visible = false
	
	# --- Refactor module ---
	var can_ref: bool = false
	var refactor_shapes: Array = []
	if hotfix_info is Dictionary:
		can_ref = bool(hotfix_info.get("allow_refactor", false))
		var rs: Variant = hotfix_info.get("allowed_refactor_shapes")
		if rs is Array:
			for s in rs:
				refactor_shapes.append(str(s).to_upper())
	
	if tactical_refactor:
		if can_ref:
			tactical_refactor.text = "REFACTOR: [ARMED] — Geometry Shift available"
			tactical_refactor.modulate = Color(0.2, 1.0, 0.5, 1.0)
		else:
			tactical_refactor.text = "REFACTOR: [LOCKED] — Not applicable to this routine"
			tactical_refactor.modulate = Color(0.5, 0.5, 0.5, 1.0)
	
	if tactical_refactor_shapes:
		if can_ref and not refactor_shapes.is_empty():
			tactical_refactor_shapes.text = "  SHAPES: " + " / ".join(refactor_shapes)
			tactical_refactor_shapes.visible = true
		else:
			tactical_refactor_shapes.text = ""
			tactical_refactor_shapes.visible = false
	
	# --- Active buffer flags / side effects ---
	if tactical_buffs:
		var buffs_text: String = ""
		if side_effects is Array:
			var effect_tags: Array[String] = []
			for fx in side_effects:
				if fx is Dictionary:
					var fx_type: String = str(fx.get("type", ""))
					var fx_val: Variant = fx.get("value")
					match fx_type:
						"set_condition":
							effect_tags.append("FLAG: %s" % str(fx_val).to_upper())
						"modify_stat":
							var stat: String = str(fx.get("stat", "")).to_upper()
							effect_tags.append("BUFF: %s %s" % [stat, str(fx_val)])
						"activate_shader":
							effect_tags.append("SHADER: %s ON" % str(fx_val).to_upper())
						"set_expression":
							effect_tags.append("EXPR: %s" % str(fx_val).to_upper())
						_:
							effect_tags.append("FX: %s" % fx_type.to_upper())
			if not effect_tags.is_empty():
				buffs_text = "BUFFS: " + "  //  ".join(effect_tags)
		tactical_buffs.text = buffs_text
		tactical_buffs.visible = buffs_text != ""

func _on_tab_radar_pressed() -> void:
	current_radar_tab = "radar"
	_apply_radar_tab_selection()

func _on_tab_target_pressed() -> void:
	current_radar_tab = "target"
	_apply_radar_tab_selection()

func _apply_radar_tab_selection() -> void:
	if current_radar_tab == "radar":
		if card_radar_window: card_radar_window.visible = true
		if card_target_window: card_target_window.visible = false
		if btn_tab_radar: btn_tab_radar.modulate = Color(1.0, 1.0, 1.0, 1.0)
		if btn_tab_target: btn_tab_target.modulate = Color(0.6, 0.6, 0.6, 0.7)
	else:
		if card_radar_window: card_radar_window.visible = false
		if card_target_window: card_target_window.visible = true
		if btn_tab_radar: btn_tab_radar.modulate = Color(0.6, 0.6, 0.6, 0.7)
		if btn_tab_target: btn_tab_target.modulate = Color(1.0, 1.0, 1.0, 1.0)

func _update_radar(spell: Dictionary) -> void:
	var area_info: Variant = spell.get("area")
	var target_str := str(spell.get("target", "")).strip_edges()
	var range_str := str(spell.get("range", "30ft")).strip_edges()
	
	var has_aoe: bool = (area_info is Dictionary)
	var has_target: bool = (target_str != "")
	
	# Update target acquisition window
	if card_target_window:
		card_target_window.set_target_data(target_str, range_str)
		
	# Update AoE radar window
	var hotfix_info: Variant = spell.get("hotfix_compatible")
	var shapes_to_show: Array[String] = []
	var size_val: int = 20
	var orig_str: String = "point"
	
	if has_aoe:
		var default_sh := str((area_info as Dictionary).get("shape", "")).strip_edges().to_lower()
		if default_sh != "":
			shapes_to_show.append(default_sh)
		size_val = int((area_info as Dictionary).get("size_ft", 20))
		orig_str = str((area_info as Dictionary).get("origin", "point"))
		
	if hotfix_info is Dictionary:
		var allowed_ref: Variant = (hotfix_info as Dictionary).get("allowed_refactor_shapes")
		if allowed_ref is Array:
			for ref_sh in allowed_ref:
				var ref_clean := str(ref_sh).strip_edges().to_lower()
				if ref_clean != "" and not shapes_to_show.has(ref_clean):
					shapes_to_show.append(ref_clean)
					
	if card_radar_window:
		if shapes_to_show.is_empty():
			card_radar_window.set_shape_sequence(["reticle"], size_val, orig_str)
		else:
			card_radar_window.set_shape_sequence(shapes_to_show, size_val, orig_str)
			
	# Decide visibility & tabs
	if has_aoe and has_target:
		if radar_slot_tabs: radar_slot_tabs.visible = true
		_apply_radar_tab_selection()
	elif has_aoe:
		if radar_slot_tabs: radar_slot_tabs.visible = false
		if card_radar_window: card_radar_window.visible = true
		if card_target_window: card_target_window.visible = false
	else:
		if radar_slot_tabs: radar_slot_tabs.visible = false
		if card_radar_window: card_radar_window.visible = false
		if card_target_window: card_target_window.visible = true

func _update_cast_button_state() -> void:
	var spell := StateManager.get_spell_by_id(current_spell_id)
	if spell.is_empty():
		return
		
	var lvl: int = int(spell.get("level", 0))
	
	if lvl == 0:
		if cast_button:
			cast_button.disabled = false
			cast_button.text = "EXECUTE CANTRIP (NO SLOT)"
		if cast_status:
			cast_status.text = "STATUS: CANTRIP UNRESTRICTED"
			cast_status.modulate = Color(0.2, 1.0, 0.5, 1.0)
	else:
		var slot_key := str(lvl)
		var slots: Dictionary = StateManager.state.get("spell_slots", {})
		var cur_slots: int = int(slots.get(slot_key, {}).get("current", 0))
		var max_slots: int = int(slots.get(slot_key, {}).get("max", 0))
		
		if cur_slots > 0:
			if cast_button:
				cast_button.disabled = false
				cast_button.text = "EXECUTE ROUTINE (LVL %d SLOT: %d/%d)" % [lvl, cur_slots, max_slots]
			if cast_status:
				cast_status.text = "STATUS: READY FOR COMPILATION"
				cast_status.modulate = Color(0.2, 1.0, 0.5, 1.0)
		else:
			if cast_button:
				cast_button.disabled = true
				cast_button.text = "SLOT EXHAUSTED (0/%d AVAILABLE)" % max_slots
			if cast_status:
				cast_status.text = "ERR: LVL %d MATRIX DEPLETED" % lvl
				cast_status.modulate = Color(1.0, 0.25, 0.25, 1.0)

func _on_cast_button_pressed() -> void:
	StateManager.cast_spell(current_spell_id)
	_update_cast_button_state()
