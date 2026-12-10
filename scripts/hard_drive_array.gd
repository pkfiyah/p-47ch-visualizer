class_name HardDriveArray
extends Control

const DRIVE_BAY_ROW_SCENE: PackedScene = preload("res://scenes/drive_bay_row.tscn")

const DEFAULT_LEVEL_META: Dictionary = {
	1: { "color": Color(0.0, 0.95, 1.0, 1.0), "subtitle": "CYAN MATRIX" },
	2: { "color": Color(1.0, 0.75, 0.1, 1.0), "subtitle": "AMBER MATRIX" },
	3: { "color": Color(1.0, 0.05, 0.55, 1.0), "subtitle": "MAGENTA MATRIX" },
	4: { "color": Color(0.25, 1.0, 0.55, 1.0), "subtitle": "PHOSPHOR MATRIX" },
	5: { "color": Color(0.62, 0.25, 1.0, 1.0), "subtitle": "VIOLET MATRIX" }
}

@onready var caddies_vbox: VBoxContainer = %CaddiesVBox

var _bay_rows: Dictionary = {}

func _ready() -> void:
	if not Engine.is_editor_hint():
		StateManager.spell_slot_changed.connect(_on_spell_slot_changed)
		StateManager.state_reloaded.connect(refresh_all_bays)
		refresh_all_bays()

func refresh_all_bays() -> void:
	if not caddies_vbox:
		return
	for child in caddies_vbox.get_children():
		child.queue_free()
	_bay_rows.clear()

	var slots: Dictionary = StateManager.state.get("spell_slots", {})
	var sorted_levels: Array[int] = []
	for lvl_key: String in slots.keys():
		sorted_levels.append(int(lvl_key))
	sorted_levels.sort()

	for lvl: int in sorted_levels:
		var info: Dictionary = slots.get(str(lvl), {})
		var cur: int = int(info.get("current", 0))
		var max_s: int = int(info.get("max", 0))
		var row: DriveBayRow = _create_bay_row(lvl, info)
		row.update_slots(cur, max_s)

func _create_bay_row(lvl: int, info: Dictionary) -> DriveBayRow:
	var row := DRIVE_BAY_ROW_SCENE.instantiate() as DriveBayRow
	caddies_vbox.add_child(row)
	var meta: Dictionary = DEFAULT_LEVEL_META.get(lvl, {
		"color": Color(0.0, 0.95, 1.0, 1.0),
		"subtitle": "AUX MATRIX"
	})
	var active_col: Color = meta["color"]
	var hex_str: String = str(info.get("color_hex", ""))
	if hex_str != "":
		active_col = Color.from_string(hex_str, active_col)
	var title_text: String = "BAY-%02d // LVL %d" % [lvl, lvl]
	var subtitle_text: String = str(meta["subtitle"])
	row.configure(title_text, subtitle_text, active_col)
	_bay_rows[lvl] = row
	return row

func _on_spell_slot_changed(level: int, current: int, max_slots: int) -> void:
	var row: DriveBayRow = _bay_rows.get(level) as DriveBayRow
	if not row:
		refresh_all_bays()
		row = _bay_rows.get(level) as DriveBayRow
	if row:
		row.update_slots(current, max_slots)
		row.trigger_rw_flicker(0.6)
