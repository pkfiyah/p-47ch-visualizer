class_name StreamView
extends Control

## Top-level controller for Stream Window faceplate
## Sub-panels (CrtFace, StatsPanel, VitalsPanel, HardDriveArray) are self-contained

@onready var mage_armour_effect: ColorRect = $MageArmourEffect

var _armor_tween: Tween = null

func _ready() -> void:
	if not Engine.is_editor_hint():
		StateManager.condition_toggled.connect(_on_condition_toggled)
		StateManager.state_reloaded.connect(_sync_from_state)
		_sync_from_state()

func _sync_from_state() -> void:
	var conditions: Dictionary = StateManager.state.get("conditions", {})
	var is_active: bool = bool(conditions.get("mage_armor", false))
	_apply_mage_armor_effect(is_active, false)

func _on_condition_toggled(cond_name: StringName, active: bool) -> void:
	if cond_name == &"mage_armor":
		_apply_mage_armor_effect(active, true)

func _apply_mage_armor_effect(active: bool, animate: bool = true) -> void:
	if not mage_armour_effect:
		return
		
	if _armor_tween and _armor_tween.is_valid():
		_armor_tween.kill()
		
	if not animate:
		mage_armour_effect.visible = active
		mage_armour_effect.modulate.a = 1.0 if active else 0.0
		return
		
	if active:
		mage_armour_effect.visible = true
		mage_armour_effect.modulate.a = 0.0
		_armor_tween = create_tween()
		_armor_tween.tween_property(mage_armour_effect, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		_armor_tween = create_tween()
		_armor_tween.tween_property(mage_armour_effect, "modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_armor_tween.tween_callback(func() -> void:
			if mage_armour_effect:
				mage_armour_effect.visible = false
		)
