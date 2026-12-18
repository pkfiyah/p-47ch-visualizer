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
@export var charges_max: int = 0
@export var charges_current: int = 0
@export var recharge_condition: String = ""
@export var abilities: Array[Dictionary] = []

static func from_dict(d: Dictionary) -> MagicItemData:
	var res := MagicItemData.new()
	res.id = str(d.get("id", ""))
	res.name = str(d.get("name", res.id))
	res.attuned = bool(d.get("attuned", false))
	res.short_label = str(d.get("short_label", "[%s]" % res.name.to_upper()))
	res.summary = str(d.get("summary", ""))
	var mods: Variant = d.get("modifiers", {})
	res.modifiers = (mods as Dictionary).duplicate(true) if mods is Dictionary else {}
	res.charges_max = maxi(0, int(d.get("charges_max", 0)))
	res.charges_current = clampi(int(d.get("charges_current", res.charges_max)), 0, res.charges_max)
	res.recharge_condition = str(d.get("recharge_condition", ""))
	var raw_abilities: Variant = d.get("abilities", [])
	res.abilities = []
	if raw_abilities is Array:
		for entry in raw_abilities as Array:
			if entry is Dictionary:
				res.abilities.append((entry as Dictionary).duplicate(true))
	return res

func to_dict() -> Dictionary:
	var abilities_out: Array[Dictionary] = []
	for ab: Dictionary in abilities:
		abilities_out.append(ab.duplicate(true))
	return {
		"id": id,
		"name": name,
		"attuned": attuned,
		"short_label": short_label,
		"summary": summary,
		"modifiers": modifiers.duplicate(true),
		"charges_max": charges_max,
		"charges_current": charges_current,
		"recharge_condition": recharge_condition,
		"abilities": abilities_out
	}

func has_charges() -> bool:
	return charges_max > 0

func use_charge(amount: int = 1) -> bool:
	if amount <= 0 or charges_current < amount:
		return false
	charges_current -= amount
	return true

func restore_charges(amount: int = -1) -> void:
	if amount < 0:
		charges_current = charges_max
	else:
		charges_current = mini(charges_max, charges_current + amount)

func get_modifier(modifier_key: String) -> int:
	if not attuned:
		return 0
	return int(modifiers.get(modifier_key, 0))
