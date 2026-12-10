class_name ReactionHandler
extends RefCounted

## Handles visual expression triggers and terminal log side effects in response
## to StateManager domain signals, keeping StateManager mutators focused on state.

var _state_manager: StateManagerNode = null
var _suppressed: bool = false
var _was_at_zero_hp: bool = false

func _init(state_manager: StateManagerNode) -> void:
	_state_manager = state_manager
	_state_manager.hp_changed.connect(_on_hp_changed)
	_state_manager.damage_taken.connect(_on_damage_taken)
	_state_manager.healed.connect(_on_healed)
	_state_manager.condition_toggled.connect(_on_condition_toggled)
	_state_manager.spell_cast_executed.connect(_on_spell_cast_executed)

func set_suppressed(suppressed: bool) -> void:
	_suppressed = suppressed

func _on_hp_changed(current: int, _max_hp: int, _temp_hp: int) -> void:
	if current == 0:
		_was_at_zero_hp = true

func _on_damage_taken(amount: int, is_critical: bool) -> void:
	if _suppressed:
		return
	var current_hp: int = int(_state_manager.state.get("vitals", {}).get("current_hp", 0))
	if current_hp == 0:
		_state_manager.set_expression(&"dead", 0.0)
		_state_manager.add_terminal_log("CRITICAL ERROR: SYSTEM UNRESPONSIVE (0 HP) // LIFE SUPPORT ENGAGED")
	elif is_critical:
		_state_manager.set_expression(&"glitch", 2.0)
		_state_manager.add_terminal_log("WARNING: MAJOR INTEGRITY BREACH -%d HP" % amount)
	else:
		_state_manager.set_expression(&"glitch", 0.8)
		_state_manager.add_terminal_log("SYSTEM WARNING: DAMAGE DETECTED -%d HP" % amount)

func _on_healed(amount: int) -> void:
	if _suppressed:
		return
	var current_hp: int = int(_state_manager.state.get("vitals", {}).get("current_hp", 0))
	if _was_at_zero_hp and current_hp > 0:
		_was_at_zero_hp = false
		_state_manager.set_expression(&"neutral", 0.0)
		_state_manager.add_terminal_log("REBOOT SUCCESSFUL: CORE ONLINE (+%d HP)" % amount)
	else:
		_was_at_zero_hp = (current_hp == 0)
		_state_manager.set_expression(&"happy", 1.5)
		_state_manager.add_terminal_log("RESTORATION COMPLETE: +%d HP" % amount)

func _on_condition_toggled(cond_name: StringName, active: bool) -> void:
	if _suppressed:
		return
	_state_manager.add_terminal_log("STATUS FLAG '%s' SET TO %s" % [String(cond_name).to_upper(), str(active).to_upper()])

func _on_spell_cast_executed(cast_event: Dictionary) -> void:
	if _suppressed:
		return
	if bool(cast_event.get("is_test_fx", false)):
		_state_manager.add_terminal_log(">> SPELL RUNTIME INITIATED // PSYCHEDELIC OUTRUN VECTOR ENGAGED")
		return

	var side_effects_raw: Variant = cast_event.get("side_effects", {})
	var side_effects: Dictionary = side_effects_raw as Dictionary if side_effects_raw is Dictionary else {}
	var expr: String = str(side_effects.get("expression_trigger", ""))
	var expr_dur: float = float(side_effects.get("expression_duration", 1.2))
	if expr != "":
		_state_manager.set_expression(StringName(expr), expr_dur)

	var notice: String = str(side_effects.get("terminal_notice", ""))
	if notice != "":
		_state_manager.add_terminal_log(notice)

	var spell_name: String = str(cast_event.get("spell_name", ""))
	var effective_lvl: int = int(cast_event.get("cast_level", 0))
	_state_manager.add_terminal_log("EXEC COMPILER // [%s] (%s) | DC %d / ATK +%d [STATUS: OK]" % [
		spell_name.to_upper(),
		("CANTRIP" if effective_lvl == 0 else ("SLOT LVL %d" % effective_lvl)),
		_state_manager.get_spell_save_dc(),
		_state_manager.get_spell_attack_bonus()
	])
