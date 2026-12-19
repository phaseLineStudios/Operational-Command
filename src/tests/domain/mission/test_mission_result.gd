extends GdUnitTestSuite
## Score, outcome, losses and kills at the end of a mission.

const Fixture := preload("res://tests/domain/sim/sim_fixture.gd")

var fx := Fixture.new()
var w: SimWorld
var scenario: ScenarioData
var alpha: SimUnit
var enemy: SimUnit
var m: Mission


func before_test() -> void:
	w = fx.world()
	scenario = ScenarioData.new()
	scenario.id = "test"
	scenario.briefing = Briefing.new()
	for spec: Array in [["a", 60], ["b", 40]]:
		var o := Objective.new()
		o.id = spec[0]
		o.title = "Objective " + spec[0]
		o.score = spec[1]
		scenario.briefing.objectives.append(o)
	alpha = fx.add(w, Fixture.tanks(), Vector2(500, 500))
	alpha.playable = true
	enemy = fx.add(w, Fixture.infantry(), Vector2(500, 900), Stance.Side.ENEMY)
	m = Mission.new(w, scenario, Content.voice_lines(), 1)


func test_outcome_follows_the_score_share() -> void:
	assert_int(MissionResult.outcome_for(80, 100)).is_equal(MissionResult.Outcome.SUCCESS)
	assert_int(MissionResult.outcome_for(79, 100)).is_equal(MissionResult.Outcome.PARTIAL)
	assert_int(MissionResult.outcome_for(50, 100)).is_equal(MissionResult.Outcome.PARTIAL)
	assert_int(MissionResult.outcome_for(49, 100)).is_equal(MissionResult.Outcome.FAILED)
	assert_int(MissionResult.outcome_for(-5, 0)).is_equal(MissionResult.Outcome.SUCCESS)


func test_score_counts_objectives_losses_and_time() -> void:
	m.objectives.set_state("a", MissionObjectives.State.SUCCESS)
	m.objectives.set_state("b", MissionObjectives.State.FAILED)
	Casualties.apply(w, alpha, 3, SimEvents.Cause.DIRECT_FIRE, enemy)
	Casualties.apply(w, enemy, 5, SimEvents.Cause.DIRECT_FIRE, alpha)
	Casualties.apply(w, enemy, 2, SimEvents.Cause.ARTILLERY)
	w.time_s = 150.0
	var r := MissionResult.compute(m, scenario)
	assert_int(r.max_points).is_equal(100)
	assert_int(r.objective_points).is_equal(60)
	assert_int(r.casualty_penalty).is_equal(3)
	assert_int(r.time_penalty).is_equal(2)
	assert_int(r.score).is_equal(55)
	assert_int(r.outcome).is_equal(MissionResult.Outcome.PARTIAL)
	assert_bool(r.completed()).is_true()
	assert_int(r.friendly.kia + r.friendly.wia).is_equal(3)
	assert_int(r.enemy.kia + r.enemy.wia).is_equal(7)
	assert_int(r.units.size()).is_equal(1)
	var u := r.units[0]
	assert_int(u.kills).is_equal(5)
	assert_int(u.status).is_equal(MissionResult.UnitResult.Status.FIGHTING)
	assert_float(u.experience_gained).is_equal(MissionResult.SURVIVOR_XP)
	(
		assert_array(
			r.objectives.map(func(o: MissionResult.ObjectiveResult) -> String: return o.title)
		)
		. is_equal(["Objective a", "Objective b"])
	)


func test_a_lost_unit_costs_points_and_earns_nothing() -> void:
	m.objectives.set_state("a", MissionObjectives.State.SUCCESS)
	m.objectives.set_state("b", MissionObjectives.State.SUCCESS)
	Casualties.apply(w, alpha, 100, SimEvents.Cause.MINE)
	var r := MissionResult.compute(m, scenario)
	assert_int(r.units_lost_penalty).is_equal(MissionResult.PER_UNIT_LOST)
	assert_int(r.units[0].status).is_equal(MissionResult.UnitResult.Status.DESTROYED)
	assert_float(r.units[0].experience_gained).is_equal(0.0)
	assert_int(r.friendly.vehicles).is_equal(0)  # the crews fell; the tanks stand empty


func test_vehicles_lost_and_damaged_are_counted_by_type() -> void:
	var tanks := fx.add(w, Fixture.tanks(), Vector2(700, 1500))
	tanks.playable = true
	var record := MissionRecord.new(w)
	VehicleDamage.destroy(w, tanks, tanks.vehicles[0], SimEvents.Cause.DIRECT_FIRE, null)
	VehicleDamage.destroy(w, tanks, tanks.vehicles[1], SimEvents.Cause.DIRECT_FIRE, null)
	tanks.vehicles[2].state = SimVehicle.State.IMMOBILISED
	var l := MissionResult._losses(record, tanks)
	assert_int(l.vehicles).is_equal(2)
	assert_int(l.damaged).is_equal(1)
	assert_dict(l.by_type).is_equal({"M60A3": 2})


func test_aborting_is_aborted_whatever_the_score() -> void:
	m.objectives.set_state("a", MissionObjectives.State.SUCCESS)
	m.objectives.set_state("b", MissionObjectives.State.SUCCESS)
	var r := MissionResult.compute(m, scenario, true)
	assert_int(r.outcome).is_equal(MissionResult.Outcome.ABORTED)
	assert_bool(r.completed()).is_false()
