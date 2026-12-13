class_name CampaignSave
extends Resource
## One campaign playthrough: progress through its scenarios and the state of the player's units.
##
## Stored as user://saves/<save_id>.json. Unit states are keyed by unit template id.

@export var save_id: String = ""
## Name shown in the load menu.
@export var save_name: String = ""
@export var campaign_id: String = ""
## Unix time the save was created.
@export var created_timestamp: int = 0
## Unix time the save was last played.
@export var last_played_timestamp: int = 0

@export_group("Campaign Progress")
## Ids of scenarios completed at least once.
@export var completed_missions: Array[String] = []
## Scenario being played or about to be played.
@export var current_mission: String = ""
## Furthest scenario reached.
@export var furthest_mission: String = ""
@export var total_playtime_seconds: float = 0.0

@export_group("Unit State")
## Current state of each of the player's units, by template id.
@export var unit_states: Dictionary[String, UnitState] = {}
## Unit states as they were when each mission was first started, by scenario id,
## so a replay starts from the same point. Each value maps template id to [UnitState].
@export var mission_start_states: Dictionary[String, Dictionary] = {}


## Schema history of save files; v0 is the pre-rewrite format.
static func migrator() -> SchemaMigrator:
	return SchemaMigrator.new("save", [_v0_to_v1])


func is_mission_completed(mission_id: String) -> bool:
	return completed_missions.has(mission_id)


## The saved state of [param unit_id], or null when the unit has none yet.
func unit_state(unit_id: String) -> UnitState:
	return unit_states.get(unit_id)


func to_dict() -> Dictionary:
	var starts := {}
	for mission_id: String in mission_start_states:
		starts[mission_id] = _states_to_dict(mission_start_states[mission_id])
	return {
		"save_id": save_id,
		"save_name": save_name,
		"campaign_id": campaign_id,
		"created_timestamp": created_timestamp,
		"last_played_timestamp": last_played_timestamp,
		"completed_missions": completed_missions.duplicate(),
		"current_mission": current_mission,
		"furthest_mission": furthest_mission,
		"total_playtime_seconds": total_playtime_seconds,
		"unit_states": _states_to_dict(unit_states),
		"mission_start_states": starts,
	}


static func from_dict(r: DictReader) -> CampaignSave:
	var s := CampaignSave.new()
	s.save_id = r.string("save_id")
	s.save_name = r.string("save_name")
	s.campaign_id = r.string("campaign_id")
	s.created_timestamp = r.integer("created_timestamp")
	s.last_played_timestamp = r.integer("last_played_timestamp")
	s.completed_missions = r.strings("completed_missions")
	s.current_mission = r.string("current_mission")
	s.furthest_mission = r.string("furthest_mission")
	s.total_playtime_seconds = r.number("total_playtime_seconds")
	s.unit_states.assign(_states_from(r.child("unit_states")))
	var starts := r.child("mission_start_states")
	for mission_id in starts.keys():
		s.mission_start_states[mission_id] = _states_from(starts.child(mission_id))
	return s


static func _states_to_dict(states: Dictionary) -> Dictionary:
	var out := {}
	for unit_id: String in states:
		var state: UnitState = states[unit_id]
		out[unit_id] = state.to_dict()
	return out


static func _states_from(r: DictReader) -> Dictionary:
	var out := {}
	for unit_id in r.keys():
		out[unit_id] = UnitState.from_dict(r.child(unit_id))
	return out


## Pre-rewrite save -> v1: unit state keys lose their "state_" prefix.
static func _v0_to_v1(old: Dictionary) -> Dictionary:
	var out := old.duplicate(true)
	out["unit_states"] = _legacy_states(old.get("unit_states"))
	var starts := {}
	var old_starts := SchemaMigrator.dict_or_empty(old.get("mission_start_states"))
	for mission_id: Variant in old_starts:
		starts[str(mission_id)] = _legacy_states(old_starts[mission_id])
	out["mission_start_states"] = starts
	return out


static func _legacy_states(raw: Variant) -> Dictionary:
	var out := {}
	var states := SchemaMigrator.dict_or_empty(raw)
	for unit_id: Variant in states:
		var old := SchemaMigrator.dict_or_empty(states[unit_id])
		var ammo := {}
		var old_ammo := SchemaMigrator.dict_or_empty(old.get("state_ammunition"))
		for key: Variant in old_ammo:
			if Ammo.from_name(str(key)) != Ammo.Type.NONE:
				ammo[str(key)] = old_ammo[key]
		out[str(unit_id)] = {
			"strength": old.get("state_strength", 0.0),
			"injured": old.get("state_injured", 0.0),
			"equipment": old.get("state_equipment", 1.0),
			"cohesion": old.get("cohesion", 1.0),
			"ammo": ammo,
			"experience": old.get("experience", 0.0),
		}
	return out
