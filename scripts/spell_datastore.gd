class_name SpellDatastore
extends Control

## UI component displaying P-47CH's Hyperpad Spell Matrix and detailed spell rules cards

@onready var spell_list_vbox: VBoxContainer = %SpellListVBox
@onready var spell_title: Label = %SpellTitle
@onready var level_badge: Label = %LevelBadge
@onready var prep_badge: Label = %PrepBadge
@onready var conc_badge: Label = %ConcBadge
@onready var ritual_badge: Label = %RitualBadge

@onready var meta_action: Label = %MetaAction
@onready var meta_range: Label = %MetaRange
@onready var meta_duration: Label = %MetaDuration
@onready var meta_components: Label = %MetaComponents
@onready var meta_target: Label = %MetaTarget

@onready var desc_label: RichTextLabel = %DescLabel
@onready var cast_button: Button = %CastButton
@onready var cast_status: Label = %CastStatus

# Filter buttons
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
		StateManager.spell_selected.connect(_on_spell_selected)
		StateManager.spell_slot_changed.connect(func(_l: int, _c: int, _m: int) -> void: _update_cast_button_state())
		StateManager.concentration_changed.connect(func(_a: bool, _s: String) -> void: _update_cast_button_state())
		
		_setup_filter_buttons()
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
	
	if spell_title:
		spell_title.text = str(spell.get("name", "")).to_upper()
		
	if level_badge:
		if lvl == 0:
			level_badge.text = "[CANTRIP]"
			level_badge.modulate = Color(0.2, 0.95, 1.0, 1.0)
		else:
			level_badge.text = "[LEVEL %d]" % lvl
			level_badge.modulate = Color(1.0, 0.75, 0.1, 1.0)
			
	if prep_badge:
		prep_badge.visible = is_prep
	if conc_badge:
		conc_badge.visible = is_conc
	if ritual_badge:
		ritual_badge.visible = is_rit
		
	if meta_action: meta_action.text = "ACTION: " + str(spell.get("action_type", "-"))
	if meta_range: meta_range.text = "RANGE: " + str(spell.get("range", "-"))
	if meta_duration: meta_duration.text = "DURATION: " + str(spell.get("duration", "-"))
	if meta_components: meta_components.text = "COMP: " + str(spell.get("components", "-"))
	if meta_target: meta_target.text = "TARGET: " + str(spell.get("target", "-"))
	
	if desc_label:
		var effect_text: String = str(spell.get("effect", ""))
		var upcast_text: String = str(spell.get("upcast", ""))
		
		var full_bbcode := "[color=#00f0ff]// PROGRAM LOGIC & COMPILED PAYLOAD:[/color]\n\n"
		full_bbcode += effect_text
		if upcast_text != "":
			full_bbcode += "\n\n[color=#ffaa00]// UPCAST REGISTER ALLOCATION:[/color]\n" + upcast_text
			
		desc_label.text = full_bbcode
		
	_update_cast_button_state()

func _update_cast_button_state() -> void:
	var spell := StateManager.get_spell_by_id(current_spell_id)
	if spell.is_empty():
		return
		
	var lvl: int = int(spell.get("level", 0))
	var spell_name: String = str(spell.get("name", ""))
	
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
