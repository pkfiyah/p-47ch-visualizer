class_name SpellData
extends Resource

## Typed Godot Resource representing a spell or Hyperpad subroutine.
## Supports both Inspector authoring (.tres) and JSON serialization via from_dict/to_dict.

@export var id: String = ""
@export var name: String = ""
@export_range(0, 9) var level: int = 0
@export var archetype: String = "utility_diagnostic"
@export var school: String = "Evocation"
@export var action_type: String = "Action"
@export var range: String = "30ft"
@export var duration: String = "Instant"
@export var components: String = "V, S"
@export var target: String = ""
@export var is_prepared: bool = true
@export var is_concentration: bool = false
@export var is_ritual: bool = false

## Optional Dictionaries for structured sub-blocks (or empty when unused).
@export var damage: Dictionary = {}
@export var area: Dictionary = {}
@export var hotfix_compatible: Dictionary = {
	"allow_decrypt": false,
	"allow_refactor": false,
	"allowed_refactor_shapes": [],
	"allowed_refactor_range": "30ft"
}
@export var side_effects: Dictionary = {
	"toggle_condition": "",
	"ac_calculation": "",
	"temp_hp_granted": 0,
	"expression_trigger": "",
	"expression_duration": 0.0,
	"terminal_notice": ""
}
@export var fx_profile: Dictionary = {}

@export_multiline var effect: String = ""
@export_multiline var upcast: String = ""

static func from_dict(d: Dictionary) -> SpellData:
	var res := SpellData.new()
	res.id = str(d.get("id", ""))
	res.name = str(d.get("name", res.id))
	res.level = int(d.get("level", 0))
	res.archetype = str(d.get("archetype", "utility_diagnostic"))
	res.school = str(d.get("school", "Evocation"))
	res.action_type = str(d.get("action_type", "Action"))
	res.range = str(d.get("range", "30ft"))
	res.duration = str(d.get("duration", "Instant"))
	res.components = str(d.get("components", "V, S"))
	res.target = str(d.get("target", ""))
	res.is_prepared = bool(d.get("is_prepared", true))
	res.is_concentration = bool(d.get("is_concentration", false))
	res.is_ritual = bool(d.get("is_ritual", false))

	var dmg_val: Variant = d.get("damage", null)
	res.damage = (dmg_val as Dictionary).duplicate(true) if dmg_val is Dictionary else {}

	var area_val: Variant = d.get("area", null)
	res.area = (area_val as Dictionary).duplicate(true) if area_val is Dictionary else {}

	var hf_val: Variant = d.get("hotfix_compatible", null)
	if hf_val is Dictionary:
		res.hotfix_compatible = (hf_val as Dictionary).duplicate(true)

	var fx_val: Variant = d.get("side_effects", null)
	if fx_val is Dictionary:
		res.side_effects = (fx_val as Dictionary).duplicate(true)

	var prof_val: Variant = d.get("fx_profile", null)
	if prof_val is Dictionary:
		res.fx_profile = (prof_val as Dictionary).duplicate(true)

	res.effect = str(d.get("effect", ""))
	res.upcast = str(d.get("upcast", ""))
	return res

func to_dict() -> Dictionary:
	return {
		"id": id,
		"name": name,
		"level": level,
		"archetype": archetype,
		"school": school,
		"action_type": action_type,
		"range": range,
		"duration": duration,
		"components": components,
		"target": target,
		"is_prepared": is_prepared,
		"is_concentration": is_concentration,
		"is_ritual": is_ritual,
		"damage": damage.duplicate(true) if not damage.is_empty() else null,
		"area": area.duplicate(true) if not area.is_empty() else null,
		"hotfix_compatible": hotfix_compatible.duplicate(true),
		"side_effects": side_effects.duplicate(true),
		"fx_profile": fx_profile.duplicate(true),
		"effect": effect,
		"upcast": upcast
	}
