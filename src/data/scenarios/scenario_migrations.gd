class_name ScenarioMigrations
extends RefCounted
## Schema history of scenario files ([ScenarioData]).


## Migrator for scenario files.
static func migrator() -> SchemaMigrator:
	return SchemaMigrator.new("scenario", [_v0_to_v1, _v1_to_v2])


## v1 -> v2: the equipment pool (percent points of a unit's equipment bar) becomes repair
## points for vehicles, 10 percent points to a point.
static func _v1_to_v2(old: Dictionary) -> Dictionary:
	var out := old.duplicate(true)
	var d := SchemaMigrator.dict_or_empty(out.get("deployment"))
	if d.has("equipment_pool"):
		var pool: float = d["equipment_pool"]
		d["repair_points"] = roundi(pool / 10.0)
		d.erase("equipment_pool")
		out["deployment"] = d
	return out


## Pre-rewrite file -> v1. Follows the old loader, with three fixes:
## "terrain_path" (us_border_probe) now sets the terrain, the flat early layout
## (berlin_airlift) keeps its slots, and placed units drop the "state" block the
## old editor saved by accident.
static func _v0_to_v1(old: Dictionary) -> Dictionary:
	var out := {}
	for key: String in ["id", "title", "description", "preview_path", "video_path", "weather"]:
		if old.has(key):
			out[key] = old[key]
	out["terrain_id"] = _terrain_id(old)
	out["difficulty"] = _difficulty(old.get("difficulty"))
	out["map_position"] = old.get("map_position")
	out["order"] = old.get("scenario_order", old.get("order", 0))
	out["start_time"] = _start_time(SchemaMigrator.dict_or_empty(old.get("datetime")))
	if old.get("briefing") is Dictionary:
		out["briefing"] = _briefing(SchemaMigrator.dict_or_empty(old["briefing"]))
	out["subtitles"] = SchemaMigrator.dict_or_empty(old.get("video_subtitles")).get("subtitles", [])
	out["deployment"] = _deployment(old)
	var content := SchemaMigrator.dict_or_empty(old.get("content"))
	out["units"] = _map(content.get("units"), _placed_unit)
	out["triggers"] = _map(content.get("triggers"), _trigger)
	out["tasks"] = _map(content.get("tasks"), _task)
	out["drawings"] = _map(content.get("drawings"), _drawing)
	out["custom_commands"] = content.get("custom_commands", [])
	return out


static func _terrain_id(old: Dictionary) -> String:
	var id: Variant = old.get("terrain_id")
	if id is String and id != "":
		return id
	var path: Variant = old.get("terrain_path")
	if path is String:
		var text: String = path
		return text.get_file().get_basename()
	return ""


static func _difficulty(value: Variant) -> String:
	var names := ScenarioData.Difficulty.keys()
	if value is String:
		var text: String = value
		if names.has(text.to_upper()):
			return text.to_upper()
	if value is int or value is float:
		var i: int = value
		return names[clampi(i, 0, names.size() - 1)]
	return names[0]


static func _start_time(dt: Dictionary) -> String:
	var parts := {"year": 1983, "month": 1, "day": 1, "hour": 12, "minute": 0, "second": 0}
	for key: String in parts:
		var v: Variant = dt.get(key)
		if v is int or v is float:
			parts[key] = v
	return Time.get_datetime_string_from_datetime_dict(parts, false)


static func _briefing(old: Dictionary) -> Dictionary:
	var out := old.duplicate(true)
	var board := SchemaMigrator.dict_or_empty(out.get("intel_board"))
	board["items"] = _map(board.get("items"), _intel_item)
	out["intel_board"] = board
	return out


static func _intel_item(old: Dictionary) -> Dictionary:
	var out := old.duplicate()
	out["kind"] = SchemaMigrator.enum_name(out.get("type"), IntelItem.Kind.keys())
	out["content_path"] = out.get("resource_path", "")
	out.erase("type")
	out.erase("resource_path")
	return out


## Nested "units" object (current editor) or the flat early layout.
static func _deployment(old: Dictionary) -> Dictionary:
	var src := SchemaMigrator.dict_or_empty(old.get("units"))
	var flat := not old.get("units") is Dictionary
	if flat:
		src = old
	var out := {
		"unit_points": src.get("unit_points", 500),
		"slots": _map(src.get("unit_slots"), _slot),
		"reserves": _map(src.get("unit_reserves"), _slot),
		"recruit_ids": src.get("recruitable_units" if flat else "unit_recruits_ids", []),
		"replacement_pool": src.get("replacement_pool", 0),
		"equipment_pool": src.get("equipment_pool", 100),
	}
	var pools := SchemaMigrator.dict_or_empty(src.get("ammo_pools"))
	var known := {}
	for key: Variant in pools:
		if Ammo.from_name(str(key)) != Ammo.Type.NONE:
			known[str(key)] = pools[key]
	out["ammo_pools"] = known
	return out


static func _slot(old: Dictionary) -> Dictionary:
	var out := old.duplicate()
	out["start_position_m"] = out.get("start_position", {"x": 0, "y": 0})
	out.erase("start_position")
	return out


static func _placed_unit(old: Dictionary) -> Dictionary:
	return {
		"id": old.get("id", ""),
		"unit_id": old.get("unit_id", ""),
		"callsign": old.get("callsign", "unit"),
		"position_m": old.get("position"),
		"side": SchemaMigrator.enum_name(old.get("affiliation"), Stance.Side.keys()),
		"combat_mode": SchemaMigrator.enum_name(old.get("combat_mode"), Stance.CombatMode.keys()),
		"behaviour": SchemaMigrator.enum_name(old.get("behaviour"), Stance.Behaviour.keys()),
		"playable": old.get("playable", false),
	}


static func _trigger(old: Dictionary) -> Dictionary:
	var out := old.duplicate()
	out["center_m"] = out.get("area_center_m")
	out["shape"] = SchemaMigrator.enum_name(out.get("shape"), ScenarioTrigger.Shape.keys())
	out["presence"] = SchemaMigrator.enum_name(out.get("presence"), ScenarioTrigger.Presence.keys())
	out.erase("area_center_m")
	return out


static func _task(old: Dictionary) -> Dictionary:
	var out := {
		"type": old.get("task_type", ""),
		"id": old.get("id", ""),
		"unit_index": old.get("unit_index", -1),
		"position_m": old.get("position_m"),
		"prev_index": old.get("prev_index", -1),
		"next_index": old.get("next_index", -1),
	}
	var params := SchemaMigrator.dict_or_empty(old.get("params"))
	out.merge(params)
	if params.has("behaviour"):
		out["behaviour"] = SchemaMigrator.enum_name(params["behaviour"], Stance.Behaviour.keys())
	if params.has("combat_mode"):
		out["combat_mode"] = SchemaMigrator.enum_name(
			params["combat_mode"], Stance.CombatMode.keys()
		)
	return out


static func _drawing(old: Dictionary) -> Dictionary:
	var out := old.duplicate()
	if out.has("points"):
		out["points_m"] = out["points"]
		out.erase("points")
	return out


static func _map(list: Variant, step: Callable) -> Array:
	var out := []
	if list is Array:
		for item: Variant in list:
			# Malformed entries become empty ones so positions referred to by index stay put.
			out.append(step.call(SchemaMigrator.dict_or_empty(item)))
	return out
