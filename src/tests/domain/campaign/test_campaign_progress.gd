extends GdUnitTestSuite
## Unlocking missions, start states, replays and what a mission writes back to the save.

const Fixture := preload("res://tests/domain/sim/sim_fixture.gd")

var fx := Fixture.new()


func _scenarios() -> Array[ScenarioData]:
	var out: Array[ScenarioData] = []
	for id: String in ["one", "two", "three"]:
		var s := ScenarioData.new()
		s.id = id
		out.append(s)
	return out


func _result(scenario_id: String, outcome: MissionResult.Outcome, unit: SimUnit) -> MissionResult:
	var r := MissionResult.new()
	r.scenario_id = scenario_id
	r.outcome = outcome
	r.elapsed_s = 60.0
	var u := MissionResult.UnitResult.new()
	u.unit_id = unit.id
	u.experience_gained = 25.0
	r.units.append(u)
	return r


func test_missions_open_one_after_another() -> void:
	var save := CampaignSave.new()
	assert_array(CampaignProgress.unlocked(save, _scenarios())).is_equal([true, false, false])
	save.completed_missions.append("one")
	assert_array(CampaignProgress.unlocked(save, _scenarios())).is_equal([true, true, false])


func test_a_completed_mission_carries_the_units_on_and_a_replay_does_not() -> void:
	var save := CampaignSave.new()
	var template := Fixture.tanks()
	var templates: Array[UnitData] = [template]
	CampaignProgress.begin(save, "one", templates)
	var start := CampaignProgress.states_for(save, "one", templates)
	assert_float(start[template.id].strength).is_equal(template.strength * 1.0)
	var w := fx.world()
	var u := fx.add(w, template, Vector2(500, 500))
	u.playable = true
	u.strength = 10.0
	CampaignProgress.finish(save, _result("one", MissionResult.Outcome.FAILED, u), [u])
	assert_bool(save.is_mission_completed("one")).is_false()
	assert_object(save.unit_state(template.id)).is_null()
	CampaignProgress.finish(save, _result("one", MissionResult.Outcome.PARTIAL, u), [u])
	assert_bool(save.is_mission_completed("one")).is_true()
	var state := save.unit_state(template.id)
	assert_float(state.strength).is_equal(10.0)
	assert_float(state.experience).is_equal(template.base_experience + 25.0)
	assert_float(save.total_playtime_seconds).is_equal(120.0)
	# Replaying mission one starts from its snapshot and changes nothing.
	(
		assert_float(CampaignProgress.states_for(save, "one", templates)[template.id].strength)
		. is_equal(template.strength * 1.0)
	)
	u.strength = 1.0
	CampaignProgress.finish(save, _result("one", MissionResult.Outcome.SUCCESS, u), [u])
	assert_float(save.unit_state(template.id).strength).is_equal(10.0)
	# The next mission starts from the carried-on state.
	(
		assert_float(CampaignProgress.states_for(save, "two", templates)[template.id].strength)
		. is_equal(10.0)
	)


func test_a_commendation_adds_experience() -> void:
	var save := CampaignSave.new()
	assert_bool(CampaignProgress.commend(save, "tanks")).is_false()
	save.unit_states["tanks"] = UnitState.new()
	assert_bool(CampaignProgress.commend(save, "tanks")).is_true()
	assert_float(save.unit_state("tanks").experience).is_equal(CampaignProgress.COMMENDATION_XP)
