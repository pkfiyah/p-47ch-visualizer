class_name MagicItemData
extends Resource

## Typed Godot Resource representing an attuned / equippable magic item.
## Supports both Inspector authoring (.tres) and JSON serialization via from_dict/to_dict.

@export var id: String = ""
@export var name: String = ""
@export var attuned: bool = false
@export var short_label: String = "[ITEM]"
@export var summary: String = ""
@export var modifiers: Dictionary = {}

static func from_dict(d: Dictionary) -> MagicItemData:
	var res := MagicItemData.new()
	res.id = str(d.get("id", ""))
	res.name = str(d.get("name", res.id))
	res.attuned = bool(d.get("attuned", false))
	res.short_label = str(d.get("short_label", "[%s]" % res.name.to_upper()))
	res.summary = str(d.get("summary", ""))
	var mods: Variant = d.get("modifiers", {})
	res.modifiers = (mods as Dictionary).duplicate(true) if mods is Dictionary else {}
	return res

func to_dict() -> Dictionary:
	return {
		"id": id,
		"name": name,
		"attuned": attuned,
		"short_label": short_label,
		"summary": summary,
		"modifiers": modifiers.duplicate(true)
	}

func get_modifier(modifier_key: String) -> int:
	if not attuned:
		return 0
	return int(modifiers.get(modifier_key, 0))
