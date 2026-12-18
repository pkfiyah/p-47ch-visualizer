class_name AttunedGearPanel
extends PanelContainer

## Modular CRT combat sub-panel highlighting attuned magic items, item charges,
## and charged combat abilities (e.g. Hotfix).

const FONT_CONV: Font = preload("res://fonts/Ac437_IBM_Conv.ttf")

@onready var items_list_vbox: VBoxContainer = %ItemsListVBox
@onready var hotfix_badge_label: Label = %HotfixBadgeLabel

func _ready() -> void:
	if not Engine.is_editor_hint():
		StateManager.attuned_items_changed.connect(_refresh_all)
		StateManager.resources_changed.connect(_on_resources_changed)
		StateManager.state_reloaded.connect(_refresh_all)
		_refresh_all()

func _refresh_all() -> void:
	_refresh_items()
	var resources: Dictionary = StateManager.state.get("resources", {})
	if resources.has("hotfix"):
		_on_resources_changed(
			&"hotfix",
			int(resources["hotfix"].get("current", 5)),
			int(resources["hotfix"].get("max", 5))
		)

func _on_resources_changed(resource_name: StringName, current: Variant, max_val: Variant) -> void:
	if resource_name != &"hotfix" or not hotfix_badge_label:
		return
	var cur: int = int(current)
	var mx: int = int(max_val)
	hotfix_badge_label.text = "[HOTFIX: %d/%d]" % [cur, mx]
	var col: Color = Color(0.0, 0.95, 1.0, 1.0) if cur > 0 else Color(0.45, 0.4, 0.35, 0.55)
	hotfix_badge_label.add_theme_color_override("font_color", col)

func _refresh_items() -> void:
	if not items_list_vbox:
		return
	for child in items_list_vbox.get_children():
		child.queue_free()

	for item_res: MagicItemData in StateManager.get_item_resources():
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 6)

		var led := ColorRect.new()
		led.custom_minimum_size = Vector2(6, 6)
		led.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		led.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var accent: Color = Color(0.0, 0.95, 1.0, 1.0) if item_res.id == "arcane_grimoire" else Color(1.0, 0.78, 0.2, 1.0)
		led.color = accent if item_res.attuned else Color(0.25, 0.22, 0.2, 0.4)
		row.add_child(led)

		var lbl := Label.new()
		lbl.add_theme_font_override("font", FONT_CONV)
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.text = item_res.short_label
		if item_res.attuned:
			lbl.add_theme_color_override("font_color", accent)
		else:
			lbl.add_theme_color_override("font_color", Color(0.45, 0.4, 0.35, 0.5))
		row.add_child(lbl)

		if item_res.attuned and item_res.has_charges():
			var pips_lbl := Label.new()
			pips_lbl.add_theme_font_override("font", FONT_CONV)
			pips_lbl.add_theme_font_size_override("font_size", 11)
			pips_lbl.text = _format_charge_pips(item_res.charges_current, item_res.charges_max)
			var chg_col: Color = Color(1.0, 0.85, 0.2, 1.0) if item_res.charges_current > 0 else Color(0.5, 0.3, 0.25, 0.7)
			pips_lbl.add_theme_color_override("font_color", chg_col)
			row.add_child(pips_lbl)

		items_list_vbox.add_child(row)

func _format_charge_pips(current: int, max_charges: int) -> String:
	if max_charges <= 6:
		var out := ""
		for i in range(max_charges):
			out += "◆" if i < current else "◇"
		return out
	return "(%d/%d)" % [current, max_charges]
