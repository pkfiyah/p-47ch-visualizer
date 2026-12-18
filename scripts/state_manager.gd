class_name StateManagerNode
extends Node

## Signals
signal hp_changed(current: int, max_hp: int, temp_hp: int)
signal damage_taken(amount: int, is_critical: bool)
signal healed(amount: int)
signal spell_slot_changed(level: int, current: int, max_slots: int)
signal condition_toggled(condition_name: StringName, active: bool)
signal expression_changed(expression_name: StringName)
signal boot_sequence_started()
signal terminal_log_added(message: String)
signal terminal_cleared()
signal screen_mode_changed(mode: StringName)
signal spell_selected(spell_id: String)
signal spell_cast_requested(spell_id: String, level: int)
signal spell_cast_executed(cast_event: Dictionary)
signal cast_fx_requested()
signal concentration_changed(active: bool, spell_name: String)
signal resources_changed(resource_name: StringName, current: Variant, max_val: Variant)
signal attuned_items_changed()
signal state_reloaded()
signal voice_level_changed(level: float)
signal mic_settings_changed(enabled: bool, gain: float, gate: float)
signal voice_test_requested()
signal grid_spike_started()
signal grid_spike_resolved(success: bool)
signal grid_spike_cancelled()
signal combat_mode_changed(active: bool)
signal initiative_changed(value: int)
signal action_economy_changed(action_avail: bool, bonus_avail: bool, reaction_avail: bool)
signal new_turn_started()

const SAVE_FILE_NAME: String = "p47ch_character_state.json"
const EDITOR_SAVE_PATH: String = "user://p47ch_character_state.json"
const DEFAULT_STATE_PATH: String = "res://data/default_character_state.json"
const SPELLS_PATH: String = "res://data/spells_database.json"
const SPELLS_RES_DIR: String = "res://data/spells"
const ITEMS_RES_DIR: String = "res://data/items"

var state: Dictionary = {}
var spell_resources: Array[SpellData] = []
var item_resources: Array[MagicItemData] = []
var active_concentration_spell: String = ""
var current_screen_mode: StringName = &"face"
var selected_spell_id: String = "debug"
var current_voice_level: float = 0.0
var is_grid_spiking: bool = false
var in_combat: bool = false
var initiative: int = 0

var _temp_expression_timer: SceneTreeTimer = null
var _baseline_expression: StringName = &"neutral"
var _pre_combat_expression: StringName = &"neutral"
var verbose_terminal_clutter: bool = false
var _reaction_handler: ReactionHandler = null

const JARGON_TEMPLATES: Array[String] = [
	"DMA // Reading Hyperpad memory allocation table: 0x7FFE_04A2 [OK]",
	"SPELL_COMPILER // Parsing somatic parameters: Verbal=FALSE, Somatic=TRUE",
	"CACHE // Arcane Recovery register poll: 3 slot-levels available",
	"SUBROUTINE // Function Patch beacon active (30ft range)",
	"DECRYPT // Hotfix bypass engine: Target damage resistance override armed",
	"REFACTOR // Hotfix geometry engine: Spatial fold 60ft beam ready",
	"SENSOR // Passive Perception pulse: threshold 17 [NOMINAL]",
	"SURGE // Lightning grounding shunt: 100% absorption capacity",
	"KERNEL // Anitron neural core temp: 38.2 C // Clockspeed: 4.7 GHz",
	"BUS_0x47 // Polling CH-01..06 servos: STR DEX CON INT WIS CHA [ALL NOMINAL]",
	"STACK // Allocating 256 bytes for d20 rolling arithmetic buffer",
	"GRID_SPIKE // Listening on wireless frequency 802.11-CYBER",
	"IO_SYNC // Synchronizing forearm datalink with internal datastore",
	"WATCHDOG // Diagnostic thread heartbeat: PING 4ms [ACK]",
	"MEM_DUMP // Page 0x0047_F00D: 4F 55 54 52 55 4E 20 4E 45 4F 4E",
	"PROTOCOL // Handshake established with Gridrunner subnet node #47",
	"ROM_PARITY // Checksum match: Anitron firmware v4.70.36b",
	"TELEMETRY // Core AC matrix: Base 10 + Dex 3 + Shielding = NOMINAL",
	"PWR_MGMT // Auxiliary power cell level: 98.4% // Efficiency: HIGH",
	"BUS_INT // Spiking Deck telemetry: High-bandwidth RF bridge armed",
	"LOG_DAEMON // Flushing auxiliary event buffer to non-volatile ROM",
	"SYS_DIAG // Subclass 'Hypercoder' logic units responding on interrupt 0x1A"
]

func _ready() -> void:
	_reaction_handler = ReactionHandler.new(self)
	load_state()

## Returns isolated save path for exported builds (next to the executable in save_data/)
## vs Godot editor testing (user://).
func get_save_path() -> String:
	if OS.has_feature("standalone"):
		var exe_dir: String = OS.get_executable_path().get_base_dir()
		return exe_dir.path_join("save_data").path_join(SAVE_FILE_NAME)
	return EDITOR_SAVE_PATH

func load_state() -> void:
	var save_path: String = get_save_path()
	var path_to_load: String = save_path if FileAccess.file_exists(save_path) else DEFAULT_STATE_PATH
	var file := FileAccess.open(path_to_load, FileAccess.READ)
	if not file:
		printerr("[StateManager] Failed to load state from: ", path_to_load)
		return
	
	var json_string := file.get_as_text()
	file.close()
	
	var json := JSON.new()
	var error := json.parse(json_string)
	if error != OK:
		printerr("[StateManager] JSON parse error: ", json.get_error_message())
		return
	
	if json.data is Dictionary:
		state = json.data
		_ensure_default_attuned_items()
		_ensure_default_combat_state()
		_sync_item_resources_from_state()
		_baseline_expression = StringName(state.get("display", {}).get("expression", "neutral"))
		current_screen_mode = &"terminal" if bool(state.get("display", {}).get("terminal_mode", false)) else &"face"
		var combat_info: Dictionary = state.get("combat", {})
		in_combat = bool(combat_info.get("in_combat", false))
		initiative = int(combat_info.get("initiative", 0))
		var conds: Dictionary = state.get("conditions", {})
		active_concentration_spell = str(conds.get("concentrating_spell", ""))
		_load_spells_database()
		print("[StateManager] Character state loaded successfully from: ", path_to_load)
		emit_all_states()
	else:
		printerr("[StateManager] Expected root dictionary in state file")

func _ensure_default_attuned_items() -> void:
	if state.has("attuned_items") and state["attuned_items"] is Array:
		return
	var def_file := FileAccess.open(DEFAULT_STATE_PATH, FileAccess.READ)
	if def_file:
		var def_json := JSON.new()
		if def_json.parse(def_file.get_as_text()) == OK and def_json.data is Dictionary:
			var def_items: Variant = (def_json.data as Dictionary).get("attuned_items", [])
			if def_items is Array:
				state["attuned_items"] = (def_items as Array).duplicate(true)
		def_file.close()

func _ensure_default_combat_state() -> void:
	if not state.has("combat") or not (state["combat"] is Dictionary):
		state["combat"] = {
			"in_combat": false,
			"initiative": 0,
			"action_available": true,
			"bonus_action_available": true,
			"reaction_available": true
		}
		return
	var c: Dictionary = state["combat"]
	if not c.has("in_combat"): c["in_combat"] = false
	if not c.has("initiative"): c["initiative"] = 0
	if not c.has("action_available"): c["action_available"] = true
	if not c.has("bonus_action_available"): c["bonus_action_available"] = true
	if not c.has("reaction_available"): c["reaction_available"] = true

func save_state() -> void:
	var items_out: Array = []
	for item_res: MagicItemData in item_resources:
		items_out.append(item_res.to_dict())
	state["attuned_items"] = items_out

	var save_path: String = get_save_path()
	if OS.has_feature("standalone"):
		var save_dir: String = save_path.get_base_dir()
		if not DirAccess.dir_exists_absolute(save_dir):
			DirAccess.make_dir_recursive_absolute(save_dir)
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if not file:
		printerr("[StateManager] Failed to save state to: ", save_path)
		return
	
	var json_string := JSON.stringify(state, "\t")
	file.store_string(json_string)
	file.close()
	print("[StateManager] State successfully saved to ", save_path)

func reset_to_defaults() -> void:
	var save_path: String = get_save_path()
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	load_state()

func emit_all_states() -> void:
	if _reaction_handler:
		_reaction_handler.set_suppressed(true)
	var vitals: Dictionary = state.get("vitals", {})
	hp_changed.emit(
		int(vitals.get("current_hp", 32)),
		int(vitals.get("max_hp", 32)),
		int(vitals.get("temp_hp", 0))
	)
	
	var spell_slots: Dictionary = state.get("spell_slots", {})
	for lvl_key: String in spell_slots.keys():
		var slot_info: Dictionary = spell_slots[lvl_key]
		spell_slot_changed.emit(
			int(slot_info.get("level", int(lvl_key))),
			int(slot_info.get("current", 0)),
			int(slot_info.get("max", 0))
		)
		
	var conditions: Dictionary = state.get("conditions", {})
	for cond: String in conditions.keys():
		condition_toggled.emit(StringName(cond), type_convert(conditions[cond], TYPE_BOOL))
		
	var display_info: Dictionary = state.get("display", {})
	expression_changed.emit(StringName(display_info.get("expression", "neutral")))
	screen_mode_changed.emit(current_screen_mode)
	concentration_changed.emit(bool(conditions.get("concentrating", false)), active_concentration_spell)
	spell_selected.emit(selected_spell_id)
	attuned_items_changed.emit()
	combat_mode_changed.emit(in_combat)
	initiative_changed.emit(initiative)
	var econ: Dictionary = get_action_economy()
	action_economy_changed.emit(
		bool(econ.get("action_available", true)),
		bool(econ.get("bonus_action_available", true)),
		bool(econ.get("reaction_available", true))
	)
	
	if _reaction_handler:
		_reaction_handler.set_suppressed(false)
	state_reloaded.emit()

# --- Health & Vitals Management ---

func apply_damage(amount: int) -> void:
	if amount <= 0:
		return
		
	var vitals: Dictionary = state.get("vitals", {})
	var current_hp: int = int(vitals.get("current_hp", 32))
	var temp_hp: int = int(vitals.get("temp_hp", 0))
	var remaining_damage: int = amount
	
	if temp_hp > 0:
		var absorbed: int = mini(temp_hp, remaining_damage)
		temp_hp -= absorbed
		remaining_damage -= absorbed
		vitals["temp_hp"] = temp_hp
		
	if remaining_damage > 0:
		current_hp = maxi(0, current_hp - remaining_damage)
		vitals["current_hp"] = current_hp
		
	state["vitals"] = vitals
	var max_hp: int = int(vitals.get("max_hp", 32))
	hp_changed.emit(current_hp, max_hp, temp_hp)
	
	var is_critical: bool = (amount >= 12) or (current_hp == 0)
	damage_taken.emit(amount, is_critical)
	save_state()

func apply_healing(amount: int) -> void:
	if amount <= 0:
		return
		
	var vitals: Dictionary = state.get("vitals", {})
	var current_hp: int = int(vitals.get("current_hp", 32))
	var max_hp: int = int(vitals.get("max_hp", 32))
	var temp_hp: int = int(vitals.get("temp_hp", 0))
	
	current_hp = mini(max_hp, current_hp + amount)
	vitals["current_hp"] = current_hp
	state["vitals"] = vitals
	
	hp_changed.emit(current_hp, max_hp, temp_hp)
	healed.emit(amount)
	save_state()

func set_temp_hp(amount: int) -> void:
	var vitals: Dictionary = state.get("vitals", {})
	vitals["temp_hp"] = maxi(0, amount)
	state["vitals"] = vitals
	hp_changed.emit(int(vitals.get("current_hp", 32)), int(vitals.get("max_hp", 32)), int(vitals["temp_hp"]))
	add_terminal_log("AUXILIARY SHIELDS UPDATED: %d TEMP HP" % amount)
	save_state()

func set_current_hp(value: int) -> void:
	var vitals: Dictionary = state.get("vitals", {})
	var max_hp: int = int(vitals.get("max_hp", 32))
	vitals["current_hp"] = clampi(value, 0, max_hp)
	state["vitals"] = vitals
	hp_changed.emit(int(vitals["current_hp"]), max_hp, int(vitals.get("temp_hp", 0)))
	save_state()

# --- Spell Slot Management (Hard Drive Bay) ---

func use_spell_slot(level: int) -> bool:
	var spell_slots: Dictionary = state.get("spell_slots", {})
	var key := str(level)
	if not spell_slots.has(key):
		return false
		
	var slot_info: Dictionary = spell_slots[key]
	var current: int = int(slot_info.get("current", 0))
	var max_slots: int = int(slot_info.get("max", 0))
	
	if current <= 0:
		add_terminal_log("ERR: SPELL SLOT LVL %d EXHAUSTED" % level)
		return false
		
	current -= 1
	slot_info["current"] = current
	spell_slots[key] = slot_info
	state["spell_slots"] = spell_slots
	
	spell_slot_changed.emit(level, current, max_slots)
	add_terminal_log("DISCHARGED LVL %d SPELL MATRIX. REMAINING: %d/%d" % [level, current, max_slots])
	save_state()
	return true

func restore_spell_slot(level: int) -> bool:
	var spell_slots: Dictionary = state.get("spell_slots", {})
	var key := str(level)
	if not spell_slots.has(key):
		return false
		
	var slot_info: Dictionary = spell_slots[key]
	var current: int = int(slot_info.get("current", 0))
	var max_slots: int = int(slot_info.get("max", 0))
	
	if current >= max_slots:
		return false
		
	current += 1
	slot_info["current"] = current
	spell_slots[key] = slot_info
	state["spell_slots"] = spell_slots
	
	spell_slot_changed.emit(level, current, max_slots)
	add_terminal_log("RECHARGED LVL %d SPELL MATRIX: %d/%d" % [level, current, max_slots])
	save_state()
	return true

func set_spell_slots(level: int, current: int) -> void:
	var spell_slots: Dictionary = state.get("spell_slots", {})
	var key := str(level)
	if not spell_slots.has(key):
		return
	var slot_info: Dictionary = spell_slots[key]
	var max_slots: int = int(slot_info.get("max", 0))
	slot_info["current"] = clampi(current, 0, max_slots)
	spell_slots[key] = slot_info
	state["spell_slots"] = spell_slots
	spell_slot_changed.emit(level, int(slot_info["current"]), max_slots)
	save_state()

# --- Rest Mechanics ---

func long_rest() -> void:
	var vitals: Dictionary = state.get("vitals", {})
	var max_hp: int = int(vitals.get("max_hp", 32))
	vitals["current_hp"] = max_hp
	vitals["temp_hp"] = 0
	vitals["hit_dice_current"] = int(vitals.get("hit_dice_total", 6))
	state["vitals"] = vitals
	
	var spell_slots: Dictionary = state.get("spell_slots", {})
	for key: String in spell_slots.keys():
		var slot_info: Dictionary = spell_slots[key]
		slot_info["current"] = slot_info.get("max", 0)
		spell_slots[key] = slot_info
		spell_slot_changed.emit(int(slot_info.get("level", int(key))), int(slot_info["current"]), int(slot_info["max"]))
	state["spell_slots"] = spell_slots
	
	var resources: Dictionary = state.get("resources", {})
	if resources.has("hotfix"):
		var hf_max: int = int(resources["hotfix"].get("max", 5))
		resources["hotfix"]["current"] = hf_max
		resources_changed.emit(&"hotfix", hf_max, hf_max)
	if resources.has("cache_refresh"):
		resources["cache_refresh"]["available"] = true
		resources_changed.emit(&"cache_refresh", true, true)
	state["resources"] = resources
	
	hp_changed.emit(max_hp, max_hp, 0)
	recharge_items_by_condition("Long Rest")
	recharge_items_by_condition("Dawn")
	set_expression(&"neutral", 0.0)
	add_terminal_log("LONG REST CYCLE COMPLETE: FULL RECHARGE")
	save_state()

func short_rest_cache_refresh(levels_to_restore: Array[int]) -> void:
	var resources: Dictionary = state.get("resources", {})
	if not resources.get("cache_refresh", {}).get("available", false):
		add_terminal_log("ERR: CACHE REFRESH ALREADY EXPENDED TODAY")
		return
	
	for lvl: int in levels_to_restore:
		restore_spell_slot(lvl)
		
	resources["cache_refresh"]["available"] = false
	state["resources"] = resources
	add_terminal_log("CACHE REFRESH EXECUTED: RECOVERED SPELL SLOTS")
	save_state()

# --- Conditions ---

func set_condition(cond_name: StringName, active: bool) -> void:
	var conditions: Dictionary = state.get("conditions", {})
	var key := String(cond_name)
	conditions[key] = active
	state["conditions"] = conditions
	condition_toggled.emit(cond_name, active)
	save_state()

# --- Expression & Terminal Screen ---

func set_expression(expr: StringName, temporary_duration: float = 0.0) -> void:
	if _temp_expression_timer:
		_temp_expression_timer = null
		
	var target_expr := expr
	if target_expr == &"sleeping":
		target_expr = &"offline"
		
	var prev_expr := _baseline_expression
	
	# Detect wake up / boot sequence from dead or sleeping
	if target_expr == &"neutral" and (prev_expr == &"dead" or prev_expr == &"offline"):
		boot_sequence_started.emit()
		
	var display_info: Dictionary = state.get("display", {})
	display_info["expression"] = String(target_expr)
	state["display"] = display_info
	expression_changed.emit(target_expr)
	
	if temporary_duration > 0.0:
		_temp_expression_timer = get_tree().create_timer(temporary_duration)
		_temp_expression_timer.timeout.connect(func() -> void:
			if state.get("vitals", {}).get("current_hp", 1) == 0:
				set_expression(&"dead", 0.0)
			else:
				set_expression(_baseline_expression, 0.0)
		)
	else:
		_baseline_expression = target_expr
		save_state()

func trigger_boot_sequence() -> void:
	boot_sequence_started.emit()
	set_expression(&"neutral", 0.0)

func test_cast_fx() -> void:
	cast_fx_requested.emit()
	var test_event := {
		"spell_id": "debug",
		"spell_name": "PSYCHEDELIC_WARP",
		"is_test_fx": true,
		"level": 1,
		"is_upcast": false,
		"damage": null,
		"area": {"shape": "cube", "size_ft": 20, "origin": "point"},
		"target": "All visible targets",
		"range": "60ft",
		"school": "Evocation"
	}
	spell_cast_executed.emit(test_event)

func add_terminal_log(message: String) -> void:
	var display_info: Dictionary = state.get("display", {})
	var history: Array = display_info.get("terminal_history", [])
	history.append(message)
	if history.size() > 50:
		history.pop_front()
	display_info["terminal_history"] = history
	state["display"] = display_info
	terminal_log_added.emit(message)

func clear_terminal() -> void:
	var display_info: Dictionary = state.get("display", {})
	display_info["terminal_history"] = []
	state["display"] = display_info
	terminal_cleared.emit()
	save_state()

func reset_terminal_boot() -> void:
	var default_boot: Array = [
		"P-47CH CORE OS v4.7-CYBER [REV 2026.10]",
		"INITIALIZING NEURAL LINK & FOREARM HYPERPAD...",
		"BUS ARBITRATION: STABLE // ALL 6 CHANNELS ONLINE",
		"CORE SYSTEM STATUS: NOMINAL (32/32 HP)",
		"HYPERPAD DATALINK ESTABLISHED // READY"
	]
	var display_info: Dictionary = state.get("display", {})
	display_info["terminal_history"] = default_boot.duplicate()
	state["display"] = display_info
	terminal_cleared.emit()
	for line in default_boot:
		terminal_log_added.emit(line)
	save_state()

func inject_terminal_jargon(count: int = 1) -> void:
	for i in range(count):
		var line: String = JARGON_TEMPLATES.pick_random()
		add_terminal_log(line)

# --- Spells & Screen Mode Management ---

func _load_spells_database() -> void:
	spell_resources.clear()
	var by_id: Dictionary = {}

	if FileAccess.file_exists(SPELLS_PATH):
		var file := FileAccess.open(SPELLS_PATH, FileAccess.READ)
		if file:
			var text := file.get_as_text()
			file.close()
			var json := JSON.new()
			if json.parse(text) == OK and json.data is Array:
				for entry_var in json.data as Array:
					if entry_var is Dictionary:
						var sp_res: SpellData = SpellData.from_dict(entry_var as Dictionary)
						if sp_res.id != "":
							by_id[sp_res.id] = sp_res
			else:
				printerr("[StateManager] Failed to parse spells database")
	else:
		printerr("[StateManager] Spells database not found at: ", SPELLS_PATH)

	# Load/merge any .tres/.res SpellData resources in res://data/spells/
	if DirAccess.dir_exists_absolute(SPELLS_RES_DIR):
		var dir := DirAccess.open(SPELLS_RES_DIR)
		if dir:
			dir.list_dir_begin()
			var fname: String = dir.get_next()
			while fname != "":
				if not dir.current_is_dir() and (fname.ends_with(".tres") or fname.ends_with(".res")):
					var res := ResourceLoader.load(SPELLS_RES_DIR.path_join(fname))
					if res is SpellData and (res as SpellData).id != "":
						var sp_res: SpellData = res as SpellData
						by_id[sp_res.id] = sp_res
				fname = dir.get_next()
			dir.list_dir_end()

	for key in by_id.keys():
		var sp_res: SpellData = by_id[key]
		spell_resources.append(sp_res)
	print("[StateManager] Loaded %d spells (JSON + Resource layer)" % spell_resources.size())

func get_spell_resource(spell_id: String) -> SpellData:
	for sp_res: SpellData in spell_resources:
		if sp_res.id == spell_id:
			return sp_res
	return null

func export_spells_to_json(target_path: String = SPELLS_PATH) -> bool:
	var out_arr: Array[Dictionary] = []
	for sp_res: SpellData in spell_resources:
		out_arr.append(sp_res.to_dict())
	var file := FileAccess.open(target_path, FileAccess.WRITE)
	if not file:
		printerr("[StateManager] Failed to write spells JSON to: ", target_path)
		return false
	file.store_string(JSON.stringify(out_arr, "  "))
	file.close()
	return true

func _sync_item_resources_from_state() -> void:
	item_resources.clear()
	var items_raw: Variant = state.get("attuned_items", [])
	var items_arr: Array = items_raw if items_raw is Array else []
	var known_ids: Dictionary = {}

	for item_var in items_arr:
		if item_var is Dictionary:
			var item_res: MagicItemData = MagicItemData.from_dict(item_var as Dictionary)
			if item_res.id != "":
				known_ids[item_res.id] = true
			item_resources.append(item_res)

	# Discover any .tres/.res MagicItemData resources in res://data/items/
	if DirAccess.dir_exists_absolute(ITEMS_RES_DIR):
		var dir := DirAccess.open(ITEMS_RES_DIR)
		if dir:
			dir.list_dir_begin()
			var fname: String = dir.get_next()
			while fname != "":
				if not dir.current_is_dir() and (fname.ends_with(".tres") or fname.ends_with(".res")):
					var res := ResourceLoader.load(ITEMS_RES_DIR.path_join(fname))
					if res is MagicItemData and (res as MagicItemData).id != "":
						var item_res: MagicItemData = res as MagicItemData
						if not known_ids.has(item_res.id):
							known_ids[item_res.id] = true
							item_resources.append(item_res)
				fname = dir.get_next()
			dir.list_dir_end()

func set_screen_mode(mode: StringName) -> void:
	current_screen_mode = mode
	var display_info: Dictionary = state.get("display", {})
	display_info["terminal_mode"] = (mode == &"terminal")
	state["display"] = display_info
	screen_mode_changed.emit(mode)
	save_state()

func toggle_screen_mode() -> void:
	match current_screen_mode:
		&"face": set_screen_mode(&"terminal")
		&"terminal": set_screen_mode(&"hyperpad")
		&"hyperpad": set_screen_mode(&"tactical")
		&"tactical": set_screen_mode(&"face")
		_: set_screen_mode(&"face")

func select_spell(spell_id: String) -> void:
	selected_spell_id = spell_id
	spell_selected.emit(spell_id)

func cast_spell(spell_id: String, cast_level: int = -1, hotfix_params: Dictionary = {}) -> bool:
	var spell: SpellData = get_spell_resource(spell_id)
	if spell == null:
		add_terminal_log("ERR: SPELL ID '%s' NOT FOUND IN HYPERPAD" % spell_id)
		return false
		
	var base_lvl: int = spell.level
	var effective_lvl: int = base_lvl if cast_level < 0 else cast_level
	var spell_name: String = spell.name if spell.name != "" else spell_id
	var archetype: String = spell.archetype if spell.archetype != "" else "utility_diagnostic"
	
	# 1. Spell Slot Validation & Consumption
	if effective_lvl > 0:
		var slot_used := use_spell_slot(effective_lvl)
		if not slot_used:
			add_terminal_log("ERR: CANNOT EXECUTE [%s] // LVL %d EXHAUSTED" % [spell_name.to_upper(), effective_lvl])
			return false
	
	# 2. Hotfix Evaluation (Decrypt & Refactor)
	var is_hotfix: bool = bool(hotfix_params.get("active", false))
	var decrypt_type: String = str(hotfix_params.get("decrypt_type", ""))
	var refactor_shape: String = str(hotfix_params.get("refactor_shape", ""))
	var refactor_range: String = str(hotfix_params.get("refactor_range", ""))
	
	if is_hotfix:
		var resources: Dictionary = state.get("resources", {})
		var hf: Dictionary = resources.get("hotfix", {})
		var hf_cur: int = int(hf.get("current", 0))
		var hf_max: int = int(hf.get("max", 5))
		
		if hf_cur <= 0:
			add_terminal_log("WARN: HOTFIX REGISTERS DEPLETED (0/%d USES) // DEFAULTING TO STANDARD COMPILATION" % hf_max)
			is_hotfix = false
		else:
			hf_cur -= 1
			hf["current"] = hf_cur
			resources["hotfix"] = hf
			state["resources"] = resources
			resources_changed.emit(&"hotfix", hf_cur, hf_max)
			add_terminal_log("HOTFIX ENGAGED // REGISTERS: %d/%d REMAINING" % [hf_cur, hf_max])
			
			if decrypt_type != "":
				var orig_type: String = str(spell.damage.get("type", "Standard")) if not spell.damage.is_empty() else ""
				add_terminal_log("HOTFIX-DECRYPT // DAMAGE OVERRIDE: %s -> [%s]" % [orig_type.to_upper(), decrypt_type.to_upper()])
				
			if refactor_shape != "":
				add_terminal_log("HOTFIX-REFACTOR // GEOMETRY OVERRIDE -> [%s]" % refactor_shape.to_upper())
			if refactor_range != "":
				add_terminal_log("HOTFIX-REFACTOR // SPATIAL RANGE EXTENDED -> [%s]" % refactor_range.to_upper())

	# 3. Concentration Management
	if spell.is_concentration:
		if active_concentration_spell != "" and active_concentration_spell != spell_name:
			add_terminal_log("DE-SYNC PREVIOUS FOCUS: [%s]" % active_concentration_spell.to_upper())
		active_concentration_spell = spell_name
		set_condition(&"concentrating", true)
		var conds: Dictionary = state.get("conditions", {})
		conds["concentrating_spell"] = spell_name
		state["conditions"] = conds
		concentration_changed.emit(true, spell_name)
		add_terminal_log("LINK LOCKED // CONCENTRATING ON [%s]" % spell_name.to_upper())

	# 4. State-Mutating Side Effects Execution
	var side_effects: Dictionary = spell.side_effects
	var toggle_cond: String = str(side_effects.get("toggle_condition", ""))
	if toggle_cond != "" and toggle_cond != "concentrating":
		set_condition(StringName(toggle_cond), true)
		
	var temp_hp: int = int(side_effects.get("temp_hp_granted", 0))
	if temp_hp > 0:
		set_temp_hp(temp_hp)

	# 5. Prepare and Dispatch Cast Event
	var effective_damage: Variant = spell.damage.duplicate(true) if not spell.damage.is_empty() else null
	if is_hotfix and decrypt_type != "" and (effective_damage is Dictionary):
		(effective_damage as Dictionary)["type"] = decrypt_type
		
	var effective_area: Variant = spell.area.duplicate(true) if not spell.area.is_empty() else null
	if is_hotfix and refactor_shape != "":
		var area_dict: Dictionary = (effective_area as Dictionary) if (effective_area is Dictionary) else {}
		area_dict["shape"] = refactor_shape
		if not area_dict.has("size_ft"):
			area_dict["size_ft"] = 20
		effective_area = area_dict

	var cast_event: Dictionary = {
		"spell_id": spell_id,
		"spell_name": spell_name,
		"base_level": base_lvl,
		"cast_level": effective_lvl,
		"archetype": archetype,
		"is_upcast": (effective_lvl > base_lvl),
		"area": effective_area,
		"damage": effective_damage,
		"target": spell.target,
		"range": spell.range,
		"fx_profile": spell.fx_profile.duplicate(true),
		"side_effects": side_effects.duplicate(true),
		"hotfix_active": is_hotfix,
		"decrypt_type": decrypt_type,
		"refactor_shape": refactor_shape,
		"refactor_range": refactor_range
	}

	spell_cast_requested.emit(spell_id, effective_lvl)
	spell_cast_executed.emit(cast_event)
	save_state()
	return true

func break_concentration() -> void:
	var was_concentrating := bool(state.get("conditions", {}).get("concentrating", false))
	if was_concentrating or active_concentration_spell != "":
		active_concentration_spell = ""
		var conds: Dictionary = state.get("conditions", {})
		conds["concentrating"] = false
		conds["concentrating_spell"] = ""
		state["conditions"] = conds
		condition_toggled.emit(&"concentrating", false)
		concentration_changed.emit(false, "")
		add_terminal_log("ALERT // CONCENTRATION LINK BROKEN / DE-SYNCHRONIZED")
		save_state()

# --- Attuned Magic Items & Derived Modifier Calculations ---

func get_item_resources() -> Array[MagicItemData]:
	return item_resources

func set_item_attuned(item_id: String, active: bool) -> void:
	for item_res: MagicItemData in item_resources:
		if item_res.id == item_id:
			if item_res.attuned == active:
				return
			item_res.attuned = active
			add_terminal_log("GEAR // [%s] %s (%s)" % [
				item_res.name.to_upper(),
				"ATTUNED [ONLINE]" if active else "UNATTUNED [OFFLINE]",
				item_res.summary
			])
			attuned_items_changed.emit()
			save_state()
			return

func get_attuned_modifier_total(modifier_key: String) -> int:
	var total: int = 0
	for item_res: MagicItemData in item_resources:
		total += item_res.get_modifier(modifier_key)
	return total

func get_attuned_modifier_sources(modifier_key: String) -> Array[String]:
	var sources: Array[String] = []
	for item_res: MagicItemData in item_resources:
		var val: int = item_res.get_modifier(modifier_key)
		if val != 0:
			sources.append("%+d (%s)" % [val, item_res.name])
	return sources

func use_item_charge(item_id: String, amount: int = 1) -> bool:
	for item_res: MagicItemData in item_resources:
		if item_res.id == item_id:
			if not item_res.use_charge(amount):
				add_terminal_log("ERR // [%s] INSUFFICIENT CHARGES (%d/%d)" % [item_res.name.to_upper(), item_res.charges_current, item_res.charges_max])
				return false
			add_terminal_log("GEAR // [%s] EXPENDED %d CHARGE(S) (%d/%d REM)" % [item_res.name.to_upper(), amount, item_res.charges_current, item_res.charges_max])
			attuned_items_changed.emit()
			save_state()
			return true
	return false

func restore_item_charge(item_id: String, amount: int = 1) -> bool:
	for item_res: MagicItemData in item_resources:
		if item_res.id == item_id:
			if not item_res.has_charges() or item_res.charges_current >= item_res.charges_max:
				return false
			item_res.restore_charges(amount)
			add_terminal_log("GEAR // [%s] RECHARGED (%d/%d)" % [item_res.name.to_upper(), item_res.charges_current, item_res.charges_max])
			attuned_items_changed.emit()
			save_state()
			return true
	return false

func recharge_items_by_condition(condition: String) -> void:
	var changed: bool = false
	for item_res: MagicItemData in item_resources:
		if item_res.has_charges() and item_res.recharge_condition.to_lower() == condition.to_lower():
			if item_res.charges_current < item_res.charges_max:
				item_res.restore_charges(-1)
				changed = true
	if changed:
		add_terminal_log("GEAR // RECHARGED ITEMS FOR [%s]" % condition.to_upper())
		attuned_items_changed.emit()

func get_armor_class() -> int:
	var conditions: Dictionary = state.get("conditions", {})
	var dex_mod: int = int(state.get("abilities", {}).get("DEX", {}).get("modifier", 3))
	var base_ac: int = 13 if bool(conditions.get("mage_armor", false)) else 10
	return base_ac + dex_mod + get_attuned_modifier_total("ac")

func get_saving_throw_bonus(stat_key: String) -> int:
	var abilities: Dictionary = state.get("abilities", {})
	var data: Dictionary = abilities.get(stat_key, {})
	var mod: int = int(data.get("modifier", 0))
	var is_prof: bool = bool(data.get("save_proficient", false))
	var prof_bonus: int = int(state.get("vitals", {}).get("proficiency_bonus", 3))
	return mod + (prof_bonus if is_prof else 0) + get_attuned_modifier_total("saving_throws")

func get_spell_save_dc() -> int:
	var prof_bonus: int = int(state.get("vitals", {}).get("proficiency_bonus", 3))
	var int_mod: int = int(state.get("abilities", {}).get("INT", {}).get("modifier", 5))
	return 8 + prof_bonus + int_mod + get_attuned_modifier_total("spell_save_dc")

func get_spell_attack_bonus() -> int:
	var prof_bonus: int = int(state.get("vitals", {}).get("proficiency_bonus", 3))
	var int_mod: int = int(state.get("abilities", {}).get("INT", {}).get("modifier", 5))
	return prof_bonus + int_mod + get_attuned_modifier_total("spell_attack")

func set_voice_level(level: float) -> void:
	var clamped: float = clampf(level, 0.0, 1.0)
	if is_equal_approx(clamped, current_voice_level):
		return
	current_voice_level = clamped
	voice_level_changed.emit(current_voice_level)

func get_mic_settings() -> Dictionary:
	var audio: Dictionary = state.get("audio", {})
	return {
		"mic_enabled": bool(audio.get("mic_enabled", false)),
		"mic_gain": float(audio.get("mic_gain", 2.5)),
		"mic_gate": float(audio.get("mic_gate", 0.03))
	}

func set_mic_settings(enabled: bool, gain: float, gate: float) -> void:
	if not state.has("audio") or not (state["audio"] is Dictionary):
		state["audio"] = {}
	var audio: Dictionary = state["audio"]
	audio["mic_enabled"] = enabled
	audio["mic_gain"] = clampf(gain, 0.5, 10.0)
	audio["mic_gate"] = clampf(gate, 0.0, 0.25)
	save_state()
	mic_settings_changed.emit(enabled, float(audio["mic_gain"]), float(audio["mic_gate"]))

func trigger_voice_test() -> void:
	voice_test_requested.emit()

func start_grid_spike() -> void:
	is_grid_spiking = true
	if current_screen_mode != &"face":
		set_screen_mode(&"face")
	add_terminal_log(">> GRID SPIKE // INTRUSION PROTOCOL INITIATED — DEFRAG BUSY...")
	grid_spike_started.emit()

func resolve_grid_spike(success: bool) -> void:
	is_grid_spiking = false
	if success:
		add_terminal_log(">> GRID SPIKE // ACCESS GRANTED — NODE COMPROMISED")
	else:
		add_terminal_log(">> GRID SPIKE // INTRUSION REJECTED — ICE COUNTERMEASURE")
	grid_spike_resolved.emit(success)

func cancel_grid_spike() -> void:
	if not is_grid_spiking:
		return
	is_grid_spiking = false
	add_terminal_log(">> GRID SPIKE // LINK ABORTED")
	grid_spike_cancelled.emit()

# --- Combat State, Initiative & Action Economy ---

func set_combat_mode(active: bool) -> void:
	if in_combat == active:
		return
	in_combat = active
	_ensure_default_combat_state()
	var combat_info: Dictionary = state["combat"]
	combat_info["in_combat"] = active
	if active:
		combat_info["action_available"] = true
		combat_info["bonus_action_available"] = true
		combat_info["reaction_available"] = true
		if _baseline_expression != &"combat" and _baseline_expression != &"dead" and _baseline_expression != &"offline":
			_pre_combat_expression = _baseline_expression
		add_terminal_log("ALERT // COMBAT MODE ENGAGED [INIT: %d]" % initiative)
	else:
		add_terminal_log("STATUS // RETURNING TO IDLE STANDBY")
	state["combat"] = combat_info
	combat_mode_changed.emit(active)
	action_economy_changed.emit(
		bool(combat_info.get("action_available", true)),
		bool(combat_info.get("bonus_action_available", true)),
		bool(combat_info.get("reaction_available", true))
	)
	if active:
		if _baseline_expression != &"dead" and _baseline_expression != &"offline":
			set_expression(&"combat", 0.0)
	else:
		if _baseline_expression == &"combat":
			set_expression(_pre_combat_expression, 0.0)
	save_state()

func set_initiative(value: int) -> void:
	initiative = value
	_ensure_default_combat_state()
	var combat_info: Dictionary = state["combat"]
	combat_info["initiative"] = value
	state["combat"] = combat_info
	initiative_changed.emit(value)
	save_state()

func get_action_economy() -> Dictionary:
	_ensure_default_combat_state()
	var combat_info: Dictionary = state["combat"]
	return {
		"action_available": bool(combat_info.get("action_available", true)),
		"bonus_action_available": bool(combat_info.get("bonus_action_available", true)),
		"reaction_available": bool(combat_info.get("reaction_available", true))
	}

func set_action_available(action_type: StringName, available: bool) -> void:
	_ensure_default_combat_state()
	var combat_info: Dictionary = state["combat"]
	match action_type:
		&"action":
			combat_info["action_available"] = available
		&"bonus_action":
			combat_info["bonus_action_available"] = available
		&"reaction":
			combat_info["reaction_available"] = available
		_:
			return
	state["combat"] = combat_info
	action_economy_changed.emit(
		bool(combat_info.get("action_available", true)),
		bool(combat_info.get("bonus_action_available", true)),
		bool(combat_info.get("reaction_available", true))
	)
	save_state()

func start_new_turn() -> void:
	_ensure_default_combat_state()
	var combat_info: Dictionary = state["combat"]
	combat_info["action_available"] = true
	combat_info["bonus_action_available"] = true
	combat_info["reaction_available"] = true
	state["combat"] = combat_info
	action_economy_changed.emit(true, true, true)
	new_turn_started.emit()
	add_terminal_log("COMBAT // NEW TURN — ACTION ECONOMY RESET")
	save_state()
