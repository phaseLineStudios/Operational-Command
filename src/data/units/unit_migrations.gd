class_name UnitMigrations
extends RefCounted
## Schema history of unit template files ([UnitData]).

const _LEGACY_EQUIPMENT_GROUPS := {
	"vehicles": EquipmentItem.Category.VEHICLE,
	"weapons": EquipmentItem.Category.WEAPON,
	"radios": EquipmentItem.Category.RADIO,
}
const _COPIED_KEYS := [
	"id", "title", "role", "allowed_slots", "cost", "strength", "doctrine", "equipment_tags"
]
const _STAT_KEYS := [
	"attack", "defense", "spot_m", "range_m", "morale", "speed_kph", "understrength_threshold"
]


## Migrator for unit template files.
static func migrator() -> SchemaMigrator:
	return SchemaMigrator.new("unit", [_unit_v0_to_v1])


## Pre-rewrite file -> v1. Mirrors how the old loader read each field, and also
## accepts the camelCase "isEngineer"/"isMedical" that the old loader ignored.
static func _unit_v0_to_v1(old: Dictionary) -> Dictionary:
	var out := {}
	for key: String in _COPIED_KEYS:
		if old.has(key):
			out[key] = old[key]
	out["mobility"] = _enum_name(old.get("movement_profile"), Mobility.Profile.keys())
	out["size"] = _enum_name(old.get("size"), UnitData.Size.keys())
	out["kind"] = _enum_name(old.get("type"), UnitData.Kind.keys())
	out["is_engineer"] = (
		old.get("is_engineer", false) == true or old.get("isEngineer", false) == true
	)
	out["is_medical"] = old.get("is_medical", false) == true or old.get("isMedical", false) == true
	out["base_experience"] = old.get("experience", 0.0)
	out["equipment"] = _legacy_equipment(old.get("equipment"))
	var editor: Variant = old.get("editor")
	if editor is Dictionary:
		out["category_id"] = (editor as Dictionary).get("unit_category", "")
	var stats := {}
	var old_stats: Variant = old.get("stats")
	if old_stats is Dictionary:
		for key: String in _STAT_KEYS:
			if (old_stats as Dictionary).has(key):
				stats[key] = old_stats[key]
	out["stats"] = stats
	out["logistics"] = _legacy_logistics(old)
	return out


## {"weapons": {"M60": {"type": count, "ammo": index}}} -> [{name, category, count, ammo}].
## Non-group keys and non-object entries were ignored by the old game and are dropped.
static func _legacy_equipment(raw: Variant) -> Array:
	var out := []
	if not raw is Dictionary:
		return out
	var groups: Dictionary = raw
	for group_key: Variant in groups:
		var group := str(group_key).to_lower()
		if not _LEGACY_EQUIPMENT_GROUPS.has(group) or not groups[group_key] is Dictionary:
			continue
		var items: Dictionary = groups[group_key]
		for item_name: Variant in items:
			if not items[item_name] is Dictionary:
				continue
			var entry: Dictionary = items[item_name]
			var count: Variant = entry.get("type", entry.get("count", entry.get("quantity", 1)))
			var ammo_index: Variant = entry.get("ammo", -1)
			(
				out
				. append(
					{
						"name": str(item_name),
						"category":
						EquipmentItem.Category.find_key(_LEGACY_EQUIPMENT_GROUPS[group]),
						"count": count if count is int or count is float else 1,
						"ammo": _ammo_name_from_index(ammo_index),
					}
				)
			)
	return out


static func _legacy_logistics(old: Dictionary) -> Dictionary:
	var caps := {}
	var raw_caps: Variant = old.get("ammunition")
	if raw_caps is Dictionary:
		for key: Variant in raw_caps:
			# Unknown names (e.g. the retired "ENGINEER_MUN") were never read by any system.
			if Ammo.from_name(str(key)) != Ammo.Type.NONE:
				caps[str(key)] = raw_caps[key]
	var out := {"ammo_caps": caps}
	for pair: Array in [
		["ammunition_low_threshold", "ammo_low_threshold"],
		["ammunition_critical_threshold", "ammo_critical_threshold"],
		["throughput", "throughput"],
		["supply_transfer_rate", "supply_transfer_rate"],
		["supply_transfer_radius_m", "supply_transfer_radius_m"],
	]:
		if old.has(pair[0]):
			out[pair[1]] = old[pair[0]]
	return out


static func _ammo_name_from_index(index: Variant) -> String:
	if not (index is int or index is float):
		return ""
	var i: int = index
	return Ammo.type_name(i as Ammo.Type) if i >= 0 and i < Ammo.all().size() else ""


## Legacy enum index -> name; keeps names, drops anything else so the loader's default applies.
static func _enum_name(value: Variant, names: Array) -> Variant:
	if value is String and names.has(value):
		return value
	if value is int or value is float:
		var i: int = value
		if i >= 0 and i < names.size():
			return names[i]
	return null
