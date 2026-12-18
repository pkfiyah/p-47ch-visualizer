class_name StatusArrayPanel
extends PanelContainer

## Modular CRT combat sub-panel displaying a prominent status condition array.
## Active conditions glow with distinct phosphor accents; inactive ones stay dimly recessed.

const FONT_CONV: Font = preload("res://fonts/Ac437_IBM_Conv.ttf")

const CONDITION_DEFS: Array[Dictionary] = [
	{"key": &"mage_armor", "label": "MAGE ARM", "color": Color(0.0, 0.95, 1.0, 1.0)},
	{"key": &"concentrating", "label": "CONC", "color": Color(1.0, 0.35, 0.65, 1.0)},
	{"key": &"overclocked", "label": "OVERCLK", "color": Color(1.0, 0.78, 0.15, 1.0)},
	{"key": &"glitched", "label": "GLITCH", "color": Color(1.0, 0.85, 0.2, 1.0)},
	{"key": &"stunned", "label": "STUNNED", "color": Color(1.0, 0.25, 0.2, 1.0)}
]

@onready var badges_flow: HFlowContainer = %BadgesFlow

var _chips: Dictionary = {}

func _ready() -> void:
	_build_chips()
	if not Engine.is_editor_hint():
		StateManager.condition_toggled.connect(_on_condition_toggled)
		StateManager.state_reloaded.connect(_refresh_from_state)
		_refresh_from_state()

func _build_chips() -> void:
	if not badges_flow:
		return
	for child in badges_flow.get_children():
		child.queue_free()
	_chips.clear()

	for def: Dictionary in CONDITION_DEFS:
		var cond_key: StringName = def["key"]
		var chip := PanelContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.05, 0.04, 0.85)
		sb.set_border_width_all(1)
		sb.border_color = Color(0.3, 0.25, 0.2, 0.45)
		sb.set_corner_radius_all(2)
		chip.add_theme_stylebox_override("panel", sb)

		var margin := MarginContainer.new()
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_theme_constant_override("margin_left", 5)
		margin.add_theme_constant_override("margin_top", 2)
		margin.add_theme_constant_override("margin_right", 5)
		margin.add_theme_constant_override("margin_bottom", 2)
		chip.add_child(margin)

		var hbox := HBoxContainer.new()
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_theme_constant_override("separation", 4)
		margin.add_child(hbox)

		var led := ColorRect.new()
		led.custom_minimum_size = Vector2(6, 6)
		led.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		led.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(led)

		var lbl := Label.new()
		lbl.text = str(def["label"])
		lbl.add_theme_font_override("font", FONT_CONV)
		lbl.add_theme_font_size_override("font_size", 11)
		hbox.add_child(lbl)

		badges_flow.add_child(chip)
		_chips[cond_key] = {
			"chip": chip,
			"style": sb,
			"led": led,
			"label": lbl,
			"color": def["color"]
		}

func _refresh_from_state() -> void:
	var conditions: Dictionary = StateManager.state.get("conditions", {})
	for cond_key: StringName in _chips.keys():
		_on_condition_toggled(cond_key, bool(conditions.get(String(cond_key), false)))

func _on_condition_toggled(cond_name: StringName, active: bool) -> void:
	if not _chips.has(cond_name):
		return
	var entry: Dictionary = _chips[cond_name]
	var chip: PanelContainer = entry["chip"]
	var sb: StyleBoxFlat = entry["style"]
	var led: ColorRect = entry["led"]
	var lbl: Label = entry["label"]
	var accent: Color = entry["color"]

	if active:
		sb.border_color = Color(accent.r, accent.g, accent.b, 0.85)
		sb.bg_color = Color(accent.r * 0.14, accent.g * 0.14, accent.b * 0.14, 0.92)
		led.color = accent
		lbl.add_theme_color_override("font_color", accent)
		chip.modulate.a = 1.0
	else:
		sb.border_color = Color(0.3, 0.25, 0.2, 0.4)
		sb.bg_color = Color(0.06, 0.05, 0.04, 0.8)
		led.color = Color(0.25, 0.22, 0.2, 0.4)
		lbl.add_theme_color_override("font_color", Color(0.45, 0.4, 0.35, 0.55))
		chip.modulate.a = 0.5
