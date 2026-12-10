class_name StreamView
extends Control

## Top-level controller for Stream Window faceplate.
## Sub-panels (CrtFace, StatsPanel, HardDriveArray) are self-contained.

@onready var mage_armour_effect: ColorRect = $MageArmourEffect

var _condition_overlays: Dictionary = {}
var _overlay_tweens: Dictionary = {}

func _ready() -> void:
	_register_overlays()
	if not Engine.is_editor_hint():
		StateManager.condition_toggled.connect(_on_condition_toggled)
		StateManager.state_reloaded.connect(_sync_from_state)
		_sync_from_state()

func _register_overlays() -> void:
	_condition_overlays.clear()
	if mage_armour_effect:
		_condition_overlays[&"mage_armor"] = mage_armour_effect

func _sync_from_state() -> void:
	var conditions: Dictionary = StateManager.state.get("conditions", {})
	for cond_key: StringName in _condition_overlays.keys():
		var is_active: bool = bool(conditions.get(String(cond_key), false))
		_apply_overlay(cond_key, is_active, false)

func _on_condition_toggled(cond_name: StringName, active: bool) -> void:
	if _condition_overlays.has(cond_name):
		_apply_overlay(cond_name, active, true)

func _apply_overlay(cond_name: StringName, active: bool, animate: bool = true) -> void:
	var overlay: CanvasItem = _condition_overlays.get(cond_name) as CanvasItem
	if not overlay:
		return

	var prev_tween: Tween = _overlay_tweens.get(cond_name) as Tween
	if prev_tween and prev_tween.is_valid():
		prev_tween.kill()

	if not animate:
		overlay.visible = active
		overlay.modulate.a = 1.0 if active else 0.0
		return

	var tw: Tween = create_tween()
	_overlay_tweens[cond_name] = tw
	if active:
		overlay.visible = true
		overlay.modulate.a = 0.0
		tw.tween_property(overlay, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		tw.tween_property(overlay, "modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void:
			if overlay:
				overlay.visible = false
		)
