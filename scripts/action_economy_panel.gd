class_name ActionEconomyPanel
extends PanelContainer

## Modular CRT combat sub-panel displaying Action, Bonus Action, and Reaction availability.
## Badges fade/dim when expended and pulse bright when a new turn begins.

const COLOR_ACTION: Color = Color(1.0, 0.58, 0.12, 1.0)    # Amber
const COLOR_BONUS: Color = Color(0.0, 0.95, 1.0, 1.0)      # Cyan
const COLOR_REACTION: Color = Color(1.0, 0.25, 0.65, 1.0)  # Magenta

@onready var action_chip: PanelContainer = %ActionChip
@onready var action_led: ColorRect = %ActionLed
@onready var action_label: Label = %ActionLabel

@onready var bonus_chip: PanelContainer = %BonusChip
@onready var bonus_led: ColorRect = %BonusLed
@onready var bonus_label: Label = %BonusLabel

@onready var reaction_chip: PanelContainer = %ReactionChip
@onready var reaction_led: ColorRect = %ReactionLed
@onready var reaction_label: Label = %ReactionLabel

var _tweens: Dictionary = {}

func _ready() -> void:
	if not Engine.is_editor_hint():
		StateManager.action_economy_changed.connect(_on_action_economy_changed)
		StateManager.new_turn_started.connect(_on_new_turn_started)
		StateManager.state_reloaded.connect(_refresh_from_state)
		_refresh_from_state()

func _refresh_from_state() -> void:
	var econ: Dictionary = StateManager.get_action_economy()
	_apply_chip(action_chip, action_led, action_label, &"action", bool(econ.get("action_available", true)), COLOR_ACTION, false)
	_apply_chip(bonus_chip, bonus_led, bonus_label, &"bonus", bool(econ.get("bonus_action_available", true)), COLOR_BONUS, false)
	_apply_chip(reaction_chip, reaction_led, reaction_label, &"reaction", bool(econ.get("reaction_available", true)), COLOR_REACTION, false)

func _on_action_economy_changed(action_avail: bool, bonus_avail: bool, reaction_avail: bool) -> void:
	_apply_chip(action_chip, action_led, action_label, &"action", action_avail, COLOR_ACTION, true)
	_apply_chip(bonus_chip, bonus_led, bonus_label, &"bonus", bonus_avail, COLOR_BONUS, true)
	_apply_chip(reaction_chip, reaction_led, reaction_label, &"reaction", reaction_avail, COLOR_REACTION, true)

func _on_new_turn_started() -> void:
	for chip: PanelContainer in [action_chip, bonus_chip, reaction_chip]:
		if chip:
			chip.scale = Vector2(1.08, 1.08)
			var tw := create_tween()
			tw.tween_property(chip, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _apply_chip(chip: PanelContainer, led: ColorRect, lbl: Label, key: StringName, avail: bool, accent: Color, animate: bool) -> void:
	if not chip:
		return
	var target_alpha: float = 1.0 if avail else 0.25
	if led:
		led.color = accent if avail else Color(0.25, 0.22, 0.2, 0.5)
	if lbl:
		lbl.add_theme_color_override("font_color", accent if avail else Color(0.5, 0.45, 0.4, 0.6))

	var prev_tw: Tween = _tweens.get(key) as Tween
	if prev_tw and prev_tw.is_valid():
		prev_tw.kill()
	if not animate:
		chip.modulate.a = target_alpha
		return
	var tw := create_tween()
	_tweens[key] = tw
	tw.tween_property(chip, "modulate:a", target_alpha, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
