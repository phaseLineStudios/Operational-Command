class_name CampaignProgress
extends RefCounted
## Moving a [CampaignSave] through its campaign: which missions are open, the unit states a
## mission starts from, and what a finished mission writes back.
##
## A mission played for the first time starts from the units' current states, and a snapshot
## of them is kept; a replay of a completed mission starts from that snapshot again and
## changes nothing in the save, so replays cannot rewrite later missions' history.

## Experience a commendation gives.
const COMMENDATION_XP := 25.0


## Which of [param scenarios] (in campaign order) [param save] may play: the first, and each
## one whose predecessor is completed.
static func unlocked(save: CampaignSave, scenarios: Array[ScenarioData]) -> Array[bool]:
	var out: Array[bool] = []
	for i in scenarios.size():
		out.append(i == 0 or save.is_mission_completed(scenarios[i - 1].id))
	return out


## The states [param templates] start [param scenario_id] with, by template id (a template
## with no saved state starts fresh).
static func states_for(
	save: CampaignSave, scenario_id: String, templates: Array[UnitData]
) -> Dictionary[String, UnitState]:
	var from: Dictionary = save.unit_states
	if save.is_mission_completed(scenario_id) and save.mission_start_states.has(scenario_id):
		from = save.mission_start_states[scenario_id]
	var out: Dictionary[String, UnitState] = {}
	for t in templates:
		var s: UnitState = from.get(t.id)
		out[t.id] = s.duplicate(true) if s else UnitState.fresh(t)
	return out


## [param save] starts [param scenario_id] with [param templates]: the first time, snapshot
## their states.
static func begin(save: CampaignSave, scenario_id: String, templates: Array[UnitData]) -> void:
	save.current_mission = scenario_id
	if save.is_mission_completed(scenario_id) or save.mission_start_states.has(scenario_id):
		return
	var snapshot := {}
	for t in templates:
		var s := save.unit_state(t.id)
		snapshot[t.id] = s.duplicate(true) if s else UnitState.fresh(t)
	save.mission_start_states[scenario_id] = snapshot


## Write [param result] into [param save]: a mission completed for the first time is marked
## completed and its units' states (with the experience they earned) carry on; anything else
## leaves the units as they were. [param units] are the mission's units.
static func finish(save: CampaignSave, result: MissionResult, units: Array[SimUnit]) -> void:
	save.total_playtime_seconds += result.elapsed_s
	if not result.completed() or save.is_mission_completed(result.scenario_id):
		return
	save.completed_missions.append(result.scenario_id)
	save.furthest_mission = result.scenario_id
	var gained: Dictionary[String, float] = {}
	for u_r in result.units:
		gained[u_r.unit_id] = u_r.experience_gained
	for u in units:
		if u.playable:
			var s := u.to_state()
			s.experience += gained.get(u.id, 0.0)
			save.unit_states[u.template.id] = s


## Give the unit made from [param template_id] a commendation; false if it has no saved state.
static func commend(save: CampaignSave, template_id: String) -> bool:
	var s := save.unit_state(template_id)
	if s == null:
		return false
	s.experience += COMMENDATION_XP
	return true
